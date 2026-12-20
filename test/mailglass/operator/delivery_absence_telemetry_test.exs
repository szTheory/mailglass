defmodule Mailglass.Operator.DeliveryAbsenceTelemetryTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @event [:mailglass, :delivery, :absence, :stop]

  @read_opts [lookback_hours: 168, unconfirmed_after_hours: 24, deferred_after_hours: 72]

  setup do
    tenant = "tenant-tel-#{System.unique_integer([:positive])}"
    handler_id = "absence-telemetry-#{System.unique_integer([:positive])}"
    test_pid = self()

    :telemetry.attach(
      handler_id,
      @event,
      fn _event, measurements, metadata, _config ->
        send(test_pid, {:absence_event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)

    {:ok, tenant: tenant}
  end

  defp filters(tenant), do: %{tenant_id: tenant, as_of: @as_of}

  defp getfluent_500!(tenant) do
    plan = [{0, 32, :unconfirmed} | for(d <- 1..13, do: {d, 36, :unconfirmed})]
    AbsenceFixtures.daily_traffic!(tenant, @as_of, plan)
  end

  describe "tracer" do
    test "a GetFluent-shaped tenant emits one event with counts, ages and the verdict", %{
      tenant: tenant
    } do
      rows = getfluent_500!(tenant)
      assert length(rows) == 500

      result = DeliveryAbsence.verdict(filters(tenant), telemetry: true)

      assert Enum.sort(Map.keys(result)) == [:as_of, :evidence, :reason, :verdict, :window]
      assert result.verdict == :unconfirmable

      assert_receive {:absence_event, measurements, metadata}, 1_000
      refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 50

      assert metadata == %{
               tenant_id: tenant,
               verdict: :unconfirmable,
               reason: :no_delivered_in_horizon
             }

      assert Enum.sort(Map.keys(measurements)) == [
               :dispatched_unconfirmed_count,
               :duration,
               :oldest_unconfirmed_age_seconds,
               :stuck_queued_count,
               :zero_days_now
             ]

      snapshot = DeliveryAbsence.read_tenant(Map.merge(filters(tenant), Map.new(@read_opts)))

      assert is_integer(measurements.duration) and measurements.duration >= 0
      assert measurements.dispatched_unconfirmed_count == result.evidence.unconfirmed
      assert measurements.dispatched_unconfirmed_count == snapshot.dispatched_unconfirmed.count
      assert measurements.stuck_queued_count == 0
      assert measurements.zero_days_now == 0

      assert measurements.oldest_unconfirmed_age_seconds ==
               DateTime.diff(@as_of, snapshot.dispatched_unconfirmed.oldest_dispatched_at)
    end

    test "without the option, or with telemetry: false, nothing is emitted", %{tenant: tenant} do
      getfluent_500!(tenant)

      assert %{verdict: :unconfirmable} = DeliveryAbsence.verdict(filters(tenant))
      assert %{verdict: :unconfirmable} = DeliveryAbsence.verdict(filters(tenant), telemetry: false)

      refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 100
    end

    test "exit_code/1 maps the unconfirmable verdict to 2" do
      assert DeliveryAbsence.exit_code(:unconfirmable) == 2
      assert map_size(DeliveryAbsence.exit_codes()) == 7
    end
  end

  defmodule LegReader do
    @moduledoc false
    # Delegates every read to the production reader except the leg named in the
    # process dictionary, which raises.

    alias Mailglass.Operator.DeliveryAbsence, as: Real

    def observation_context(f), do: Real.observation_context(f)
    def read_unconfirmed_count(f), do: Real.read_unconfirmed_count(f)
    def read_judged_dispatches(f), do: Real.read_judged_dispatches(f)
    def read_dispatch_baseline(f), do: Real.read_dispatch_baseline(f)
    def read_recent_dispatches(f), do: Real.read_recent_dispatches(f)

    def confirmation_observed?(f, hours) do
      name = if hours >= 720, do: :confirmed_horizon, else: :confirmed_recent
      guard(name)
      Real.confirmation_observed?(f, hours)
    end

    def read_tenant(f) do
      guard(:snapshot)
      Real.read_tenant(f)
    end

    defp guard(name) do
      if Process.get(:absence_failing_leg) == name, do: raise("boom #{name}")
    end
  end

  defmodule ExplodingReader do
    @moduledoc false
    def observation_context(_), do: raise(RuntimeError, "reader must not be reached")
  end

  defp hours_before(hours), do: DateTime.add(@as_of, -hours * 3600, :second)

  defp daily_plan(zero_days, n, count, kind) do
    last = zero_days + 1
    for d <- last..(last + n - 1), do: {d, count, kind}
  end

  defp event_for(tenant) do
    assert_receive {:absence_event, measurements, %{tenant_id: ^tenant} = metadata}, 1_000
    refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 50
    {measurements, metadata}
  end

  describe "emission matrix" do
    @fixtures [
      {:confirmed_flowing, :confirmed_flowing, :confirmations_current},
      {:silent, :silent, :zero_days_exceed_envelope},
      {:quiet, :quiet, :no_recent_dispatch},
      {:stalled, :stalled, :unconfirmed_share_high},
      {:insufficient_data, :insufficient_data, :below_dispatch_floor}
    ]

    defp plan_for(:confirmed_flowing), do: for(d <- 0..29, do: {d, 10, :confirmed})
    defp plan_for(:silent), do: daily_plan(12, 30, 10, :confirmed)
    defp plan_for(:quiet), do: daily_plan(2, 30, 10, :confirmed)

    defp plan_for(:stalled),
      do: for(d <- 4..33, do: {d, 10, :confirmed}) ++ for(d <- 0..3, do: {d, 100, :unconfirmed})

    defp plan_for(:insufficient_data), do: []

    for {name, verdict, reason} <- @fixtures do
      test "#{name}: one event matching the returned verdict and reason", %{tenant: tenant} do
        AbsenceFixtures.daily_traffic!(tenant, @as_of, plan_for(unquote(name)))

        # Non-vacuity: the fixture lands on the expected verdict with no option.
        baseline = DeliveryAbsence.verdict(filters(tenant))
        assert baseline.verdict == unquote(verdict)
        assert baseline.reason == unquote(reason)
        refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 50

        result = DeliveryAbsence.verdict(filters(tenant), telemetry: true)
        assert result == baseline

        {measurements, metadata} = event_for(tenant)

        assert metadata == %{tenant_id: tenant, verdict: result.verdict, reason: result.reason}

        assert Enum.sort(Map.keys(measurements)) == [
                 :dispatched_unconfirmed_count,
                 :duration,
                 :oldest_unconfirmed_age_seconds,
                 :stuck_queued_count,
                 :zero_days_now
               ]

        assert measurements.zero_days_now == result.evidence.zero_days_now
        assert is_integer(measurements.dispatched_unconfirmed_count)
        assert measurements.dispatched_unconfirmed_count >= 0
        assert is_integer(measurements.stuck_queued_count) and measurements.stuck_queued_count >= 0
      end
    end

    test "an empty tenant has a nil zero_days_now", %{tenant: tenant} do
      DeliveryAbsence.verdict(filters(tenant), telemetry: true)
      {measurements, _} = event_for(tenant)
      assert measurements.zero_days_now == nil
      assert measurements.oldest_unconfirmed_age_seconds == nil
    end
  end

  describe "unavailable" do
    for leg <- [:confirmed_horizon, :snapshot] do
      test "a failed #{leg} read emits :unavailable with zero counts", %{tenant: tenant} do
        AbsenceFixtures.daily_traffic!(tenant, @as_of, plan_for(:confirmed_flowing))
        Process.put(:absence_failing_leg, unquote(leg))

        result = DeliveryAbsence.verdict(filters(tenant), reader: LegReader, telemetry: true)

        assert result.verdict == :unavailable
        assert result.reason == :read_failed
        assert result.evidence == %{failed_read: unquote(leg)}

        {measurements, metadata} = event_for(tenant)
        assert metadata == %{tenant_id: tenant, verdict: :unavailable, reason: :read_failed}
        assert measurements.dispatched_unconfirmed_count == 0
        assert measurements.stuck_queued_count == 0
        assert measurements.oldest_unconfirmed_age_seconds == nil
        assert measurements.zero_days_now == nil
      end
    end

    test "with telemetry off the failing ordinary leg emits nothing and the snapshot leg is never read",
         %{tenant: tenant} do
      AbsenceFixtures.daily_traffic!(tenant, @as_of, plan_for(:confirmed_flowing))

      Process.put(:absence_failing_leg, :confirmed_horizon)
      result = DeliveryAbsence.verdict(filters(tenant), reader: LegReader, telemetry: false)
      assert result.verdict == :unavailable

      Process.put(:absence_failing_leg, :snapshot)
      result = DeliveryAbsence.verdict(filters(tenant), reader: LegReader)
      assert result.verdict == :confirmed_flowing

      refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 100
    end
  end

  describe "counts" do
    test "stuck queued rows count as stuck queued and not as unconfirmed", %{tenant: tenant} do
      AbsenceFixtures.daily_traffic!(tenant, @as_of, plan_for(:confirmed_flowing))

      for minutes <- [180, 180] do
        at = DateTime.add(@as_of, -minutes * 60, :second)

        AbsenceFixtures.insert_delivery!(%{
          tenant_id: tenant,
          status: :queued,
          last_event_type: :queued,
          inserted_at: at,
          last_event_at: at
        })
      end

      young = DateTime.add(@as_of, -5 * 60, :second)

      AbsenceFixtures.insert_delivery!(%{
        tenant_id: tenant,
        status: :queued,
        last_event_type: :queued,
        inserted_at: young,
        last_event_at: young
      })

      DeliveryAbsence.verdict(filters(tenant), telemetry: true)
      {measurements, _} = event_for(tenant)

      assert measurements.stuck_queued_count == 2
      assert measurements.dispatched_unconfirmed_count == 0
    end

    test "the oldest unconfirmed age is measured from as_of", %{tenant: tenant} do
      at = hours_before(50)

      AbsenceFixtures.insert_delivery!(%{
        tenant_id: tenant,
        dispatched_at: at,
        last_event_at: at
      })

      DeliveryAbsence.verdict(filters(tenant), telemetry: true)
      {measurements, _} = event_for(tenant)

      assert measurements.dispatched_unconfirmed_count == 1
      assert measurements.oldest_unconfirmed_age_seconds == 180_000
    end
  end

  describe "emission discipline" do
    test "one call is one event and two calls are two", %{tenant: tenant} do
      DeliveryAbsence.verdict(filters(tenant), telemetry: true)
      assert_receive {:absence_event, _, %{tenant_id: ^tenant}}, 1_000
      refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 50

      DeliveryAbsence.verdict(filters(tenant), telemetry: true)
      DeliveryAbsence.verdict(filters(tenant), telemetry: true)
      assert_receive {:absence_event, _, %{tenant_id: ^tenant}}, 1_000
      assert_receive {:absence_event, _, %{tenant_id: ^tenant}}, 1_000
      refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 50
    end

    test "default off: no event without the option", %{tenant: tenant} do
      AbsenceFixtures.daily_traffic!(tenant, @as_of, plan_for(:confirmed_flowing))
      DeliveryAbsence.verdict(filters(tenant))
      refute_receive {:absence_event, _, %{tenant_id: ^tenant}}, 100
    end

    test "a raising handler does not break the call", %{tenant: tenant} do
      raiser = "absence-raiser-#{System.unique_integer([:positive])}"
      on_exit(fn -> :telemetry.detach(raiser) end)

      :telemetry.attach(raiser, @event, fn _, _, _, _ -> raise "handler boom" end, nil)

      log =
        ExUnit.CaptureLog.capture_log(fn ->
          assert %{verdict: :insufficient_data} =
                   DeliveryAbsence.verdict(filters(tenant), telemetry: true)
        end)

      assert log =~ "handler"
    end

    test "an invalid telemetry value raises before any read" do
      for bad <- [:yes, 1, nil] do
        assert_raise ArgumentError, ~r/telemetry/, fn ->
          DeliveryAbsence.verdict(%{tenant_id: "t", as_of: @as_of},
            reader: ExplodingReader,
            telemetry: bad
          )
        end
      end

      assert_raise ArgumentError, ~r/unknown verdict option/, fn ->
        DeliveryAbsence.verdict(%{tenant_id: "t", as_of: @as_of}, bogus: 1)
      end
    end
  end
end
