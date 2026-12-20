defmodule Mailglass.Operator.DeliveryAbsenceUnavailableTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.Operator.DeliveryAbsence.Verdict
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @tenant "tenant-unavail"

  @legs [:unconfirmed, :judged, :confirmed_horizon, :confirmed_recent, :baseline, :recent]
  @modes [
    :raise_runtime,
    :raise_connection,
    :raise_postgrex,
    :exit_timeout,
    :throw,
    :error_tuple,
    :bad_value,
    :nil_value
  ]

  defmodule FailingReader do
    @moduledoc false
    # Delegates to the production reader except for one leg, chosen through the
    # process dictionary, whose result is replaced by a failure.

    alias Mailglass.Operator.DeliveryAbsence, as: Real

    @bad %{
      unconfirmed: -1,
      judged: -1,
      confirmed_horizon: :maybe,
      confirmed_recent: :maybe,
      baseline: %{days: [{"2026-06-15", 3}]},
      recent: %{short: -1, long: 2}
    }

    def observation_context(filters), do: Real.observation_context(filters)

    def read_unconfirmed_count(f), do: leg(:unconfirmed, fn -> Real.read_unconfirmed_count(f) end)
    def read_judged_dispatches(f), do: leg(:judged, fn -> Real.read_judged_dispatches(f) end)
    def read_dispatch_baseline(f), do: leg(:baseline, fn -> Real.read_dispatch_baseline(f) end)
    def read_recent_dispatches(f), do: leg(:recent, fn -> Real.read_recent_dispatches(f) end)

    def confirmation_observed?(f, hours) do
      name = if hours >= 720, do: :confirmed_horizon, else: :confirmed_recent
      leg(name, fn -> Real.confirmation_observed?(f, hours) end)
    end

    defp leg(name, real) do
      case Process.get(:absence_failure) do
        {^name, mode} -> fail(name, mode)
        _ -> real.()
      end
    end

    defp fail(_name, :raise_runtime), do: raise("boom")
    defp fail(_name, :raise_connection), do: raise(DBConnection.ConnectionError, "connection lost")
    defp fail(_name, :raise_postgrex), do: raise(Postgrex.Error, message: "query failed")
    defp fail(_name, :exit_timeout), do: exit(:timeout)
    defp fail(_name, :throw), do: throw(:unexpected)
    defp fail(_name, :error_tuple), do: {:error, :boom}
    defp fail(name, :bad_value), do: Map.fetch!(@bad, name)
    defp fail(_name, :nil_value), do: nil
  end

  setup do
    plan = for d <- 0..29, do: {d, 10, :confirmed}
    AbsenceFixtures.daily_traffic!(@tenant, @as_of, plan)
    :ok
  end

  defp run(opts \\ []),
    do: DeliveryAbsence.verdict(%{tenant_id: @tenant, as_of: @as_of}, opts)

  defp run_failing(leg, mode) do
    Process.put(:absence_failure, {leg, mode})
    run(reader: FailingReader)
  after
    Process.delete(:absence_failure)
  end

  describe "failed reads" do
    test "healthy control: the same data through the unmodified reader is confirmed_flowing" do
      assert run().verdict == :confirmed_flowing
      assert run(reader: FailingReader).verdict == :confirmed_flowing
    end

    for leg <- @legs, mode <- @modes do
      test "#{leg} with #{mode} maps to unavailable naming only the leg" do
        result = run_failing(unquote(leg), unquote(mode))

        assert result.verdict == :unavailable
        assert result.reason == :read_failed
        assert result.evidence == %{failed_read: unquote(leg)}
        assert result.as_of == @as_of
        assert is_map(result.window)
        refute result.verdict in Verdict.positive()
      end
    end
  end

  describe "real database failure" do
    test "a NUL byte in the tenant id fails in the database and maps to unavailable" do
      result = DeliveryAbsence.verdict(%{tenant_id: "tenant\0nul", as_of: @as_of})

      assert result.verdict == :unavailable
      assert result.reason == :read_failed
      assert result.evidence == %{failed_read: :unconfirmed}
    end
  end

  describe "programmer errors are not outages" do
    test "blank, nil and missing tenant_id raise ArgumentError" do
      for bad <- [nil, "", 123, :tenant] do
        assert_raise ArgumentError, fn ->
          DeliveryAbsence.verdict(%{tenant_id: bad, as_of: @as_of})
        end

        assert_raise ArgumentError, fn -> DeliveryAbsence.verdict(tenant_id: bad, as_of: @as_of) end
      end

      assert_raise ArgumentError, fn -> DeliveryAbsence.verdict(%{as_of: @as_of}) end
    end

    test "an unknown option raises ArgumentError" do
      assert_raise ArgumentError, ~r/unknown verdict option/, fn -> run(min_dispatchs: 5) end
    end

    test "an invalid option value raises instead of falling back to the default" do
      assert_raise ArgumentError, ~r/min_dispatches.*positive integer/, fn ->
        run(min_dispatches: -1)
      end

      assert_raise ArgumentError, ~r/stall_min_percent.*positive integer/, fn ->
        run(stall_min_percent: "x")
      end
    end

    test "a hole in the decision table raises and is not reported as unavailable" do
      thresholds = Verdict.defaults()

      healthy = %{
        as_of: @as_of,
        days: for(d <- 29..0//-1, do: {Date.add(DateTime.to_date(@as_of), -d), 10}),
        confirmed_horizon: true,
        confirmed_recent: true,
        dispatched_short: 5,
        dispatched_long: 5,
        unconfirmed: 0,
        judged: 20
      }

      assert Verdict.decide(healthy, thresholds).verdict == :confirmed_flowing

      error =
        assert_raise RuntimeError, fn ->
          Verdict.decide(%{healthy | confirmed_recent: :maybe}, thresholds)
        end

      refute error.message =~ "tenant"
      refute error.message =~ "maybe"
    end

    test "a non-boolean probe never reaches decide/2: the guard reports unavailable" do
      Process.put(:absence_failure, {:confirmed_recent, :bad_value})
      result = run(reader: FailingReader)
      Process.delete(:absence_failure)

      assert result.verdict == :unavailable
      assert result.evidence == %{failed_read: :confirmed_recent}
    end
  end

  describe "closed positive set" do
    test "unavailable is not positive and positive is exactly confirmed_flowing" do
      assert Verdict.positive() == [:confirmed_flowing]
      refute :unavailable in Verdict.positive()
      assert :unavailable in DeliveryAbsence.verdicts()
      assert DeliveryAbsence.verdict_reasons().unavailable == [:read_failed]
    end
  end
end
