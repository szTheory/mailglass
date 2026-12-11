defmodule Mailglass.Operator.DeliveriesAbsenceFilterTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.Deliveries
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]

  setup do
    Mailglass.Clock.Frozen.freeze(@as_of)
    on_exit(&Mailglass.Clock.Frozen.unfreeze/0)
    :ok
  end

  defp hours_ago(hours), do: DateTime.add(@as_of, -hours * 3600, :second)

  defp insert!(tenant, attrs) do
    AbsenceFixtures.insert_delivery!(Map.put(Map.new(attrs), :tenant_id, tenant))
  end

  defp list(tenant, extra) do
    Deliveries.list_recent_deliveries_page(
      Map.merge(%{tenant_id: tenant, per_page: 100}, Map.new(extra))
    )
  end

  defp ids(page), do: page.entries |> Enum.map(& &1.id) |> Enum.sort()

  describe "absence: :awaiting_report" do
    test "lists the sent-but-unconfirmed row for the selected tenant only" do
      candidate = insert!("tenant-a", dispatched_at: hours_ago(72))

      insert!("tenant-a",
        dispatched_at: hours_ago(72),
        delivered_at: hours_ago(71),
        last_event_type: :delivered
      )

      insert!("tenant-a", dispatched_at: hours_ago(10))
      insert!("tenant-b", dispatched_at: hours_ago(72))

      page = list("tenant-a", absence: :awaiting_report, window_hours: 168)

      assert page.total_count == 1
      assert ids(page) == [candidate.id]
    end
  end
end
