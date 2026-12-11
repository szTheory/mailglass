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

  The result is a plain map of counts, timestamps and delivery ids. It carries
  no verdict and no recipient, subject or metadata. Database errors and
  timeouts raise; they are never turned into an empty result.
  """

  import Ecto.Query

  alias Mailglass.Clock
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

  # The single definition of a dispatched-unconfirmed delivery. The
  # last_event_at bound lets the planner use the tenant/last_event_at index;
  # it holds because last_event_at never precedes dispatched_at.
  defp candidate_query(window) do
    lookback_start = DateTime.add(window.as_of, -window.lookback_hours * 3600, :second)
    cutoff = DateTime.add(window.as_of, -window.unconfirmed_after_hours * 3600, :second)
    tenant_id = window.tenant_id

    from(d in Delivery,
      where: d.tenant_id == ^tenant_id,
      where: d.status in [:sent, :dispatched],
      where: not is_nil(d.dispatched_at),
      where: d.dispatched_at >= ^lookback_start and d.dispatched_at <= ^cutoff,
      where: d.last_event_at >= ^lookback_start,
      where: is_nil(d.delivered_at),
      where: d.terminal == false,
      where: d.last_event_type not in ^@excluded_last_event_types
    )
    |> Tenancy.scope(tenant_id)
  end

  # The single definition of a stuck queued delivery, on its own lookback.
  defp stuck_queued_query(window) do
    lookback_start = DateTime.add(window.as_of, -window.queued_lookback_hours * 3600, :second)
    cutoff = DateTime.add(window.as_of, -window.queued_after_minutes * 60, :second)
    tenant_id = window.tenant_id

    from(d in Delivery,
      where: d.tenant_id == ^tenant_id,
      where: d.status == :queued,
      where: d.inserted_at <= ^cutoff,
      where: d.last_event_at >= ^lookback_start
    )
    |> Tenancy.scope(tenant_id)
  end

  defp window_context(filters) do
    normalized = normalize_filters(filters)

    as_of =
      case Map.get(normalized, :as_of) do
        %DateTime{} = as_of -> as_of
        _ -> Clock.utc_now()
      end

    %{
      tenant_id: fetch_tenant_id!(normalized),
      as_of: as_of,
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
