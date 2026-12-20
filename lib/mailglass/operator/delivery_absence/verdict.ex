defmodule Mailglass.Operator.DeliveryAbsence.Verdict do
  @moduledoc false
  # One verdict per tenant. `run/2` gathers six bounded reads (a seventh when
  # telemetry is on) through
  # `Mailglass.Operator.DeliveryAbsence` (or the module given as `:reader`, a
  # test-only seam, not part of the public contract), then hands plain values to the pure `decide/2`.
  #
  # The guard in `guarded/3` is the only place in the read path that rescues.
  # `decide/2` runs outside it so a defect in the table raises instead of being
  # reported as an outage.

  alias Mailglass.Operator.DeliveryAbsence

  @type verdict ::
          :confirmed_flowing
          | :quiet
          | :stalled
          | :silent
          | :unconfirmable
          | :insufficient_data
          | :unavailable

  @type reason ::
          :confirmations_current
          | :no_recent_dispatch
          | :no_recent_confirmation
          | :too_few_unconfirmed_to_judge
          | :unconfirmed_share_high
          | :confirmations_stopped
          | :zero_days_exceed_envelope
          | :no_delivered_in_horizon
          | :below_dispatch_floor
          | :below_active_days_floor
          | :history_too_short
          | :read_failed

  @type exit_code :: 0 | 1 | 2

  # A leg names the read that failed; `:unavailable` evidence carries only it.
  @type leg ::
          :snapshot
          | :baseline
          | :confirmed_horizon
          | :confirmed_recent
          | :judged
          | :recent
          | :unconfirmed

  @type evidence :: %{
          baseline_dispatches: number(),
          active_days: non_neg_integer(),
          history_days: integer(),
          last_dispatch_day: Date.t() | nil,
          zero_days_now: non_neg_integer() | nil,
          envelope_days: integer(),
          dispatched_short: integer(),
          dispatched_long: integer(),
          unconfirmed: integer(),
          judged: integer(),
          confirmed_horizon: boolean(),
          confirmed_recent: boolean()
        }

  # `baseline_days` is the fixed 60-day baseline, not a caller option.
  @type window :: %{
          baseline_days: 60,
          proof_horizon_hours: integer(),
          stall_lookback_hours: integer(),
          stall_recent_hours: integer(),
          unconfirmed_after_hours: integer(),
          deferred_after_hours: integer()
        }

  @type result :: %{
          verdict: verdict(),
          reason: reason(),
          evidence: evidence() | %{failed_read: leg()},
          as_of: DateTime.t(),
          window: window()
        }

  @type verdict_list :: nonempty_list(verdict())

  @type reasons_table :: %{
          confirmed_flowing: nonempty_list(:confirmations_current),
          quiet:
            nonempty_list(
              :no_recent_dispatch
              | :no_recent_confirmation
              | :too_few_unconfirmed_to_judge
            ),
          stalled: nonempty_list(:unconfirmed_share_high | :confirmations_stopped),
          silent: nonempty_list(:zero_days_exceed_envelope),
          unconfirmable: nonempty_list(:no_delivered_in_horizon),
          insufficient_data:
            nonempty_list(:below_dispatch_floor | :below_active_days_floor | :history_too_short),
          unavailable: nonempty_list(:read_failed)
        }

  @type defaults_table :: %{
          unconfirmed_after_hours: 24,
          deferred_after_hours: 72,
          stall_lookback_hours: 168,
          stall_recent_hours: 72,
          proof_horizon_hours: 720,
          min_dispatches: 10,
          min_active_days: 3,
          min_history_days: 7,
          gap_outage_days: 7,
          envelope_floor_days: 2,
          envelope_multiplier: 2,
          envelope_cap_days: 10,
          stall_min_candidates: 3,
          stall_min_percent: 10,
          stall_min_recent_dispatches: 3
        }

  @type exit_codes_table :: %{
          confirmed_flowing: 0,
          quiet: 0,
          stalled: 1,
          silent: 1,
          unconfirmable: 2,
          insufficient_data: 2,
          unavailable: 2
        }

  @verdicts [
    :confirmed_flowing,
    :quiet,
    :stalled,
    :silent,
    :unconfirmable,
    :insufficient_data,
    :unavailable
  ]

  @reasons %{
    confirmed_flowing: [:confirmations_current],
    quiet: [:no_recent_dispatch, :no_recent_confirmation, :too_few_unconfirmed_to_judge],
    stalled: [:unconfirmed_share_high, :confirmations_stopped],
    silent: [:zero_days_exceed_envelope],
    unconfirmable: [:no_delivered_in_horizon],
    insufficient_data: [:below_dispatch_floor, :below_active_days_floor, :history_too_short],
    unavailable: [:read_failed]
  }

  @positive [:confirmed_flowing]

  # One code per verdict: 0 healthy or quiet, 1 act, 2 cannot tell. Anything
  # not listed is 2, so an unknown verdict never reads as success.
  @exit_codes %{
    confirmed_flowing: 0,
    quiet: 0,
    stalled: 1,
    silent: 1,
    unconfirmable: 2,
    insufficient_data: 2,
    unavailable: 2
  }

  @baseline_days 60

  # Ceilings the reads enforce on their own. Clamping here once means `window`
  # reports the values the verdict was actually judged with.
  @max_proof_horizon_hours 720
  @max_stall_lookback_hours 168

  @defaults %{
    unconfirmed_after_hours: 24,
    deferred_after_hours: 72,
    stall_lookback_hours: 168,
    stall_recent_hours: 72,
    proof_horizon_hours: 720,
    min_dispatches: 10,
    min_active_days: 3,
    min_history_days: 7,
    gap_outage_days: 7,
    envelope_floor_days: 2,
    envelope_multiplier: 2,
    envelope_cap_days: 10,
    stall_min_candidates: 3,
    stall_min_percent: 10,
    stall_min_recent_dispatches: 3
  }

  @spec verdicts() :: verdict_list()
  def verdicts, do: @verdicts

  @spec reasons() :: reasons_table()
  def reasons, do: @reasons

  @spec positive() :: nonempty_list(:confirmed_flowing)
  def positive, do: @positive

  @spec defaults() :: defaults_table()
  def defaults, do: @defaults

  @spec exit_codes() :: exit_codes_table()
  def exit_codes, do: @exit_codes

  @spec exit_code(atom()) :: exit_code()
  def exit_code(verdict) when is_atom(verdict), do: Map.get(@exit_codes, verdict, 2)

  @spec run(map() | keyword(), keyword()) :: result()
  def run(filters, opts \\ []) do
    started = System.monotonic_time()
    {reader, telemetry?, thresholds} = parse_opts!(opts)
    %{tenant_id: tenant_id, as_of: as_of} = reader.observation_context(filters)

    {result, snapshot} =
      case gather(reader, tenant_id, as_of, thresholds, telemetry?) do
        {:ok, inputs} -> {decide(inputs, thresholds), Map.get(inputs, :snapshot)}
        {:error, leg} -> {unavailable(leg, as_of, thresholds), nil}
      end

    if telemetry?, do: emit(result, tenant_id, snapshot, started)
    result
  end

  # One-shot event, not a span. `:telemetry.execute/3` isolates raising
  # handlers. Metadata is a literal map of identifiers and closed atoms only.
  defp emit(result, tenant_id, snapshot, started) do
    measurements = %{
      duration: System.monotonic_time() - started,
      dispatched_unconfirmed_count: if(snapshot, do: snapshot.unconfirmed_count, else: 0),
      stuck_queued_count: if(snapshot, do: snapshot.stuck_queued_count, else: 0),
      oldest_unconfirmed_age_seconds: oldest_age(snapshot, result.as_of),
      zero_days_now: Map.get(result.evidence, :zero_days_now)
    }

    :telemetry.execute([:mailglass, :delivery, :absence, :stop], measurements, %{
      tenant_id: tenant_id,
      verdict: result.verdict,
      reason: result.reason
    })
  end

  defp oldest_age(%{oldest_unconfirmed_at: %DateTime{} = oldest}, as_of),
    do: DateTime.diff(as_of, oldest)

  defp oldest_age(_snapshot, _as_of), do: nil

  @doc """
  Pure decision table. First match wins; the final clause raises.
  """
  @spec decide(map(), map()) :: result()
  def decide(inputs, thresholds) do
    facts = facts(inputs, thresholds)
    {verdict, reason} = rule(inputs, facts, thresholds)

    %{
      verdict: verdict,
      reason: reason,
      evidence: evidence(inputs, facts),
      as_of: inputs.as_of,
      window: window(thresholds)
    }
  end

  # ------------------------------------------------------------------
  # Decision table
  # ------------------------------------------------------------------

  defp rule(inputs, facts, t) do
    insufficient(facts, t) || silent(facts) || unconfirmable(inputs, facts) ||
      stalled(inputs, t) || quiet(inputs, t) || flowing(inputs, t) ||
      raise "verdict decision table has a hole: no rule matched"
  end

  defp insufficient(facts, t) do
    cond do
      facts.baseline_dispatches < t.min_dispatches -> {:insufficient_data, :below_dispatch_floor}
      facts.active_days < t.min_active_days -> {:insufficient_data, :below_active_days_floor}
      facts.history_days < t.min_history_days -> {:insufficient_data, :history_too_short}
      true -> nil
    end
  end

  defp silent(facts) do
    if facts.zero_days_now > facts.envelope_days, do: {:silent, :zero_days_exceed_envelope}
  end

  defp unconfirmable(inputs, facts) do
    if facts.dispatches_in_horizon > 0 and inputs.confirmed_horizon == false,
      do: {:unconfirmable, :no_delivered_in_horizon}
  end

  defp stalled(%{confirmed_horizon: true} = inputs, t) do
    cond do
      inputs.unconfirmed >= t.stall_min_candidates and share_high?(inputs, t) ->
        {:stalled, :unconfirmed_share_high}

      inputs.dispatched_long >= t.stall_min_recent_dispatches and
          inputs.confirmed_recent == false ->
        {:stalled, :confirmations_stopped}

      true ->
        nil
    end
  end

  defp stalled(_inputs, _t), do: nil

  # Three explicit positive clauses; deliberately not the negation of `flowing/2`.
  defp quiet(inputs, t) do
    cond do
      inputs.dispatched_short == 0 ->
        {:quiet, :no_recent_dispatch}

      inputs.confirmed_horizon == false or inputs.confirmed_recent == false ->
        {:quiet, :no_recent_confirmation}

      share_high?(inputs, t) ->
        {:quiet, :too_few_unconfirmed_to_judge}

      true ->
        nil
    end
  end

  defp flowing(inputs, t) do
    if inputs.dispatched_short >= 1 and inputs.confirmed_horizon == true and
         inputs.confirmed_recent == true and share_low?(inputs, t),
       do: {:confirmed_flowing, :confirmations_current}
  end

  defp share_high?(%{judged: judged, unconfirmed: unconfirmed}, t),
    do: judged > 0 and unconfirmed * 100 >= judged * t.stall_min_percent

  defp share_low?(%{judged: judged, unconfirmed: unconfirmed}, t),
    do: judged == 0 or unconfirmed * 100 < judged * t.stall_min_percent

  defp facts(inputs, t) do
    today = DateTime.to_date(inputs.as_of)
    days = inputs.days

    {first_day, last_day} =
      case days do
        [] -> {nil, nil}
        [{first, _} | _] -> {first, days |> List.last() |> elem(0)}
      end

    gaps = closed_gaps(days, t.gap_outage_days)

    envelope =
      (t.envelope_multiplier * p90(gaps))
      |> max(t.envelope_floor_days)
      |> min(t.envelope_cap_days)

    horizon_days = div(t.proof_horizon_hours, 24)

    %{
      baseline_dispatches: days |> Enum.map(&elem(&1, 1)) |> Enum.sum(),
      active_days: length(days),
      history_days: if(first_day, do: Date.diff(today, first_day), else: 0),
      last_dispatch_day: last_day,
      zero_days_now: if(last_day, do: max(Date.diff(today, last_day) - 1, 0), else: nil),
      envelope_days: envelope,
      dispatches_in_horizon:
        for({day, count} <- days, Date.diff(today, day) <= horizon_days, reduce: 0) do
          acc -> acc + count
        end
    }
  end

  # Closed gaps only: the open run ending now is never a gap.
  defp closed_gaps(days, outage_days) do
    days
    |> Enum.map(&elem(&1, 0))
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] -> Date.diff(b, a) - 1 end)
    |> Enum.reject(&(&1 >= outage_days))
  end

  defp p90([]), do: 0

  defp p90(gaps) do
    sorted = Enum.sort(gaps)
    rank = div(9 * length(sorted) + 9, 10)
    Enum.at(sorted, rank - 1)
  end

  defp evidence(inputs, facts) do
    %{
      baseline_dispatches: facts.baseline_dispatches,
      active_days: facts.active_days,
      history_days: facts.history_days,
      last_dispatch_day: facts.last_dispatch_day,
      zero_days_now: facts.zero_days_now,
      envelope_days: facts.envelope_days,
      dispatched_short: inputs.dispatched_short,
      dispatched_long: inputs.dispatched_long,
      unconfirmed: inputs.unconfirmed,
      judged: inputs.judged,
      confirmed_horizon: inputs.confirmed_horizon,
      confirmed_recent: inputs.confirmed_recent
    }
  end

  defp window(t) do
    %{
      baseline_days: @baseline_days,
      proof_horizon_hours: t.proof_horizon_hours,
      stall_lookback_hours: t.stall_lookback_hours,
      stall_recent_hours: t.stall_recent_hours,
      unconfirmed_after_hours: t.unconfirmed_after_hours,
      deferred_after_hours: t.deferred_after_hours
    }
  end

  # ------------------------------------------------------------------
  # Guarded reads
  # ------------------------------------------------------------------

  defp unavailable(leg, as_of, thresholds) do
    %{
      verdict: :unavailable,
      reason: :read_failed,
      evidence: %{failed_read: leg},
      as_of: as_of,
      window: window(thresholds)
    }
  end

  defp gather(reader, tenant_id, as_of, t, telemetry?) do
    base = %{tenant_id: tenant_id, as_of: as_of}

    count_filters =
      Map.merge(base, %{
        lookback_hours: t.stall_lookback_hours,
        unconfirmed_after_hours: t.unconfirmed_after_hours,
        deferred_after_hours: t.deferred_after_hours
      })

    recent_filters =
      Map.merge(base, %{short_hours: t.unconfirmed_after_hours, long_hours: t.stall_recent_hours})

    with {:ok, unconfirmed} <-
           guarded(:unconfirmed, fn -> reader.read_unconfirmed_count(count_filters) end, &count?/1),
         {:ok, judged} <-
           guarded(:judged, fn -> reader.read_judged_dispatches(count_filters) end, &count?/1),
         {:ok, confirmed_horizon} <-
           guarded(
             :confirmed_horizon,
             fn -> reader.confirmation_observed?(base, t.proof_horizon_hours) end,
             &is_boolean/1
           ),
         {:ok, confirmed_recent} <-
           guarded(
             :confirmed_recent,
             fn -> reader.confirmation_observed?(base, t.stall_recent_hours) end,
             &is_boolean/1
           ),
         {:ok, baseline} <-
           guarded(:baseline, fn -> reader.read_dispatch_baseline(base) end, &baseline?/1),
         {:ok, recent} <-
           guarded(:recent, fn -> reader.read_recent_dispatches(recent_filters) end, &recent?/1),
         {:ok, snapshot} <- snapshot_leg(reader, telemetry?, count_filters) do
      inputs = %{
        as_of: as_of,
        days: Enum.sort_by(baseline.days, &elem(&1, 0), Date),
        confirmed_horizon: confirmed_horizon,
        confirmed_recent: confirmed_recent,
        dispatched_short: recent.short,
        dispatched_long: recent.long,
        unconfirmed: unconfirmed,
        judged: judged
      }

      {:ok, if(snapshot, do: Map.put(inputs, :snapshot, snapshot), else: inputs)}
    end
  end

  # Only read when the caller opted into telemetry: stuck-queued count and the
  # oldest unconfirmed dispatch are not part of the verdict's own evidence.
  defp snapshot_leg(_reader, false, _filters), do: {:ok, nil}

  defp snapshot_leg(reader, true, filters) do
    guarded(
      :snapshot,
      fn -> reader.read_tenant(Map.put(filters, :sample_limit, 1)) end,
      &snapshot?/1
    )
    |> case do
      {:ok, read} ->
        {:ok,
         %{
           unconfirmed_count: read.dispatched_unconfirmed.count,
           oldest_unconfirmed_at: read.dispatched_unconfirmed.oldest_dispatched_at,
           stuck_queued_count: read.stuck_queued.count
         }}

      {:error, _} = error ->
        error
    end
  end

  defp snapshot?(%{dispatched_unconfirmed: unconfirmed, stuck_queued: stuck}) do
    is_map(unconfirmed) and is_map(stuck) and count?(Map.get(unconfirmed, :count)) and
      (Map.get(unconfirmed, :oldest_dispatched_at) == nil or
         match?(%DateTime{}, Map.get(unconfirmed, :oldest_dispatched_at))) and
      count?(Map.get(stuck, :count))
  end

  defp snapshot?(_), do: false

  # The single rescue site of the read path. Never logs or returns the
  # exception: only the name of the failed leg leaves this function.
  defp guarded(leg, fun, valid?) do
    try do
      case fun.() do
        {:error, _} ->
          {:error, leg}

        value ->
          if valid?.(value), do: {:ok, value}, else: {:error, leg}
      end
    rescue
      _ -> {:error, leg}
    catch
      _kind, _reason -> {:error, leg}
    end
  end

  defp count?(value), do: is_integer(value) and value >= 0

  defp baseline?(%{days: days}) when is_list(days), do: Enum.all?(days, &day?/1)
  defp baseline?(_), do: false

  defp day?({%Date{}, count}) when is_integer(count) and count > 0, do: true
  defp day?(_), do: false

  defp recent?(%{short: short, long: long}), do: count?(short) and count?(long)
  defp recent?(_), do: false

  # ------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------

  defp parse_opts!(opts) do
    opts = Map.new(opts)
    {reader, opts} = Map.pop(opts, :reader, DeliveryAbsence)
    {telemetry?, opts} = Map.pop(opts, :telemetry, false)

    unless is_boolean(telemetry?) do
      raise ArgumentError,
            "verdict option :telemetry must be true or false, got: #{inspect(telemetry?)}"
    end

    case Map.keys(opts) -- Map.keys(@defaults) do
      [] ->
        :ok

      unknown ->
        raise ArgumentError, "unknown verdict option(s): #{inspect(unknown)}"
    end

    thresholds =
      Map.new(@defaults, fn {key, default} ->
        case Map.get(opts, key, default) do
          value when is_integer(value) and value > 0 ->
            {key, value}

          value ->
            raise ArgumentError,
                  "verdict option #{inspect(key)} must be a positive integer, got: #{inspect(value)}"
        end
      end)

    {reader, telemetry?, clamp(thresholds)}
  end

  defp clamp(t) do
    proof_horizon = min(t.proof_horizon_hours, @max_proof_horizon_hours)

    %{
      t
      | proof_horizon_hours: proof_horizon,
        stall_lookback_hours: min(t.stall_lookback_hours, @max_stall_lookback_hours),
        stall_recent_hours: min(t.stall_recent_hours, proof_horizon)
    }
  end
end
