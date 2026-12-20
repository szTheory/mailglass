defmodule Mailglass.Operator.DeliveryAbsence do
  @moduledoc """
  Tenant-scoped, read-only report of deliveries that were handed to a provider
  but never confirmed, and deliveries stuck in `:queued`.

  Two findings are reported separately and never summed:

    * `dispatched_unconfirmed` - rows dispatched at least `unconfirmed_after_hours`
      ago (default 24) with no delivered timestamp, not terminal and no
      negative or engagement event. The lookback is at most 168 hours; older
      rows are out of the finding by contract.
    * `stuck_queued` - `:queued` rows inserted more than 15 minutes ago. Its own
      lookback is at most 720 hours; older rows are out of the finding by
      contract.

  `read_tenant/1` returns a plain map of counts, timestamps and delivery ids. It
  carries no verdict and no recipient, subject or metadata. `verdict/2` carries
  the verdict.

  ## Verdicts

  `verdict/2` returns one verdict per tenant from a closed set, with a closed
  reason for each:

  | Verdict | Reasons |
  |---|---|
  | `:confirmed_flowing` | `:confirmations_current` |
  | `:quiet` | `:no_recent_dispatch`, `:no_recent_confirmation`, `:too_few_unconfirmed_to_judge` |
  | `:stalled` | `:unconfirmed_share_high`, `:confirmations_stopped` |
  | `:silent` | `:zero_days_exceed_envelope` |
  | `:unconfirmable` | `:no_delivered_in_horizon` |
  | `:insufficient_data` | `:below_dispatch_floor`, `:below_active_days_floor`, `:history_too_short` |
  | `:unavailable` | `:read_failed` |

  Only `:confirmed_flowing` is positive. `:quiet` and every other verdict are
  non-positive and must never be rendered as healthy.

  Read functions raise on database errors and timeouts; they are never turned
  into an empty result. `verdict/2` is the single place that turns a read
  failure into `:unavailable`. Thresholds are function options of `verdict/2`,
  not application config.

  ## Exit codes

  `exit_code/1` is the one mapping from a verdict to a process exit code. The
  Mix task and the alerting guide read it; nothing else defines a second table.

  | Verdict | Exit code |
  |---|---|
  | `:confirmed_flowing` | 0 |
  | `:quiet` | 0 |
  | `:stalled` | 1 |
  | `:silent` | 1 |
  | `:unconfirmable` | 2 |
  | `:insufficient_data` | 2 |
  | `:unavailable` | 2 |

  ## Telemetry

  `verdict/2` called with `telemetry: true` emits one
  `[:mailglass, :delivery, :absence, :stop]` event per call and nothing
  otherwise. Measurements are `duration`, `dispatched_unconfirmed_count`,
  `stuck_queued_count`, `oldest_unconfirmed_age_seconds` and `zero_days_now`;
  metadata is `tenant_id`, `verdict` and `reason`. It carries no recipient,
  subject or header.
  """

  import Ecto.Query

  alias Mailglass.Clock
  alias Mailglass.Operator.DeliveryAbsence.Verdict
  alias Mailglass.Outbound.Delivery
  alias Mailglass.Repo
  alias Mailglass.Tenancy

  @default_lookback_hours 168
  @max_lookback_hours 168
  @default_queued_lookback_hours 720
  @max_queued_lookback_hours 720
  @default_unconfirmed_after_hours 24
  @default_queued_after_minutes 15
  @default_sample_limit 20
  @max_sample_limit 100
  @query_timeout_ms 5_000
  @default_confirmation_hours 720
  @max_confirmation_hours 720
  @baseline_days 60
  @default_short_hours 24
  @default_long_hours 72
  @excluded_last_event_types [
    :bounced,
    :rejected,
    :complained,
    :unsubscribed,
    :failed,
    :opened,
    :clicked
  ]

  @type filters :: map() | keyword()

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

  @spec read_tenant(filters()) :: map()
  def read_tenant(filters) do
    window = window_context(filters)

    %{
      tenant_id: window.tenant_id,
      as_of: window.as_of,
      window: %{
        lookback_hours: window.lookback_hours,
        unconfirmed_after_hours: window.unconfirmed_after_hours,
        queued_lookback_hours: window.queued_lookback_hours
      },
      dispatched_unconfirmed: read_dispatched_unconfirmed(window),
      stuck_queued: read_stuck_queued(window)
    }
  end

  @doc """
  Returns one verdict for the tenant from the closed set in `verdicts/0`.

  The result is `%{verdict, reason, evidence, as_of, window}`; evidence holds
  counts, dates and booleans only. Only `:confirmed_flowing` is positive. A
  failed read yields `:unavailable`. A blank or missing `tenant_id` raises
  `ArgumentError`.

  Every threshold option must be a positive integer; an unknown key or a
  threshold that is not a positive integer raises `ArgumentError`. The
  `:telemetry` option is a boolean, not a threshold, and any value other than
  `true` or `false` raises `ArgumentError`. `proof_horizon_hours` is
  capped at 720, `stall_lookback_hours` at 168, and `stall_recent_hours` at
  `proof_horizon_hours`; `window` reports the capped values used.

  With a past `:as_of`, the confirmation probe and the dispatch baseline are
  bounded at `:as_of`, but the unconfirmed and judged counts read each
  delivery's current status, not its status at `:as_of`.

  With `telemetry: true` the call emits the `[:mailglass, :delivery, :absence, :stop]`
  event once, after the verdict is decided. It defaults to `false`, adds one
  bounded read, and a failed telemetry read is itself an `:unavailable`
  verdict. On an `:unavailable` verdict the event carries counts of 0 and nil
  ages; branch on the verdict, never on the counts.
  """
  @doc since: "2.9.0"
  @spec verdict(filters(), keyword()) :: result()
  def verdict(filters, opts \\ []), do: Verdict.run(filters, opts)

  @doc """
  Maps a verdict to a process exit code.

    * `0` - `:confirmed_flowing` or `:quiet`
    * `1` - `:stalled` or `:silent`
    * `2` - the verdict cannot tell: `:unconfirmable`, `:insufficient_data` or
      `:unavailable`

  `:unavailable` is 2 and never 0. An atom that is not a verdict is also 2, so
  an unknown future verdict never reads as success. This is the single mapping
  the Mix task and the documentation use.
  """
  @doc since: "2.9.0"
  @spec exit_code(atom()) :: exit_code()
  def exit_code(verdict), do: Verdict.exit_code(verdict)

  @doc false
  @spec exit_codes() :: exit_codes_table()
  def exit_codes, do: Verdict.exit_codes()

  @doc """
  The closed list of verdicts `verdict/2` can return.
  """
  @doc since: "2.9.0"
  @spec verdicts() :: verdict_list()
  def verdicts, do: Verdict.verdicts()

  @doc false
  @spec verdict_reasons() :: reasons_table()
  def verdict_reasons, do: Verdict.reasons()

  @doc false
  @spec verdict_defaults() :: defaults_table()
  def verdict_defaults, do: Verdict.defaults()

  @doc false
  @spec observation_context(filters()) :: %{tenant_id: String.t(), as_of: DateTime.t()}
  def observation_context(filters) do
    normalized = normalize_filters(filters)
    %{tenant_id: fetch_tenant_id!(normalized), as_of: as_of_from(normalized)}
  end

  @doc false
  @spec confirmation_observed?(filters(), term()) :: boolean()
  def confirmation_observed?(filters, within_hours) do
    filters
    |> window_context()
    |> confirmation_query(within_hours)
    |> Repo.one(timeout: @query_timeout_ms) ==
      true
  end

  @doc false
  @spec read_dispatch_baseline(filters()) :: %{
          days: [{Date.t(), non_neg_integer()}],
          window_start: Date.t(),
          today: Date.t()
        }
  def read_dispatch_baseline(filters) do
    window = window_context(filters)
    today = DateTime.to_date(window.as_of)

    %{
      days: window |> baseline_query() |> Repo.all(timeout: @query_timeout_ms),
      window_start: Date.add(today, -(@baseline_days - 1)),
      today: today
    }
  end

  @doc false
  @spec read_recent_dispatches(filters()) :: %{short: non_neg_integer(), long: non_neg_integer()}
  def read_recent_dispatches(filters) do
    filters |> window_context() |> recent_query() |> Repo.one(timeout: @query_timeout_ms)
  end

  @doc false
  @spec read_unconfirmed_count(filters()) :: non_neg_integer()
  def read_unconfirmed_count(filters) do
    filters |> window_context() |> unconfirmed_count_query() |> Repo.one(timeout: @query_timeout_ms)
  end

  @doc false
  @spec read_judged_dispatches(filters()) :: non_neg_integer()
  def read_judged_dispatches(filters) do
    filters |> window_context() |> judged_count_query() |> Repo.one(timeout: @query_timeout_ms)
  end

  @doc false
  @spec explain_verdict_queries(filters()) :: %{atom() => Ecto.Query.t()}
  def explain_verdict_queries(filters) do
    window = window_context(filters)

    %{
      confirmation_probe_horizon: confirmation_query(window, 720),
      confirmation_probe_recent: confirmation_query(window, 72),
      dispatch_baseline: baseline_query(window),
      recent_dispatches: recent_query(window),
      judged_dispatches: judged_count_query(window),
      unconfirmed_count: unconfirmed_count_query(%{window | deferred_after_hours: 72})
    }
  end

  @doc false
  @spec explain_queries(filters()) :: %{atom() => Ecto.Query.t()}
  def explain_queries(filters) do
    window = window_context(filters)

    %{
      dispatched_unconfirmed_count: candidate_aggregate_query(window),
      dispatched_unconfirmed_sample: candidate_sample_query(window),
      stuck_queued_count: stuck_queued_aggregate_query(window),
      stuck_queued_sample: stuck_queued_sample_query(window)
    }
  end

  # The awaiting-report list follows `read_tenant/1` and applies no deferral
  # clause, so it can include recently deferred rows that the verdict excludes
  # from its evidence; it therefore prints no count.
  @doc false
  @spec restrict(Ecto.Queryable.t(), :awaiting_report | :not_handed_off, keyword() | map()) ::
          Ecto.Query.t()
  def restrict(query, :awaiting_report, opts) do
    window = window_context(opts)

    query
    |> apply_dispatched(window)
    |> apply_candidate()
  end

  def restrict(query, :not_handed_off, opts) do
    apply_stuck_queued(query, window_context(opts))
  end

  def restrict(_query, kind, _opts) do
    raise ArgumentError,
          "unknown delivery absence kind #{inspect(kind)}; expected :awaiting_report or :not_handed_off"
  end

  defp read_dispatched_unconfirmed(window) do
    {count, oldest} =
      window |> candidate_aggregate_query() |> Repo.one(timeout: @query_timeout_ms)

    %{
      count: count,
      oldest_dispatched_at: oldest,
      sample_ids: window |> candidate_sample_query() |> Repo.all(timeout: @query_timeout_ms)
    }
  end

  defp read_stuck_queued(window) do
    {count, oldest} =
      window |> stuck_queued_aggregate_query() |> Repo.one(timeout: @query_timeout_ms)

    %{
      count: count,
      oldest_inserted_at: oldest,
      sample_ids: window |> stuck_queued_sample_query() |> Repo.all(timeout: @query_timeout_ms)
    }
  end

  defp candidate_aggregate_query(window) do
    window
    |> candidate_query()
    |> select([d], {count(d.id), min(d.dispatched_at)})
  end

  defp candidate_sample_query(window) do
    window
    |> candidate_query()
    |> order_by([d], asc: d.dispatched_at, asc: d.id)
    |> limit(^window.sample_limit)
    |> select([d], d.id)
  end

  defp stuck_queued_aggregate_query(window) do
    window
    |> stuck_queued_query()
    |> select([d], {count(d.id), min(d.inserted_at)})
  end

  defp stuck_queued_sample_query(window) do
    window
    |> stuck_queued_query()
    |> order_by([d], asc: d.inserted_at, asc: d.id)
    |> limit(^window.sample_limit)
    |> select([d], d.id)
  end

  defp unconfirmed_count_query(window) do
    window |> candidate_query() |> select([d], count(d.id))
  end

  defp judged_count_query(window) do
    window |> dispatched_query() |> select([d], count(d.id))
  end

  defp confirmation_query(window, within_hours) do
    hours =
      case within_hours do
        value when is_integer(value) and value > 0 -> min(value, @max_confirmation_hours)
        _ -> @default_confirmation_hours
      end

    since = DateTime.add(window.as_of, -hours * 3600, :second)
    tenant_id = window.tenant_id

    from(d in Delivery,
      where: d.tenant_id == ^tenant_id,
      where: d.last_event_at >= ^since,
      where: d.delivered_at >= ^since and d.delivered_at <= ^window.as_of,
      select: true,
      limit: 1
    )
    |> Tenancy.scope(tenant_id)
  end

  defp baseline_query(window) do
    window_start =
      window.as_of
      |> DateTime.to_date()
      |> Date.add(-(@baseline_days - 1))
      |> DateTime.new!(~T[00:00:00.000000], "Etc/UTC")

    tenant_id = window.tenant_id

    from(d in Delivery,
      where: d.tenant_id == ^tenant_id,
      where: not is_nil(d.dispatched_at),
      where: d.dispatched_at >= ^window_start and d.dispatched_at <= ^window.as_of,
      where: d.last_event_at >= ^window_start,
      group_by: fragment("?::date", d.dispatched_at),
      order_by: fragment("?::date", d.dispatched_at),
      select: {fragment("?::date", d.dispatched_at), count(d.id)}
    )
    |> Tenancy.scope(tenant_id)
  end

  defp recent_query(window) do
    long_start = DateTime.add(window.as_of, -window.long_hours * 3600, :second)
    short_start = DateTime.add(window.as_of, -window.short_hours * 3600, :second)
    tenant_id = window.tenant_id

    from(d in Delivery,
      where: d.tenant_id == ^tenant_id,
      where: not is_nil(d.dispatched_at),
      where: d.dispatched_at >= ^long_start and d.dispatched_at <= ^window.as_of,
      where: d.last_event_at >= ^long_start,
      select: %{
        short: filter(count(d.id), d.dispatched_at >= ^short_start),
        long: count(d.id)
      }
    )
    |> Tenancy.scope(tenant_id)
  end

  # Every dispatched row old enough to judge, whatever its confirmation state.
  # The last_event_at bound lets the planner use the tenant/last_event_at
  # index; it holds because last_event_at never precedes dispatched_at.
  defp dispatched_query(window) do
    tenant_id = window.tenant_id

    from(d in Delivery, where: d.tenant_id == ^tenant_id)
    |> apply_dispatched(window)
    |> Tenancy.scope(tenant_id)
  end

  defp apply_dispatched(query, window) do
    lookback_start = DateTime.add(window.as_of, -window.lookback_hours * 3600, :second)
    cutoff = DateTime.add(window.as_of, -window.unconfirmed_after_hours * 3600, :second)

    query
    |> where([d], not is_nil(d.dispatched_at))
    |> where([d], d.dispatched_at >= ^lookback_start and d.dispatched_at <= ^cutoff)
    |> where([d], d.last_event_at >= ^lookback_start)
    |> deferral_clause(window)
  end

  defp deferral_clause(query, %{deferred_after_hours: nil}), do: query

  defp deferral_clause(query, window) do
    hours = max(window.deferred_after_hours, window.unconfirmed_after_hours)
    deferred_cutoff = DateTime.add(window.as_of, -hours * 3600, :second)

    where(
      query,
      [d],
      d.last_event_type != :deferred or d.dispatched_at <= ^deferred_cutoff
    )
  end

  defp candidate_query(window) do
    window
    |> dispatched_query()
    |> apply_candidate()
  end

  # The single definition of a dispatched-unconfirmed delivery.
  defp apply_candidate(query) do
    query
    |> where([d], d.status in [:sent, :dispatched])
    |> where([d], is_nil(d.delivered_at))
    |> where([d], d.terminal == false)
    |> where([d], d.last_event_type not in ^@excluded_last_event_types)
  end

  defp stuck_queued_query(window) do
    tenant_id = window.tenant_id

    from(d in Delivery, where: d.tenant_id == ^tenant_id)
    |> apply_stuck_queued(window)
    |> Tenancy.scope(tenant_id)
  end

  # The single definition of a stuck queued delivery, on its own lookback.
  defp apply_stuck_queued(query, window) do
    lookback_start = DateTime.add(window.as_of, -window.queued_lookback_hours * 3600, :second)
    cutoff = DateTime.add(window.as_of, -window.queued_after_minutes * 60, :second)

    query
    |> where([d], d.status == :queued)
    |> where([d], d.inserted_at <= ^cutoff)
    |> where([d], d.last_event_at >= ^lookback_start)
  end

  defp window_context(filters) do
    normalized = normalize_filters(filters)

    %{
      tenant_id: fetch_tenant_id!(normalized),
      as_of: as_of_from(normalized),
      deferred_after_hours: positive(normalized, :deferred_after_hours, nil),
      short_hours: positive(normalized, :short_hours, @default_short_hours),
      long_hours: positive(normalized, :long_hours, @default_long_hours),
      lookback_hours:
        clamped(normalized, :lookback_hours, @default_lookback_hours, @max_lookback_hours),
      queued_lookback_hours:
        clamped(
          normalized,
          :queued_lookback_hours,
          @default_queued_lookback_hours,
          @max_queued_lookback_hours
        ),
      unconfirmed_after_hours:
        positive(normalized, :unconfirmed_after_hours, @default_unconfirmed_after_hours),
      queued_after_minutes:
        positive(normalized, :queued_after_minutes, @default_queued_after_minutes),
      sample_limit: clamped(normalized, :sample_limit, @default_sample_limit, @max_sample_limit)
    }
  end

  defp as_of_from(normalized) do
    case Map.get(normalized, :as_of) do
      %DateTime{} = as_of -> as_of
      _ -> Clock.utc_now()
    end
  end

  defp normalize_filters(filters) when is_list(filters), do: Map.new(filters)
  defp normalize_filters(filters) when is_map(filters), do: Map.new(filters)

  defp fetch_tenant_id!(%{tenant_id: tenant_id}) when is_binary(tenant_id) and tenant_id != "",
    do: tenant_id

  defp fetch_tenant_id!(_filters), do: raise(ArgumentError, "tenant_id is required")

  defp positive(filters, key, default) do
    case Map.get(filters, key, default) do
      value when is_integer(value) and value > 0 -> value
      _ -> default
    end
  end

  defp clamped(filters, key, default, max), do: filters |> positive(key, default) |> min(max)
end
