defmodule Mailglass.TestSupport.AbsenceFixtures do
  @moduledoc false

  import Ecto.Query

  alias Mailglass.Outbound.Delivery
  alias Mailglass.TestRepo

  @fixed_instant ~U[2026-01-01 00:00:00.000000Z]

  @doc """
  Inserts a delivery row for absence read-model tests and returns it.

  Requires `:tenant_id`. Defaults describe a dispatched, unconfirmed row.
  `:inserted_at` is backdated after insert; `:prefix` routes the insert and the
  backdating update to a schema.
  """
  def insert_delivery!(attrs) when is_map(attrs) or is_list(attrs) do
    attrs = Map.new(attrs)
    tenant_id = Map.fetch!(attrs, :tenant_id)
    {prefix, attrs} = Map.pop(attrs, :prefix)
    {inserted_at, attrs} = Map.pop(attrs, :inserted_at)

    dispatched_at = Map.get(attrs, :dispatched_at)
    last_event_at = Map.get(attrs, :last_event_at) || dispatched_at || inserted_at || @fixed_instant

    if dispatched_at && DateTime.compare(last_event_at, dispatched_at) == :lt do
      raise ArgumentError, "last_event_at must not be earlier than dispatched_at"
    end

    unique = System.unique_integer([:positive])

    params =
      Map.merge(
        %{
          mailable: "Mailglass.AbsenceFixtures.Mailer",
          stream: :transactional,
          recipient: "absence-#{unique}@example.com",
          status: :sent,
          last_event_type: :dispatched,
          terminal: false,
          delivered_at: nil
        },
        attrs
      )
      |> Map.put(:tenant_id, tenant_id)
      |> Map.put(:last_event_at, last_event_at)

    changeset = Delivery.changeset(params)

    row =
      if prefix,
        do: TestRepo.insert!(changeset, prefix: prefix),
        else: TestRepo.insert!(changeset)

    if inserted_at do
      query = from(d in Delivery, where: d.id == ^row.id)

      opts = if prefix, do: [prefix: prefix], else: []
      TestRepo.update_all(query, [set: [inserted_at: inserted_at]], opts)
      %{row | inserted_at: inserted_at}
    else
      row
    end
  end

  @doc """
  Seeds the GetFluent-shaped tenant: three `:sent` rows per day, never
  confirmed, spread from twelve days before `as_of` to one hour before it.
  Returns the inserted rows.
  """
  def getfluent_shape!(tenant_id, %DateTime{} = as_of, opts \\ []) do
    per_day = Keyword.get(opts, :per_day, 3)
    start = DateTime.add(as_of, -12 * 24 * 3600, :second)
    span = DateTime.diff(DateTime.add(as_of, -3600, :second), start, :second)
    total = 12 * per_day

    for i <- 0..(total - 1) do
      dispatched_at = DateTime.add(start, div(span * i, total - 1), :second)

      insert_delivery!(%{
        tenant_id: tenant_id,
        status: :sent,
        last_event_type: :dispatched,
        dispatched_at: dispatched_at,
        last_event_at: dispatched_at,
        inserted_at: dispatched_at
      })
    end
  end

  @doc """
  Bulk-inserts deliveries with one statement per few thousand rows.

  Each spec is a map with a required `:dispatched_at` and optional
  `:confirmed` (default false), `:status` (default `:sent`) and
  `:last_event_type` (default `:dispatched`, or `:delivered` when confirmed).
  A confirmed row is delivered five seconds after dispatch. Returns the
  inserted entries (maps carrying `:id`, `:dispatched_at`, `:delivered_at`).
  """
  def insert_many!(tenant_id, specs) when is_binary(tenant_id) and is_list(specs) do
    entries = Enum.map(specs, &build_entry!(tenant_id, &1))

    entries
    |> Enum.chunk_every(2_000)
    |> Enum.each(fn chunk -> TestRepo.insert_all(Delivery, chunk) end)

    entries
  end

  @doc """
  Builds day-shaped traffic. `plan` is a list of `{days_ago, count, kind}` where
  kind is `:confirmed`, `:unconfirmed` or `:deferred`. Rows land evenly between
  01:00 and 11:00 UTC on the UTC day `days_ago` days before the date of `as_of`.
  Returns the inserted entries.
  """
  def daily_traffic!(tenant_id, %DateTime{} = as_of, plan) when is_list(plan) do
    today = DateTime.to_date(as_of)

    specs =
      Enum.flat_map(plan, fn {days_ago, count, kind} ->
        day = Date.add(today, -days_ago)

        for i <- 0..(count - 1)//1 do
          offset = if count == 1, do: 0, else: div(10 * 3600 * i, count - 1)
          at = DateTime.new!(day, ~T[01:00:00.000000], "Etc/UTC") |> DateTime.add(offset, :second)

          if days_ago == 0 and DateTime.compare(at, as_of) == :gt do
            raise ArgumentError, "day-zero row would land after as_of"
          end

          spec_for_kind!(kind, at)
        end
      end)

    insert_many!(tenant_id, specs)
  end

  defp spec_for_kind!(:confirmed, at), do: %{dispatched_at: at, confirmed: true}
  defp spec_for_kind!(:unconfirmed, at), do: %{dispatched_at: at}
  defp spec_for_kind!(:deferred, at), do: %{dispatched_at: at, last_event_type: :deferred}

  defp spec_for_kind!(kind, _at),
    do: raise(ArgumentError, "unknown traffic kind #{inspect(kind)}")

  defp build_entry!(tenant_id, spec) do
    dispatched_at = spec |> Map.fetch!(:dispatched_at) |> DateTime.truncate(:microsecond)
    confirmed = Map.get(spec, :confirmed, false)
    unique = System.unique_integer([:positive])

    delivered_at = if confirmed, do: DateTime.add(dispatched_at, 5, :second)
    last_event_at = delivered_at || dispatched_at

    if DateTime.compare(last_event_at, dispatched_at) == :lt do
      raise ArgumentError, "last_event_at must not be earlier than dispatched_at"
    end

    %{
      id: UUIDv7.generate(),
      tenant_id: tenant_id,
      mailable: "Mailglass.AbsenceFixtures.Mailer",
      stream: :transactional,
      recipient: "bulk-#{unique}@example.test",
      recipient_domain: "example.test",
      status: Map.get(spec, :status, :sent),
      last_event_type:
        Map.get(spec, :last_event_type, if(confirmed, do: :delivered, else: :dispatched)),
      last_event_at: last_event_at,
      dispatched_at: dispatched_at,
      delivered_at: delivered_at,
      terminal: false,
      metadata: %{},
      lock_version: 1,
      inserted_at: dispatched_at,
      updated_at: dispatched_at
    }
  end
end
