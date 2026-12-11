defmodule Mailglass.Operator.DeliveryAbsenceVerdictTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]

  @evidence_keys ~w(baseline_dispatches active_days history_days last_dispatch_day zero_days_now
                    envelope_days dispatched_short dispatched_long unconfirmed judged
                    confirmed_horizon confirmed_recent)a
                 |> Enum.sort()

  @window_keys ~w(baseline_days proof_horizon_hours stall_lookback_hours stall_recent_hours
                  unconfirmed_after_hours deferred_after_hours)a
               |> Enum.sort()

  defp verdict(tenant), do: DeliveryAbsence.verdict(%{tenant_id: tenant, as_of: @as_of})

  defp getfluent_500!(tenant) do
    plan = [{0, 32, :unconfirmed} | for(d <- 1..13, do: {d, 36, :unconfirmed})]
    AbsenceFixtures.daily_traffic!(tenant, @as_of, plan)
  end

  describe "tracer" do
    test "500 sent rows over 14 days and no delivered anywhere is unconfirmable, never stalled" do
      rows = getfluent_500!("tenant-gf")
      assert length(rows) == 500

      result = verdict("tenant-gf")

      assert result.verdict == :unconfirmable
      assert result.reason == :no_delivered_in_horizon
      refute result.verdict == :stalled
      assert result.evidence.confirmed_horizon == false
      assert result.evidence.baseline_dispatches == 500
    end

    test "thirty days of confirmed daily traffic including today is confirmed_flowing" do
      plan = for d <- 0..29, do: {d, 10, :confirmed}
      AbsenceFixtures.daily_traffic!("tenant-ok", @as_of, plan)

      result = verdict("tenant-ok")

      assert result.verdict == :confirmed_flowing
      assert result.reason == :confirmations_current
      assert result.evidence.confirmed_horizon == true
      assert result.evidence.confirmed_recent == true
    end

    test "the result has a closed shape and no binary evidence" do
      getfluent_500!("tenant-shape")
      result = verdict("tenant-shape")

      assert Enum.sort(Map.keys(result)) == [:as_of, :evidence, :reason, :verdict, :window]
      assert Enum.sort(Map.keys(result.evidence)) == @evidence_keys
      assert Enum.sort(Map.keys(result.window)) == @window_keys
      assert result.as_of == @as_of
      assert result.verdict in DeliveryAbsence.verdicts()
      assert result.reason in DeliveryAbsence.verdict_reasons()[result.verdict]

      refute Enum.any?(Map.values(result.evidence), &is_binary/1)
    end

    test "the Phase 186 read model keeps its five keys and three-key window" do
      getfluent_500!("tenant-186")
      result = DeliveryAbsence.read_tenant(%{tenant_id: "tenant-186", as_of: @as_of})

      assert Enum.sort(Map.keys(result)) ==
               [:as_of, :dispatched_unconfirmed, :stuck_queued, :tenant_id, :window]

      assert Enum.sort(Map.keys(result.window)) ==
               [:lookback_hours, :queued_lookback_hours, :unconfirmed_after_hours]
    end
  end
end
