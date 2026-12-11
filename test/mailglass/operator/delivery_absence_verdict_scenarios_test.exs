defmodule Mailglass.Operator.DeliveryAbsenceVerdictScenariosTest do
  # The research fixture matrix run end to end through Postgres. Every call to
  # `verdict/2` passes an explicit `as_of`; nothing here reads the clock.
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]

  defp verdict(tenant, opts \\ []),
    do: DeliveryAbsence.verdict(%{tenant_id: tenant, as_of: @as_of}, opts)

  defp hours_before(hours), do: DateTime.add(@as_of, -hours * 3600, :second)

  # `{days_ago, count, kind}` entries for `n` consecutive days whose newest day
  # leaves `zero_days` empty days before today.
  defp daily_plan(zero_days, n, count, kind) do
    last = zero_days + 1
    for d <- last..(last + n - 1), do: {d, count, kind}
  end

  # Active days spaced by `gaps` (empty days between neighbours), newest gap first.
  defp gapped_plan(zero_days, gaps, count, kind) do
    start = zero_days + 1
    offsets = Enum.scan(gaps, start, fn gap, prev -> prev + gap + 1 end)
    for d <- [start | offsets], do: {d, count, kind}
  end

  defp seed!(tenant, plan), do: AbsenceFixtures.daily_traffic!(tenant, @as_of, plan)

  defp confirmed_30_days!(tenant),
    do: seed!(tenant, for(d <- 0..29, do: {d, 10, :confirmed}))

  # Unconfirmed candidates the read model must count: dispatched at least
  # `min_hours` ago and no longer ago than `max_hours`, never delivered.
  defp expected_unconfirmed(entries, min_hours, max_hours) do
    newest = hours_before(min_hours)
    oldest = hours_before(max_hours)

    Enum.count(entries, fn e ->
      is_nil(e.delivered_at) and e.last_event_type == :dispatched and
        DateTime.compare(e.dispatched_at, newest) != :gt and
        DateTime.compare(e.dispatched_at, oldest) != :lt
    end)
  end

  defp getfluent_500!(tenant) do
    plan = [{0, 32, :unconfirmed} | for(d <- 1..13, do: {d, 36, :unconfirmed})]
    AbsenceFixtures.daily_traffic!(tenant, @as_of, plan)
  end

  # Confirmed until three days ago, then 100 unconfirmed a day through today.
  defp stalled_plan do
    for(d <- 4..33, do: {d, 10, :confirmed}) ++ for(d <- 0..3, do: {d, 100, :unconfirmed})
  end

  describe "healthy and unconfirmable tenants" do
    test "F1: thirty days of confirmed traffic with today present is confirmed_flowing" do
      entries = confirmed_30_days!("tenant-f1")
      result = verdict("tenant-f1")

      assert result.verdict == :confirmed_flowing
      assert result.reason == :confirmations_current
      assert result.evidence.baseline_dispatches == length(entries)
      assert result.evidence.zero_days_now == 0
    end

    test "F2: 500 sent rows and no delivery is unconfirmable even with the stall count lowered" do
      # Kills: dropping the confirmation requirement from the stalled row.
      getfluent_500!("tenant-f2")

      for opts <- [[], [stall_min_candidates: 1]] do
        result = verdict("tenant-f2", opts)

        assert result.verdict == :unconfirmable
        assert result.reason == :no_delivered_in_horizon
        assert result.evidence.confirmed_horizon == false
      end
    end

    test "F15: 200 queued rows and nothing dispatched is insufficient_data, never positive" do
      for i <- 1..200 do
        at = hours_before(2 + rem(i, 20))

        AbsenceFixtures.insert_delivery!(%{
          tenant_id: "tenant-f15",
          status: :queued,
          last_event_type: :queued,
          inserted_at: at,
          last_event_at: at
        })
      end

      result = verdict("tenant-f15")

      assert result.verdict == :insufficient_data
      assert result.evidence.baseline_dispatches == 0
      refute result.verdict in [:confirmed_flowing]
    end
  end

  describe "silence" do
    test "F3: thirty confirmed daily days then twelve zero days is silent, never flowing" do
      # Kills: reading a long silence as healthy.
      seed!("tenant-f3", daily_plan(12, 30, 10, :confirmed))
      result = verdict("tenant-f3")

      assert result.verdict == :silent
      assert result.reason == :zero_days_exceed_envelope
      assert result.evidence.zero_days_now == 12
      assert result.evidence.envelope_days == 2
    end

    test "F3b: thirty confirmed daily days then six zero days is silent" do
      # A never-flowing regression. It does not kill the open-run mutant (29
      # zero gaps keep the envelope at 2 whether or not the open run counts).
      seed!("tenant-f3b", daily_plan(6, 30, 10, :confirmed))
      result = verdict("tenant-f3b")

      assert result.verdict == :silent
      assert result.evidence.zero_days_now == 6
    end

    test "F3c: sparse baseline then a five-day open run is silent (open run never learned)" do
      # Kills: counting the ongoing outage as a gap. Closed gaps are [1, 1, 1]
      # so the envelope is 2; with the open run appended the gaps become
      # [1, 1, 1, 5], the envelope 10, and the verdict flips to quiet.
      seed!("tenant-f3c", for(d <- [12, 10, 8, 6], do: {d, 10, :confirmed}))
      result = verdict("tenant-f3c")

      assert result.verdict == :silent
      assert result.evidence.zero_days_now == 5
      assert result.evidence.envelope_days == 2
    end

    test "F4: a never-confirmed history then twelve zero days is silent" do
      # Kills: evaluating unconfirmable before silent.
      seed!("tenant-f4", daily_plan(12, 30, 10, :unconfirmed))
      result = verdict("tenant-f4")

      assert result.verdict == :silent
      assert result.evidence.confirmed_horizon == false
    end

    test "F8: a six-day prior outage widens the envelope but twelve zero days stay silent" do
      # Kills: removing the envelope cap (an uncapped envelope is 12 and reads quiet).
      seed!("tenant-f8", gapped_plan(12, [0, 0, 0, 6, 0, 0, 0, 0], 10, :confirmed))
      result = verdict("tenant-f8")

      assert result.verdict == :silent
      assert result.evidence.envelope_days == 10
      assert result.evidence.zero_days_now == 12
    end

    test "F9: a nine-day prior gap is dropped; five zero days are silent, four are quiet" do
      # Kills: keeping gaps of seven days or more in the baseline.
      gaps = [0, 0, 2, 0, 0, 9, 0, 2]

      seed!("tenant-f9-silent", gapped_plan(5, gaps, 10, :confirmed))
      silent = verdict("tenant-f9-silent")
      assert silent.verdict == :silent
      assert silent.evidence.envelope_days == 4

      seed!("tenant-f9-quiet", gapped_plan(4, gaps, 10, :confirmed))
      quiet = verdict("tenant-f9-quiet")
      assert quiet.verdict == :quiet
      assert quiet.reason == :no_recent_dispatch
      assert quiet.evidence.envelope_days == 4
    end
  end

  describe "stalled channels" do
    test "F10: confirmed until day -4 then 100 unconfirmed a day is stalled" do
      entries = seed!("tenant-f10", stalled_plan())
      result = verdict("tenant-f10")

      assert result.verdict == :stalled
      assert result.reason == :unconfirmed_share_high
      assert result.evidence.unconfirmed == expected_unconfirmed(entries, 24, 168)
      assert result.evidence.confirmed_horizon == true
    end

    test "F10b: traffic that simply ends on a live channel is not mistaken for a stall" do
      # Confirmed daily until three days ago: two zero days, envelope 2, quiet.
      seed!("tenant-f10-quiet", daily_plan(2, 30, 10, :confirmed))
      quiet = verdict("tenant-f10-quiet")
      assert quiet.verdict == :quiet
      assert quiet.reason == :no_recent_dispatch

      # One more day of silence crosses the envelope: silent, still not stalled.
      seed!("tenant-f10-silent", daily_plan(3, 30, 10, :confirmed))
      silent = verdict("tenant-f10-silent")
      assert silent.verdict == :silent
    end

    test "F11: deferred rows count as unconfirmed only after the deferral horizon" do
      # Kills: ignoring the deferral horizon.
      for {hours, expected_verdict, expected_unconfirmed} <-
            [{30, :confirmed_flowing, 0}, {80, :stalled, 50}] do
        tenant = "tenant-f11-#{hours}"
        confirmed_30_days!(tenant)

        specs =
          for _ <- 1..50,
              do: %{dispatched_at: hours_before(hours), last_event_type: :deferred}

        AbsenceFixtures.insert_many!(tenant, specs)

        result = verdict(tenant)

        assert result.verdict == expected_verdict, "deferred at #{hours}h"
        assert result.evidence.unconfirmed == expected_unconfirmed, "deferred at #{hours}h"

        if expected_verdict == :stalled, do: assert(result.reason == :unconfirmed_share_high)
      end
    end

    test "F12: one unconfirmed row among a thousand on a live channel stays flowing" do
      # Kills: a count-above-zero trigger on the stall rule.
      plan = for(d <- 0..29, d != 1, do: {d, 10, :confirmed}) ++ [{1, 1000, :confirmed}]
      seed!("tenant-f12", plan)

      AbsenceFixtures.insert_many!("tenant-f12", [%{dispatched_at: hours_before(30)}])
      result = verdict("tenant-f12")

      assert result.verdict == :confirmed_flowing
      assert result.evidence.unconfirmed == 1
    end
  end

  describe "tenant isolation" do
    test "F13: a stalled tenant and a healthy tenant never influence each other" do
      # Kills: a missing tenant scope on any of the six reads.
      a_entries = seed!("tenant-f13-a", stalled_plan())
      b_entries = confirmed_30_days!("tenant-f13-b")

      a = verdict("tenant-f13-a")
      b = verdict("tenant-f13-b")

      assert a.verdict == :stalled
      assert b.verdict == :confirmed_flowing

      assert a.evidence.baseline_dispatches == length(a_entries)
      assert b.evidence.baseline_dispatches == length(b_entries)
      assert a.evidence.unconfirmed == expected_unconfirmed(a_entries, 24, 168)
      assert b.evidence.unconfirmed == 0
      assert a.evidence.judged != b.evidence.judged
      assert b.evidence.judged == expected_judged(b_entries)
    end

    defp expected_judged(entries) do
      newest = hours_before(24)
      oldest = hours_before(168)

      Enum.count(entries, fn e ->
        DateTime.compare(e.dispatched_at, newest) != :gt and
          DateTime.compare(e.dispatched_at, oldest) != :lt
      end)
    end
  end

  describe "read-level threshold sensitivities" do
    test "proof_horizon_hours: delivery seen only twenty days ago" do
      seed!(
        "tenant-horizon",
        for(d <- 20..49, do: {d, 10, :confirmed}) ++ for(d <- 0..19, do: {d, 10, :unconfirmed})
      )

      default = verdict("tenant-horizon")
      assert default.verdict == :stalled
      assert default.evidence.confirmed_horizon == true

      short = verdict("tenant-horizon", proof_horizon_hours: 240)
      assert short.verdict == :unconfirmable
      assert short.evidence.confirmed_horizon == false
    end

    test "stall_recent_hours: a delivery 60 hours ago with five dispatches in the last day" do
      tenant = "tenant-recent"
      seed!(tenant, for(d <- 4..33, do: {d, 10, :confirmed}))

      AbsenceFixtures.insert_many!(
        tenant,
        for(_ <- 1..10, do: %{dispatched_at: hours_before(60), confirmed: true}) ++
          for(_ <- 1..5, do: %{dispatched_at: hours_before(6)})
      )

      default = verdict(tenant)
      assert default.verdict == :confirmed_flowing
      assert default.evidence.confirmed_recent == true

      tight = verdict(tenant, stall_recent_hours: 48)
      assert tight.verdict == :stalled
      assert tight.reason == :confirmations_stopped
      assert tight.evidence.confirmed_recent == false
    end

    test "unconfirmed_after_hours: rows 30 hours old count at 24 and not at 48" do
      tenant = "tenant-after"
      confirmed_30_days!(tenant)

      AbsenceFixtures.insert_many!(
        tenant,
        for(_ <- 1..5, do: %{dispatched_at: hours_before(30)})
      )

      assert verdict(tenant).evidence.unconfirmed == 5
      assert verdict(tenant, unconfirmed_after_hours: 48).evidence.unconfirmed == 0
    end

    test "deferred_after_hours: deferred rows 50 hours old are excluded at 72 and counted at 24" do
      tenant = "tenant-deferred"
      confirmed_30_days!(tenant)

      AbsenceFixtures.insert_many!(
        tenant,
        for(_ <- 1..5, do: %{dispatched_at: hours_before(50), last_event_type: :deferred})
      )

      assert verdict(tenant).evidence.unconfirmed == 0
      assert verdict(tenant, deferred_after_hours: 24).evidence.unconfirmed == 5
    end

    test "stall_lookback_hours: a cluster 120 hours old counts at 168 and not at 96" do
      tenant = "tenant-lookback"
      confirmed_30_days!(tenant)

      AbsenceFixtures.insert_many!(
        tenant,
        for(_ <- 1..5, do: %{dispatched_at: hours_before(120)})
      )

      assert verdict(tenant).evidence.unconfirmed == 5
      assert verdict(tenant, stall_lookback_hours: 96).evidence.unconfirmed == 0
    end
  end
end
