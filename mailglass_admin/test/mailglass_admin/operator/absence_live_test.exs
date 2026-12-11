defmodule MailglassAdmin.Operator.AbsenceLiveTest do
  # Arms a global reader registry (the readers run in async tasks), so it never
  # runs concurrently with another LiveView test.
  use MailglassAdmin.LiveViewCase, async: false

  import MailglassAdmin.TestSupport.AbsenceLive

  alias Mailglass.Operator.DeliveryAbsence
  alias MailglassAdmin.TestSupport.OperatorFixtures

  @card "[data-testid='operator-health-absence']"
  @status "[data-testid='operator-health-status']"

  setup do
    OperatorFixtures.clear_absence_reader!()
    on_exit(&OperatorFixtures.clear_absence_reader!/0)
    :ok
  end

  defp open(conn, params \\ %{}) do
    live(operator_conn(conn), operator_path(Map.merge(%{"tenant_id" => tenant_id()}, params)))
  end

  defp hours_ago(hours), do: DateTime.add(DateTime.utc_now(), -hours, :hour)

  describe "real database: the card and the all-clear" do
    test "one delivered email is not enough history, and no all-clear shows", %{conn: conn} do
      insert_delivery!(
        status: :sent,
        last_event_type: :delivered,
        dispatched_at: hours_ago(3),
        delivered_at: hours_ago(3),
        last_event_at: hours_ago(3)
      )

      {:ok, view, _html} = open(conn)
      html = render_async(view)

      assert has_element?(view, @card)
      assert has_element?(view, @card, "Not enough history yet")
      refute html =~ "No issues found"
    end

    test "a flowing history with no queued emails earns the all-clear", %{conn: conn} do
      seed_flowing!()

      assert %{verdict: :confirmed_flowing} = DeliveryAbsence.verdict(%{tenant_id: tenant_id()})
      assert DeliveryAbsence.read_tenant(%{tenant_id: tenant_id()}).stuck_queued.count == 0

      {:ok, view, _html} = open(conn)
      render_async(view)

      assert has_element?(view, @card, "Delivery reports are arriving")
      assert has_element?(view, @status, "No issues found")
    end

    test "one real stuck queued email withholds the all-clear", %{conn: conn} do
      seed_flowing!()

      insert_delivery!(
        status: :queued,
        last_event_type: :queued,
        inserted_at: DateTime.add(DateTime.utc_now(), -20, :minute)
      )

      assert %{verdict: :confirmed_flowing} = DeliveryAbsence.verdict(%{tenant_id: tenant_id()})
      assert DeliveryAbsence.read_tenant(%{tenant_id: tenant_id()}).stuck_queued.count == 1

      {:ok, view, _html} = open(conn)
      html = render_async(view)

      assert has_element?(view, @card, "Delivery reports are arriving")
      refute html =~ "No issues found"
      assert has_element?(view, @status, "No failed emails recorded")
      assert has_element?(view, @status, "still queued")
    end
  end

  describe "loading and the reader seam" do
    test "before the results arrive the card is loading and never an all-clear", %{conn: conn} do
      insert_delivery!(last_event_type: :delivered)

      OperatorFixtures.arm_absence_reader!(
        blocking_reader(self(), :verdict, flowing_verdict()),
        queue_reader: blocking_queue_reader(self(), :queue, queue_result(0))
      )

      {:ok, view, static_html} = open(conn)

      assert static_html =~ "Checking delivery reports"
      assert static_html =~ ~s(aria-busy="true")
      refute static_html =~ "No issues found"

      assert_receive {:blocked, :verdict, verdict_pid}
      assert_receive {:blocked, :queue, queue_pid}

      html = render(view)
      assert html =~ "Checking delivery reports"
      assert has_element?(view, "#{@card}[aria-busy='true']")
      refute has_element?(view, "#{@card} [role='status']")
      refute html =~ "No issues found"

      send(verdict_pid, :release)
      send(queue_pid, :release)
      html = render_async(view)
      assert html =~ "No issues found"
    end

    test "armed readers render for the Account and get only the documented filters", %{
      conn: conn
    } do
      OperatorFixtures.arm_absence_reader!(
        recording_reader(self(), insufficient_verdict()),
        queue_reader: recording_queue_reader(self(), queue_result(0))
      )

      {:ok, view, _html} = open(conn)
      html = render_async(view)

      assert has_element?(view, @card, "Not enough history yet")
      refute html =~ "No issues found"
      assert_received {:absence_read, %{tenant_id: "test-tenant"} = filters, []}
      assert map_size(filters) == 1
      assert_received {:absence_queue_read, %{tenant_id: "test-tenant", sample_limit: 1} = q}
      assert map_size(q) == 2
    end
  end
end
