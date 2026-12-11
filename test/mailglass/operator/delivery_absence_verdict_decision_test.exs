defmodule Mailglass.Operator.DeliveryAbsenceVerdictDecisionTest do
  # Pure decision-table proof: no database. Every expectation below is written
  # from the research truth table and the precedence order, never by reading
  # `Verdict.decide/2`.
  use ExUnit.Case, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.Operator.DeliveryAbsence.Verdict

  # 2026-06-15 is a Monday.
  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @today ~D[2026-06-15]

  @read_level_keys [
    :unconfirmed_after_hours,
    :deferred_after_hours,
    :stall_lookback_hours,
    :stall_recent_hours,
    :proof_horizon_hours
  ]

  # ------------------------------------------------------------------
  # Builders
  # ------------------------------------------------------------------

  defp day(offset, count), do: {Date.add(@today, -offset), count}

  # Ascending `{Date, count}` list from offsets (days before today), any order.
  defp days_at(offsets, count \\ 10) do
    offsets |> Enum.sort(:desc) |> Enum.map(&day(&1, count))
  end

  # `n` consecutive active days whose most recent one leaves `zero_days` empty
  # days before today (the last active day sits `zero_days + 1` days back).
  defp daily(zero_days, n \\ 30) do
    last = zero_days + 1
    days_at((last + n - 1)..last//-1)
  end

  # Active days spaced by `gaps` (empty days between neighbours), most recent
  # gap first. The most recent active day leaves `zero_days` empty days.
  defp gapped(zero_days, gaps, count \\ 10) do
    start = zero_days + 1
    offsets = Enum.scan(gaps, start, fn gap, prev -> prev + gap + 1 end)
    days_at([start | offsets], count)
  end

  defp healthy(overrides \\ []) do
    base = %{
      as_of: @as_of,
      days: days_at(29..0//-1),
      dispatched_short: 5,
      dispatched_long: 60,
      confirmed_horizon: true,
      confirmed_recent: true,
      unconfirmed: 0,
      judged: 200
    }

    Map.merge(base, Map.new(overrides))
  end

  # A tenant that has stopped dispatching: nothing recent, nothing judged.
  defp idle(days, overrides \\ []) do
    healthy(
      Keyword.merge(
        [days: days, dispatched_short: 0, dispatched_long: 0, unconfirmed: 0, judged: 0],
        overrides
      )
    )
  end

  defp decide(inputs, thresholds \\ %{}),
    do: Verdict.decide(inputs, Map.merge(Verdict.defaults(), Map.new(thresholds)))

  defp assert_verdict(result, verdict, reason) do
    assert {result.verdict, result.reason} == {verdict, reason}
    result
  end

  # ------------------------------------------------------------------
  # Test 1: the sample floor
  # ------------------------------------------------------------------

  describe "sample floor" do
    test "six dispatches then five zero days is insufficient_data, never silent" do
      result = decide(idle(days_at(11..6//-1, 1)))

      assert_verdict(result, :insufficient_data, :below_dispatch_floor)
      # The silence rule alone would have fired: the floor is what holds it back.
      assert result.evidence.zero_days_now > result.evidence.envelope_days
    end

    test "1000 a day for five days only is insufficient_data (history too short)" do
      result = decide(healthy(days: days_at(4..0//-1, 1000)))

      assert_verdict(result, :insufficient_data, :history_too_short)
      assert result.evidence.baseline_dispatches == 5000
    end

    test "no dispatches at all is insufficient_data" do
      result = decide(idle([]))

      assert_verdict(result, :insufficient_data, :below_dispatch_floor)
      assert result.evidence.baseline_dispatches == 0
      assert result.evidence.last_dispatch_day == nil
    end

    test "forty dispatches on two active days is below the active-days floor" do
      result = decide(healthy(days: days_at([10, 0], 20)))

      assert_verdict(result, :insufficient_data, :below_active_days_floor)
      assert result.evidence.baseline_dispatches == 40
    end
  end

  # ------------------------------------------------------------------
  # Test 2: silence
  # ------------------------------------------------------------------

  describe "silence" do
    test "thirty daily days then twelve zero days is silent, never flowing" do
      result = decide(idle(daily(12)))

      assert_verdict(result, :silent, :zero_days_exceed_envelope)
      assert result.evidence.zero_days_now == 12
      assert result.evidence.envelope_days == 2
    end

    test "thirty daily days then six zero days is silent (never-flowing regression)" do
      # Does NOT kill the open-run mutant: 29 zero gaps keep p90 at 0 with or
      # without the open run. The sparse fixture below is the killer.
      result = decide(idle(daily(6)))

      assert_verdict(result, :silent, :zero_days_exceed_envelope)
      assert result.evidence.zero_days_now == 6
    end

    test "sparse baseline with a five-day open run is silent (open run never taught as normal)" do
      # Active days 12, 10, 8 and 6 days back, ten dispatches each. Closed gaps
      # [1, 1, 1], nearest-rank p90 = 1, envelope max(2, 2 * 1) = 2, open run 5.
      # An implementation that appends the open run gets gaps [1, 1, 1, 5],
      # p90 = 5, envelope min(10, 10) = 10, and reads quiet instead.
      result = decide(idle(days_at([12, 10, 8, 6]), confirmed_recent: false))

      assert_verdict(result, :silent, :zero_days_exceed_envelope)
      assert result.evidence.zero_days_now == 5
      assert result.evidence.envelope_days == 2
      assert result.evidence.baseline_dispatches == 40
    end

    test "a six-day prior outage widens the envelope but the cap keeps twelve zero days silent" do
      # Eight gaps in total (fewer than ten), so p90 is the maximum, 6:
      # 2 * 6 = 12 is clamped to 10. Without the cap the envelope is 12 and the
      # twelve zero days would read quiet.
      result = decide(idle(gapped(12, [0, 0, 0, 6, 0, 0, 0, 0])))

      assert_verdict(result, :silent, :zero_days_exceed_envelope)
      assert result.evidence.envelope_days == 10
      assert result.evidence.zero_days_now == 12
    end

    test "a nine-day prior gap is dropped from the baseline" do
      # Retained gaps [0, 0, 2, 0, 0, 0, 2] (seven, so p90 is the maximum 2):
      # envelope 4. Kept, the 9 would make the envelope 10.
      gaps = [0, 0, 2, 0, 0, 9, 0, 2]

      silent = decide(idle(gapped(5, gaps)))
      assert_verdict(silent, :silent, :zero_days_exceed_envelope)
      assert silent.evidence.envelope_days == 4

      quiet = decide(idle(gapped(4, gaps)))
      assert_verdict(quiet, :quiet, :no_recent_dispatch)
      assert quiet.evidence.envelope_days == 4
    end
  end

  # ------------------------------------------------------------------
  # Test 3: envelope arithmetic
  # ------------------------------------------------------------------

  describe "envelope arithmetic" do
    test "a daily sender is quiet at two zero days and silent at three" do
      assert_verdict(decide(idle(daily(2))), :quiet, :no_recent_dispatch)
      assert_verdict(decide(idle(daily(3))), :silent, :zero_days_exceed_envelope)
    end

    test "exactly one six-day gap gives envelope ten: quiet at ten zero days, silent at eleven" do
      gaps = [0, 6, 0]

      quiet = decide(idle(gapped(10, gaps)))
      assert_verdict(quiet, :quiet, :no_recent_dispatch)
      assert quiet.evidence.envelope_days == 10

      silent = decide(idle(gapped(11, gaps)))
      assert_verdict(silent, :silent, :zero_days_exceed_envelope)
      assert silent.evidence.envelope_days == 10
    end

    test "nearest rank: ten gaps use the second largest, nine gaps use the maximum" do
      # Ten gaps (nine 1s, one 6): rank 9 of 10 is a 1, envelope 2.
      ten = decide(idle(gapped(3, [1, 1, 1, 1, 6, 1, 1, 1, 1, 1])))
      assert_verdict(ten, :silent, :zero_days_exceed_envelope)
      assert ten.evidence.envelope_days == 2

      # Nine gaps (eight 1s, one 6): rank 9 of 9 is the 6, envelope 10.
      nine = decide(idle(gapped(3, [1, 1, 1, 1, 6, 1, 1, 1, 1])))
      assert_verdict(nine, :quiet, :no_recent_dispatch)
      assert nine.evidence.envelope_days == 10
    end
  end

  # ------------------------------------------------------------------
  # Test 4: a long weekend is not silence
  # ------------------------------------------------------------------

  describe "weekday sender" do
    defp weekdays(last_date) do
      assert Date.day_of_week(last_date) <= 5

      for date <- Date.range(Date.add(last_date, -35), last_date),
          Date.day_of_week(date) <= 5,
          do: {date, 10}
    end

    test "a Monday to Friday sender over a long weekend is quiet, not silent" do
      # Last dispatch Thursday 2026-06-11; Friday, Saturday, Sunday are zero days.
      thursday = Date.add(@today, -4)
      assert Date.day_of_week(thursday) == 4

      result = decide(idle(weekdays(thursday)))

      assert_verdict(result, :quiet, :no_recent_dispatch)
      assert result.evidence.zero_days_now == 3
      assert result.evidence.envelope_days == 4
    end

    test "the same sender is still quiet at four zero days and silent at five" do
      assert_verdict(
        decide(idle(weekdays(Date.add(@today, -5)))),
        :quiet,
        :no_recent_dispatch
      )

      assert_verdict(
        decide(idle(weekdays(Date.add(@today, -6)))),
        :silent,
        :zero_days_exceed_envelope
      )
    end
  end

  # ------------------------------------------------------------------
  # Test 5: precedence
  # ------------------------------------------------------------------

  describe "precedence" do
    test "a never-confirmed history then twelve zero days is silent" do
      result = decide(idle(daily(12), confirmed_horizon: false, confirmed_recent: false))

      assert_verdict(result, :silent, :zero_days_exceed_envelope)
    end

    test "a never-confirmed history that is still sending is unconfirmable" do
      result = decide(healthy(confirmed_horizon: false, confirmed_recent: false))

      assert_verdict(result, :unconfirmable, :no_delivered_in_horizon)
    end

    test "the floor outranks both silence and unconfirmability" do
      inputs = idle(days_at(11..6//-1, 1), confirmed_horizon: false, confirmed_recent: false)

      assert_verdict(decide(inputs), :insufficient_data, :below_dispatch_floor)
    end

    test "decide/2 never produces unavailable (that verdict belongs to the guard)" do
      refute Enum.any?(
               [healthy(), idle(daily(12)), idle([]), healthy(confirmed_horizon: false)],
               &(decide(&1).verdict == :unavailable)
             )
    end

    test "well-formed inputs never reach the raising clause; a malformed probe does" do
      # Boolean probes always match an earlier row or the positive row. A
      # non-boolean probe is the only way into the final clause, so this test
      # is the only one that can tell a raising clause from a positive default.
      malformed = healthy(confirmed_recent: :maybe, dispatched_short: 5, unconfirmed: 0)

      assert_raise RuntimeError, ~r/decision table has a hole/, fn -> decide(malformed) end

      assert_verdict(
        decide(healthy(confirmed_recent: true)),
        :confirmed_flowing,
        :confirmations_current
      )
    end

    test "rule order: each row beats the next row when both hold" do
      # insufficient over silent: both hold (the silence numbers exceed the envelope)
      floor = decide(idle(days_at(11..6//-1, 1)))
      assert floor.verdict == :insufficient_data
      assert floor.evidence.zero_days_now > floor.evidence.envelope_days

      # silent over unconfirmable: a never-confirmed tenant gone dark
      silent = decide(idle(daily(12), confirmed_horizon: false))
      assert silent.verdict == :silent

      # unconfirmable over stalled: stall numbers are hot on both rules, but no
      # delivery was ever seen in the horizon
      unconfirmable =
        decide(
          healthy(
            confirmed_horizon: false,
            confirmed_recent: false,
            unconfirmed: 50,
            judged: 100,
            dispatched_long: 40
          )
        )

      assert unconfirmable.verdict == :unconfirmable

      # stalled over quiet: nothing was dispatched in the last day (quiet would
      # hold) yet 5 of 20 judged rows are unconfirmed on a live channel
      stalled = decide(healthy(dispatched_short: 0, unconfirmed: 5, judged: 20))
      assert stalled.verdict == :stalled
    end
  end

  # ------------------------------------------------------------------
  # Test 6: the stall rule
  # ------------------------------------------------------------------

  describe "stall rule" do
    test "rule (a) alone: three unconfirmed of twenty on a live channel" do
      result = decide(healthy(unconfirmed: 3, judged: 20))

      assert_verdict(result, :stalled, :unconfirmed_share_high)
    end

    test "rule (b) alone: confirmations stopped while dispatching" do
      result =
        decide(healthy(unconfirmed: 2, judged: 500, dispatched_long: 40, confirmed_recent: false))

      assert_verdict(result, :stalled, :confirmations_stopped)
    end

    test "one unconfirmed of a thousand on a live channel is still flowing" do
      result = decide(healthy(unconfirmed: 1, judged: 1000))

      assert_verdict(result, :confirmed_flowing, :confirmations_current)
    end

    test "two unconfirmed of five is quiet: a high share of too few rows" do
      result = decide(healthy(unconfirmed: 2, judged: 5))

      assert_verdict(result, :quiet, :too_few_unconfirmed_to_judge)
    end

    test "rule (a) numbers without any confirmation in the horizon are unconfirmable" do
      result =
        decide(
          healthy(
            confirmed_horizon: false,
            confirmed_recent: false,
            unconfirmed: 3,
            judged: 20
          )
        )

      assert_verdict(result, :unconfirmable, :no_delivered_in_horizon)
    end
  end

  describe "confirmation guards" do
    test "no dispatch inside the proof horizon is neither unconfirmable nor stalled" do
      # The envelope is widened by configuration so silence does not take over:
      # the last dispatch is 44 days back, outside the 30-day proof horizon.
      # Unconfirmable needs a dispatch inside the horizon and stalled needs a
      # confirmation inside it, so each row guards its own condition.
      inputs =
        healthy(
          days: days_at([50, 48, 46, 44]),
          confirmed_horizon: false,
          confirmed_recent: false,
          unconfirmed: 3,
          judged: 20
        )

      result = decide(inputs, %{envelope_floor_days: 60, envelope_cap_days: 60})

      assert_verdict(result, :quiet, :no_recent_confirmation)
    end
  end

  # ------------------------------------------------------------------
  # Test 7: quiet and the single positive
  # ------------------------------------------------------------------

  describe "quiet and positive" do
    test "no recent dispatch is quiet" do
      result = decide(healthy(dispatched_short: 0, dispatched_long: 0))

      assert_verdict(result, :quiet, :no_recent_dispatch)
    end

    test "a recent dispatch with no recent confirmation and fewer than three recent is quiet" do
      result = decide(healthy(dispatched_short: 2, dispatched_long: 2, confirmed_recent: false))

      assert_verdict(result, :quiet, :no_recent_confirmation)
    end

    test "recent dispatch, both probes true and a low share is the only positive" do
      result = decide(healthy())

      assert_verdict(result, :confirmed_flowing, :confirmations_current)
      assert Verdict.positive() == [:confirmed_flowing]
    end
  end

  # ------------------------------------------------------------------
  # Test 8: boundary table, one fixture on each side of every number
  # ------------------------------------------------------------------

  describe "boundary table" do
    defp flowing_inputs(days), do: healthy(days: days)

    test "min_dispatches: 9 versus 10" do
      assert_verdict(
        decide(flowing_inputs(days_at([8, 4, 0], 3))),
        :insufficient_data,
        :below_dispatch_floor
      )

      assert decide(flowing_inputs(days_at([8, 4, 0], 3) |> bump_last())).verdict ==
               :confirmed_flowing
    end

    defp bump_last(days) do
      {date, count} = List.last(days)
      List.replace_at(days, -1, {date, count + 1})
    end

    test "min_active_days: 2 versus 3" do
      assert_verdict(
        decide(flowing_inputs(days_at([10, 0], 10))),
        :insufficient_data,
        :below_active_days_floor
      )

      assert decide(flowing_inputs(days_at([10, 5, 0], 10))).verdict == :confirmed_flowing
    end

    test "min_history_days: 6 versus 7" do
      assert_verdict(
        decide(flowing_inputs(days_at([6, 3, 0]))),
        :insufficient_data,
        :history_too_short
      )

      assert decide(flowing_inputs(days_at([7, 3, 0]))).verdict == :confirmed_flowing
    end

    test "envelope: zero days equal to it versus one above it" do
      assert decide(idle(daily(2))).verdict == :quiet
      assert decide(idle(daily(3))).verdict == :silent
    end

    test "envelope_cap_days: ten versus eleven zero days with a widening gap" do
      assert decide(idle(gapped(10, [0, 6, 0]))).verdict == :quiet
      assert decide(idle(gapped(11, [0, 6, 0]))).verdict == :silent
    end

    test "gap_outage_days: a gap of 6 is retained, a gap of 7 is dropped" do
      retained = decide(idle(gapped(5, [0, 6, 0])))
      assert retained.verdict == :quiet
      assert retained.evidence.envelope_days == 10

      dropped = decide(idle(gapped(5, [0, 7, 0])))
      assert dropped.verdict == :silent
      assert dropped.evidence.envelope_days == 2
    end

    test "stall_min_candidates: 2 versus 3 at a twenty percent share" do
      assert_verdict(
        decide(healthy(unconfirmed: 2, judged: 10)),
        :quiet,
        :too_few_unconfirmed_to_judge
      )

      assert_verdict(
        decide(healthy(unconfirmed: 3, judged: 15)),
        :stalled,
        :unconfirmed_share_high
      )
    end

    test "stall_min_percent: 9 of 100 versus 10 of 100" do
      assert decide(healthy(unconfirmed: 9, judged: 100)).verdict == :confirmed_flowing

      assert_verdict(
        decide(healthy(unconfirmed: 10, judged: 100)),
        :stalled,
        :unconfirmed_share_high
      )
    end

    test "stall_min_recent_dispatches: 2 versus 3" do
      two = decide(healthy(dispatched_short: 2, dispatched_long: 2, confirmed_recent: false))
      assert_verdict(two, :quiet, :no_recent_confirmation)

      three = decide(healthy(dispatched_short: 3, dispatched_long: 3, confirmed_recent: false))
      assert_verdict(three, :stalled, :confirmations_stopped)
    end
  end

  # ------------------------------------------------------------------
  # Test 9: every default has a sensitivity case
  # ------------------------------------------------------------------

  describe "threshold sensitivity" do
    defp sensitivity_table do
      %{
        min_dispatches:
          {healthy(days: days_at([8, 4, 0], 3)), :insufficient_data, 9, :confirmed_flowing},
        min_active_days:
          {healthy(days: days_at([10, 0])), :insufficient_data, 2, :confirmed_flowing},
        min_history_days:
          {healthy(days: days_at([6, 3, 0])), :insufficient_data, 6, :confirmed_flowing},
        gap_outage_days: {idle(gapped(5, [0, 6, 0])), :quiet, 6, :silent},
        envelope_floor_days: {idle(daily(2)), :quiet, 1, :silent},
        envelope_multiplier: {idle(gapped(5, [0, 3, 0])), :quiet, 1, :silent},
        envelope_cap_days: {idle(gapped(11, [0, 6, 0])), :silent, 12, :quiet},
        stall_min_candidates: {healthy(unconfirmed: 2, judged: 10), :quiet, 2, :stalled},
        stall_min_percent: {healthy(unconfirmed: 9, judged: 100), :confirmed_flowing, 9, :stalled},
        stall_min_recent_dispatches:
          {healthy(dispatched_short: 2, dispatched_long: 2, confirmed_recent: false), :quiet, 2,
           :stalled}
      }
    end

    test "each decide-level default flips a verdict when it moves" do
      for {key, {inputs, default_verdict, mutated_value, mutated_verdict}} <- sensitivity_table() do
        assert decide(inputs).verdict == default_verdict,
               "#{key}: default verdict changed"

        assert default_verdict != mutated_verdict

        assert decide(inputs, %{key => mutated_value}).verdict == mutated_verdict,
               "#{key}: moving the threshold did not change the verdict"
      end
    end

    test "the table plus the read-level list covers every default" do
      assert Enum.sort(Map.keys(sensitivity_table()) ++ @read_level_keys) ==
               Enum.sort(Map.keys(Verdict.defaults()))
    end
  end

  # ------------------------------------------------------------------
  # Test 10: closed set
  # ------------------------------------------------------------------

  describe "closed set grid" do
    test "the public set is exactly seven distinct atoms in the documented order" do
      assert DeliveryAbsence.verdicts() == [
               :confirmed_flowing,
               :quiet,
               :stalled,
               :silent,
               :unconfirmable,
               :insufficient_data,
               :unavailable
             ]

      assert length(Enum.uniq(DeliveryAbsence.verdicts())) == 7
      assert Verdict.positive() == [:confirmed_flowing]
    end

    # Each shape carries expectations written by construction: floor outcome,
    # whether the open run is longer than the tenant's own envelope, whether
    # there were dispatches inside the 30-day proof horizon.
    defp shapes do
      weekday = fn z -> weekdays(Date.add(@today, -(z + 1))) end

      fixed = [
        {:empty, [], false, false, false},
        {:five_days_only, days_at(4..0//-1, 1000), false, false, true},
        {:two_active_days, days_at([10, 0], 20), false, false, true},
        {:weekend_3, weekday.(3), true, false, true},
        {:weekend_5, weekday.(5), true, true, true},
        {:six_day_gap_z10, gapped(10, [0, 6, 0]), true, false, true},
        {:six_day_gap_z11, gapped(11, [0, 6, 0]), true, true, true},
        {:nine_day_gap_z4, gapped(4, [0, 0, 2, 0, 0, 9, 0, 2]), true, false, true},
        {:nine_day_gap_z5, gapped(5, [0, 0, 2, 0, 0, 9, 0, 2]), true, true, true},
        {:sparse_open_run, days_at([12, 10, 8, 6]), true, true, true}
      ]

      daily_shapes =
        for k <- 0..13 do
          {{:daily, k}, daily(k), true, k > 2, true}
        end

      for {label, days, floor_ok, silent, in_horizon} <- fixed ++ daily_shapes do
        %{label: label, days: days, floor_ok: floor_ok, silent: silent, in_horizon: in_horizon}
      end
    end

    # Independent oracle: ordered rows 2 to 6 of the truth table, then the one
    # positive row. Row 1 (unavailable) belongs to the guard.
    defp stall?(c) do
      c.horizon and
        ((c.unconfirmed >= 3 and c.judged > 0 and c.unconfirmed * 10 >= c.judged) or
           (c.long >= 3 and not c.recent))
    end

    defp positive_evidence?(c) do
      c.short >= 1 and c.horizon and c.recent and
        (c.judged == 0 or c.unconfirmed * 10 < c.judged)
    end

    defp earlier_rows do
      [
        {&(not &1.shape.floor_ok), :insufficient_data},
        {& &1.shape.silent, :silent},
        {&(&1.shape.in_horizon and not &1.horizon), :unconfirmable},
        {&stall?/1, :stalled},
        {&(not positive_evidence?(&1)), :quiet}
      ]
    end

    defp oracle(ctx) do
      Enum.find_value(earlier_rows(), :confirmed_flowing, fn {pred, verdict} ->
        if pred.(ctx), do: verdict
      end)
    end

    test "every combination is in the closed set, reason-consistent and oracle-correct" do
      combos =
        for shape <- shapes(),
            horizon <- [true, false],
            recent <- [true, false],
            short <- [0, 1, 5],
            long <- [0, 2, 3, 50],
            {unconfirmed, judged} <- [{0, 0}, {2, 5}, {3, 100}, {9, 100}, {10, 100}, {50, 100}] do
          ctx = %{
            shape: shape,
            horizon: horizon,
            recent: recent,
            short: short,
            long: long,
            unconfirmed: unconfirmed,
            judged: judged
          }

          inputs = %{
            as_of: @as_of,
            days: shape.days,
            dispatched_short: short,
            dispatched_long: long,
            confirmed_horizon: horizon,
            confirmed_recent: recent,
            unconfirmed: unconfirmed,
            judged: judged
          }

          {ctx, decide(inputs)}
        end

      assert length(combos) > 2_000

      for {ctx, result} <- combos do
        label = inspect({ctx.shape.label, Map.delete(ctx, :shape)})

        assert result.verdict in DeliveryAbsence.verdicts(), label
        assert is_atom(result.verdict), label
        assert result.reason in Verdict.reasons()[result.verdict], label
        assert result.verdict == oracle(ctx), label

        if result.verdict == :confirmed_flowing do
          rows_two_to_six = Enum.map(earlier_rows(), fn {pred, _} -> pred.(ctx) end)
          refute Enum.any?(rows_two_to_six), label
          assert positive_evidence?(ctx), label
        end
      end

      produced = combos |> Enum.map(fn {_, result} -> result.verdict end) |> MapSet.new()
      assert produced == MapSet.new(DeliveryAbsence.verdicts() -- [:unavailable])
    end
  end
end
