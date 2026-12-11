defmodule MailglassAdmin.Operator.AbsenceLinksTest do
  # Arms a global reader registry (the readers run in async tasks), so it never
  # runs concurrently with another LiveView test.
  use MailglassAdmin.LiveViewCase, async: false

  import MailglassAdmin.TestSupport.AbsenceLive

  alias MailglassAdmin.TestSupport.OperatorFixtures

  @awaiting "[data-testid='operator-health-absence-link-awaiting-report']"
  @queued "[data-testid='operator-health-absence-link-queued']"
  @card "[data-testid='operator-health-absence']"

  setup do
    OperatorFixtures.clear_absence_reader!()
    on_exit(&OperatorFixtures.clear_absence_reader!/0)
    :ok
  end

  defp open(conn, params \\ %{}) do
    live(operator_conn(conn), operator_path(Map.merge(%{"tenant_id" => tenant_id()}, params)))
  end

  defp hours_ago(hours), do: DateTime.add(DateTime.utc_now(), -hours, :hour)

  defp verdict(kind, evidence \\ %{unconfirmed: 7}) do
    %{
      verdict: kind,
      reason: :confirmations_stopped,
      evidence: evidence,
      as_of: DateTime.utc_now(),
      window: %{stall_lookback_hours: 168}
    }
  end

  defp queue(count, lookback \\ 720) do
    %{
      tenant_id: tenant_id(),
      as_of: DateTime.utc_now(),
      window: %{queued_lookback_hours: lookback},
      stuck_queued: %{count: count}
    }
  end

  defp arm(verdict, queue_result \\ nil) do
    opts = if queue_result, do: [queue_reader: queue_result], else: []
    OperatorFixtures.arm_absence_reader!(verdict, opts)
  end

  defp href(view, selector) do
    view
    |> element(selector)
    |> render()
    |> Floki.parse_fragment!()
    |> Floki.attribute("href")
    |> hd()
  end

  defp query(href), do: href |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()

  describe "the awaiting-report link" do
    for kind <- [:stalled, :unconfirmable] do
      test "a #{kind} card links to the Account's awaiting-report list with its own window", %{
        conn: conn
      } do
        arm(verdict(unquote(kind)))

        {:ok, view, _html} =
          open(conn, %{
            "provider" => "postmark",
            "search" => "someone",
            "event" => "delivered",
            "window_hours" => "24"
          })

        render_async(view)

        assert has_element?(view, @awaiting, "View emails with no delivery report")
        params = view |> href(@awaiting) |> query()

        assert params["view"] == "deliveries"
        assert params["tenant_id"] == tenant_id()
        assert params["absence"] == "awaiting_report"
        assert params["window_hours"] == "168"
        refute Map.has_key?(params, "provider")
        refute Map.has_key?(params, "search")
        refute Map.has_key?(params, "event")
      end
    end

    test "no other verdict links, even with unconfirmed evidence", %{conn: conn} do
      for kind <- [:confirmed_flowing, :quiet, :silent, :insufficient_data, :unavailable] do
        arm(verdict(kind))
        {:ok, view, _html} = open(conn)
        render_async(view)
        assert has_element?(view, @card)
        refute has_element?(view, @awaiting), "#{kind} must not link"
      end
    end

    test "the loading state shows no link", %{conn: conn} do
      OperatorFixtures.arm_absence_reader!(blocking_reader(self(), :verdict, verdict(:stalled)))
      {:ok, view, _html} = open(conn)
      assert_receive {:blocked, :verdict, pid}
      refute has_element?(view, @awaiting)
      send(pid, :release)
      render_async(view)
      assert has_element?(view, @awaiting)
    end

    test "a zero or missing unconfirmed count shows no link", %{conn: conn} do
      arm(verdict(:stalled, %{unconfirmed: 0}))
      {:ok, view, _html} = open(conn)
      render_async(view)
      refute has_element?(view, @awaiting)

      arm(verdict(:stalled, %{}))
      {:ok, view, _html} = open(conn)
      render_async(view)
      refute has_element?(view, @awaiting)
    end
  end

  describe "the queued link" do
    test "a positive count shows the sentence and a link with the queue window", %{conn: conn} do
      arm(verdict(:quiet), queue(3, 720))
      {:ok, view, _html} = open(conn)
      render_async(view)

      assert has_element?(
               view,
               @card,
               "3 emails are still queued and were not handed to your provider."
             )

      assert has_element?(view, @queued, "View queued emails")
      params = view |> href(@queued) |> query()
      assert params["absence"] == "not_handed_off"
      assert params["window_hours"] == "720"
      assert params["tenant_id"] == tenant_id()
      refute has_element?(view, @awaiting)
    end

    test "zero, a raising reader, a malformed result and a timeout show nothing", %{conn: conn} do
      cases = [
        {queue(0), []},
        {fn _filters -> raise "boom" end, []},
        {fn _filters -> :nope end, []},
        {fn _filters -> Process.sleep(2_000) end, [timeout_ms: 50]}
      ]

      for {reader, opts} <- cases do
        OperatorFixtures.arm_absence_reader!(verdict(:quiet), [queue_reader: reader] ++ opts)
        {:ok, view, _html} = open(conn)
        html = render_async(view)
        refute has_element?(view, @queued)
        refute html =~ "still queued and were not handed"
      end
    end
  end

  describe "following the links over real rows" do
    test "the awaiting-report link lists the unconfirmed row and not the delivered one", %{
      conn: conn
    } do
      insert_delivery!(
        recipient: "awaiting@example.com",
        dispatched_at: hours_ago(72),
        last_event_at: hours_ago(72),
        last_event_type: :dispatched
      )

      insert_delivery!(
        recipient: "delivered@example.com",
        dispatched_at: hours_ago(72),
        delivered_at: hours_ago(71),
        last_event_at: hours_ago(71),
        last_event_type: :delivered
      )

      arm(verdict(:stalled))
      {:ok, view, _html} = open(conn)
      render_async(view)

      view |> element(@awaiting) |> render_click()
      html = render(view)

      assert html =~ "awaiting@example.com"
      refute html =~ "delivered@example.com"
    end

    test "the queued link lists the queued row and not the sent one", %{conn: conn} do
      insert_delivery!(
        recipient: "queuedrow@example.com",
        status: :queued,
        last_event_type: :queued,
        inserted_at: hours_ago(2)
      )

      insert_delivery!(
        recipient: "sentrow@example.com",
        dispatched_at: hours_ago(2),
        last_event_at: hours_ago(2),
        last_event_type: :dispatched
      )

      arm(verdict(:quiet), queue(1, 720))
      {:ok, view, _html} = open(conn)
      render_async(view)

      view |> element(@queued) |> render_click()
      html = render(view)

      assert html =~ "queuedrow@example.com"
      refute html =~ "sentrow@example.com"
    end
  end
end
