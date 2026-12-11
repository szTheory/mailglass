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
end
