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
end
