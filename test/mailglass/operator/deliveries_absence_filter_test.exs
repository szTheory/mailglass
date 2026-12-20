defmodule Mailglass.Operator.DeliveriesAbsenceFilterTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.Deliveries
  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]

  setup do
    Mailglass.Clock.Frozen.freeze(@as_of)
    on_exit(&Mailglass.Clock.Frozen.unfreeze/0)
    :ok
  end

  defp hours_ago(hours), do: DateTime.add(@as_of, -hours * 3600, :second)
  defp minutes_ago(minutes), do: DateTime.add(@as_of, -minutes * 60, :second)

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

  # Each role is a row, named so the expected sets below read as the contract.
  defp awaiting_matrix!(tenant) do
    sent = fn at, extra ->
      insert!(tenant, Map.merge(%{dispatched_at: at, last_event_at: at}, Map.new(extra))).id
    end

    %{
      in_exactly_24h: sent.(hours_ago(24), []),
      out_23h59m: sent.(minutes_ago(23 * 60 + 59), []),
      in_exactly_168h: sent.(hours_ago(168), []),
      out_169h: sent.(hours_ago(169), []),
      in_dispatched_status: sent.(hours_ago(50), status: :dispatched),
      in_deferred: sent.(hours_ago(50), last_event_type: :deferred),
      out_delivered: sent.(hours_ago(50), delivered_at: hours_ago(49), last_event_type: :delivered),
      out_terminal: sent.(hours_ago(50), terminal: true),
      out_bounced: sent.(hours_ago(50), last_event_type: :bounced),
      out_rejected: sent.(hours_ago(50), last_event_type: :rejected),
      out_complained: sent.(hours_ago(50), last_event_type: :complained),
      out_unsubscribed: sent.(hours_ago(50), last_event_type: :unsubscribed),
      out_failed: sent.(hours_ago(50), last_event_type: :failed),
      out_opened: sent.(hours_ago(50), last_event_type: :opened),
      out_clicked: sent.(hours_ago(50), last_event_type: :clicked),
      out_queued_status: sent.(hours_ago(50), status: :queued, last_event_type: :queued)
    }
  end

  defp queued_matrix!(tenant) do
    queued = fn at, extra ->
      insert!(
        tenant,
        Map.merge(
          %{status: :queued, last_event_type: :queued, inserted_at: at, last_event_at: at},
          Map.new(extra)
        )
      ).id
    end

    %{
      in_exactly_15m: queued.(minutes_ago(15), []),
      out_14m: queued.(minutes_ago(14), []),
      in_exactly_720h: queued.(hours_ago(720), []),
      out_721h: queued.(hours_ago(721), []),
      in_old_queued: queued.(hours_ago(100), []),
      out_sent: queued.(hours_ago(100), status: :sent, last_event_type: :sent)
    }
  end

  defp expected(matrix, prefix) do
    matrix
    |> Enum.filter(fn {role, _id} -> role |> Atom.to_string() |> String.starts_with?(prefix) end)
    |> Enum.map(&elem(&1, 1))
    |> Enum.sort()
  end

  describe "parity with the read model" do
    test "awaiting_report lists exactly the boundary-matrix candidates and equals read_tenant" do
      matrix = awaiting_matrix!("tenant-a")
      _other = awaiting_matrix!("tenant-b")

      page = list("tenant-a", absence: :awaiting_report, window_hours: 168)
      read = DeliveryAbsence.read_tenant(tenant_id: "tenant-a", as_of: @as_of)

      want = expected(matrix, "in_")
      assert length(want) == 4
      assert ids(page) == want
      assert page.total_count == 4
      assert page.total_count == read.dispatched_unconfirmed.count
    end

    test "not_handed_off lists exactly the stuck queued rows and equals read_tenant" do
      matrix = queued_matrix!("tenant-a")
      _other = queued_matrix!("tenant-b")

      page = list("tenant-a", absence: :not_handed_off, window_hours: 720)
      read = DeliveryAbsence.read_tenant(tenant_id: "tenant-a", as_of: @as_of)

      want = expected(matrix, "in_")
      assert length(want) == 3

      assert ids(page) == want
      assert page.total_count == 3
      assert page.total_count == read.stuck_queued.count
    end
  end

  describe "tenant isolation" do
    test "tenant B rows never appear under tenant A for either kind" do
      a_wait = insert!("tenant-a", dispatched_at: hours_ago(50), last_event_at: hours_ago(50))
      b_wait = insert!("tenant-b", dispatched_at: hours_ago(50), last_event_at: hours_ago(50))

      a_queued =
        insert!("tenant-a",
          status: :queued,
          last_event_type: :queued,
          inserted_at: hours_ago(5),
          last_event_at: hours_ago(5)
        )

      b_queued =
        insert!("tenant-b",
          status: :queued,
          last_event_type: :queued,
          inserted_at: hours_ago(5),
          last_event_at: hours_ago(5)
        )

      assert ids(list("tenant-a", absence: :awaiting_report, window_hours: 168)) == [a_wait.id]
      assert ids(list("tenant-a", absence: :not_handed_off, window_hours: 720)) == [a_queued.id]
      assert ids(list("tenant-b", absence: :awaiting_report, window_hours: 168)) == [b_wait.id]
      assert ids(list("tenant-b", absence: :not_handed_off, window_hours: 720)) == [b_queued.id]
    end
  end

  describe "validation" do
    test "an unknown absence atom raises" do
      assert_raise ArgumentError, ~r/awaiting_report/, fn ->
        list("tenant-a", absence: :everything)
      end
    end

    test "nil and empty string leave the list unfiltered" do
      row = insert!("tenant-a", dispatched_at: hours_ago(2), last_event_at: hours_ago(2))

      assert ids(list("tenant-a", absence: nil)) == [row.id]
      assert ids(list("tenant-a", absence: "")) == [row.id]
    end

    test "restrict/3 with a blank tenant raises" do
      for kind <- [:awaiting_report, :not_handed_off] do
        assert_raise ArgumentError, fn ->
          DeliveryAbsence.restrict(Mailglass.Outbound.Delivery, kind, tenant_id: "")
        end
      end
    end

    test "awaiting_report excludes a row dispatched less than 24 hours ago" do
      insert!("tenant-a", dispatched_at: hours_ago(10), last_event_at: hours_ago(10))

      assert list("tenant-a", absence: :awaiting_report, window_hours: 168).total_count == 0
    end
  end

  describe "window composition" do
    test "a 24 hour window never widens the finding" do
      recent_event =
        insert!("tenant-a", dispatched_at: hours_ago(30), last_event_at: hours_ago(10))

      _old_event =
        insert!("tenant-a", dispatched_at: hours_ago(72), last_event_at: hours_ago(72))

      page = list("tenant-a", absence: :awaiting_report, window_hours: 24)

      assert ids(page) == [recent_event.id]
    end
  end
end
