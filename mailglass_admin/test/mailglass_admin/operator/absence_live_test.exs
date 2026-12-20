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

  describe "failure shapes fail closed" do
    for {name, {_reader, _opts}} <- failure_readers() do
      test "a verdict read that #{name} shows the unavailable card and keeps the overview", %{
        conn: conn
      } do
        {reader, opts} = Keyword.fetch!(failure_readers(), unquote(name))
        insert_delivery!(last_event_type: :delivered)
        OperatorFixtures.arm_absence_reader!(reader, [queue_reader: queue_result(0)] ++ opts)

        {:ok, view, _html} = open(conn)
        html = render_async(view)
        card = view |> element(@card) |> render()

        assert card |> Floki.parse_fragment!() |> Floki.text() =~ "Can't check right now"
        refute card =~ "text-success"
        refute html =~ "No issues found"
        refute html =~ "Delivery reports are arriving"
        assert has_element?(view, @status)
        assert has_element?(view, "[data-testid='operator-health-activity']")
        assert has_element?(view, "button[phx-click='retry_health']")
      end
    end

    for {name, {_reader, _opts}} <- queue_failure_readers() do
      test "a queue read that #{name} withholds the all-clear and claims nothing queued", %{
        conn: conn
      } do
        {queue_reader, opts} = Keyword.fetch!(queue_failure_readers(), unquote(name))
        insert_delivery!(last_event_type: :delivered)

        OperatorFixtures.arm_absence_reader!(
          flowing_verdict(),
          [queue_reader: queue_reader] ++ opts
        )

        {:ok, view, _html} = open(conn)
        html = render_async(view)

        assert has_element?(view, @card, "Delivery reports are arriving")
        refute html =~ "No issues found"
        assert has_element?(view, @status, "No failed emails recorded")
        assert has_element?(view, @status, "The check for queued emails has not finished.")
        refute html =~ "still queued"
        refute html =~ "View queued emails"
        assert has_element?(view, "[data-testid='operator-health-activity']")
        assert has_element?(view, "button[phx-click='retry_health']")
      end
    end
  end

  describe "no Account, no read" do
    defp arm_recording! do
      OperatorFixtures.arm_absence_reader!(
        recording_reader(self(), flowing_verdict()),
        queue_reader: recording_queue_reader(self(), queue_result(0))
      )
    end

    test "two Accounts and no tenant_id shows the chooser and reads nothing", %{conn: conn} do
      insert_delivery!(tenant_id: "alpha-tenant", provider_message_id: "pm-alpha")
      insert_delivery!(tenant_id: "beta-tenant", provider_message_id: "pm-beta")
      arm_recording!()

      {:ok, view, html} = live(operator_conn(conn), "/ops/mail")
      html = html <> render_async(view)

      assert html =~ "Choose an Account"
      refute has_element?(view, @card)
      refute_receive {:absence_read, _, _}, 100
      refute_receive {:absence_queue_read, _}, 100
    end

    test "zero Accounts shows no card and reads nothing", %{conn: conn} do
      arm_recording!()

      {:ok, view, _html} = live(operator_conn(conn), "/ops/mail")
      render_async(view)

      refute has_element?(view, @card)
      refute_receive {:absence_read, _, _}, 100
      refute_receive {:absence_queue_read, _}, 100
    end
  end

  describe "Account scoping" do
    test "the selected Account is the only one read, with the documented filters", %{conn: conn} do
      insert_delivery!(tenant_id: "alpha-tenant", provider_message_id: "pm-alpha")
      insert_delivery!(tenant_id: "beta-tenant", provider_message_id: "pm-beta")

      OperatorFixtures.arm_absence_reader!(
        recording_reader(self(), flowing_verdict()),
        queue_reader: recording_queue_reader(self(), queue_result(0))
      )

      {:ok, view, _html} =
        live(operator_conn(conn), operator_path(%{"tenant_id" => "beta-tenant"}))

      render_async(view)

      assert_received {:absence_read, %{tenant_id: "beta-tenant"} = filters, []}
      assert map_size(filters) == 1
      assert_received {:absence_queue_read, %{tenant_id: "beta-tenant", sample_limit: 1} = q}
      assert map_size(q) == 2
      refute_received {:absence_read, _, _}
      refute_received {:absence_queue_read, _}
    end
  end

  describe "stale results" do
    test "a result arriving after the Account was cleared is not applied", %{conn: conn} do
      insert_delivery!(tenant_id: "alpha-tenant", provider_message_id: "pm-alpha")
      insert_delivery!(provider_message_id: "pm-selected")

      OperatorFixtures.arm_absence_reader!(
        blocking_reader(self(), :verdict, flowing_verdict()),
        queue_reader: blocking_queue_reader(self(), :queue, queue_result(0))
      )

      {:ok, view, _html} = open(conn)
      assert_receive {:blocked, :verdict, verdict_pid}
      assert_receive {:blocked, :queue, queue_pid}

      html = render_patch(view, "/ops/mail")
      assert html =~ "Choose an Account"

      send(verdict_pid, :release)
      send(queue_pid, :release)
      html = render_async(view)

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.absence == nil
      assert assigns.absence_queued == nil
      assert assigns.absence_for == nil
      assert html =~ "Choose an Account"
      refute has_element?(view, @card)
    end
  end

  describe "refresh coalescing" do
    test "a second delivery update inside 30 seconds reuses the result; Refresh re-reads", %{
      conn: conn
    } do
      insert_delivery!(last_event_type: :delivered)

      OperatorFixtures.arm_absence_reader!(
        recording_reader(self(), flowing_verdict()),
        queue_reader: recording_queue_reader(self(), queue_result(0))
      )

      {:ok, view, _html} = open(conn)
      render_async(view)
      assert_received {:absence_read, _, _}
      assert_received {:absence_queue_read, _}

      broadcast = fn ->
        Phoenix.PubSub.broadcast(
          Mailglass.PubSub,
          Mailglass.PubSub.Topics.events(tenant_id()),
          {:delivery_updated, Ecto.UUID.generate(), :delivered, %{tenant_id: tenant_id()}}
        )

        render(view)
        render_async(view)
      end

      broadcast.()
      broadcast.()
      refute_receive {:absence_read, _, _}, 100
      refute_receive {:absence_queue_read, _}, 100

      render_click(view, "retry_health")
      render_async(view)
      assert_receive {:absence_read, _, _}
      assert_receive {:absence_queue_read, _}
    end

    test "delivery updates while a read is in flight keep it: one read per leg, then it settles",
         %{conn: conn} do
      insert_delivery!(last_event_type: :delivered)

      OperatorFixtures.arm_absence_reader!(
        blocking_reader(self(), :verdict, flowing_verdict()),
        queue_reader: blocking_queue_reader(self(), :queue, queue_result(0))
      )

      {:ok, view, _html} = open(conn)
      assert_receive {:blocked, :verdict, verdict_pid}
      assert_receive {:blocked, :queue, queue_pid}

      for _ <- 1..5 do
        Phoenix.PubSub.broadcast(
          Mailglass.PubSub,
          Mailglass.PubSub.Topics.events(tenant_id()),
          {:delivery_updated, Ecto.UUID.generate(), :delivered, %{tenant_id: tenant_id()}}
        )

        html = render(view)
        assert html =~ "Checking delivery reports"
        refute html =~ "No issues found"
      end

      refute_receive {:blocked, :verdict, _}, 100
      refute_receive {:blocked, :queue, _}, 100
      assert :sys.get_state(view.pid).socket.assigns.absence == :loading

      send(verdict_pid, :release)
      send(queue_pid, :release)
      html = render_async(view)

      assert html =~ "No issues found"
      assert has_element?(view, @card, "Delivery reports are arriving")
    end

    test "an Account change during a read discards the old read and starts a new one", %{
      conn: conn
    } do
      insert_delivery!(tenant_id: "alpha-tenant", provider_message_id: "pm-alpha")
      insert_delivery!(provider_message_id: "pm-selected")

      test_pid = self()

      OperatorFixtures.arm_absence_reader!(
        fn %{tenant_id: id}, _opts ->
          send(test_pid, {:blocked, {:verdict, id}, self()})

          receive do
            :release ->
              if id == "alpha-tenant", do: insufficient_verdict(), else: flowing_verdict()
          after
            5_000 -> flowing_verdict()
          end
        end,
        queue_reader: queue_result(0)
      )

      {:ok, view, _html} = open(conn)
      assert_receive {:blocked, {:verdict, "test-tenant"}, old_pid}

      render_patch(view, operator_path(%{"tenant_id" => "alpha-tenant"}))
      assert_receive {:blocked, {:verdict, "alpha-tenant"}, new_pid}

      send(old_pid, :release)
      send(new_pid, :release)
      html = render_async(view)

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.absence_for == "alpha-tenant"
      assert assigns.absence.verdict == :insufficient_data
      refute html =~ "No issues found"
    end
  end
end
