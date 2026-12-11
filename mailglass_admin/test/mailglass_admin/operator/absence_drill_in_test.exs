defmodule MailglassAdmin.Operator.AbsenceDrillInTest do
  use MailglassAdmin.LiveViewCase, async: false

  import MailglassAdmin.TestSupport.AbsenceLive

  defp hours_ago(hours), do: DateTime.add(DateTime.utc_now(), -hours, :hour)

  defp seed! do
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

    insert_delivery!(
      recipient: "fresh@example.com",
      dispatched_at: hours_ago(2),
      last_event_at: hours_ago(2),
      last_event_type: :dispatched
    )

    :ok
  end

  # The list renders each row more than once (responsive variants), so rows are
  # identified by the distinct recipients shown, never by element count.
  defp listed(view) do
    html =
      view
      |> render()
      |> Floki.parse_document!()
      |> Floki.find("[data-testid='operator-delivery-row']")
      |> Floki.text()

    ~w(awaiting delivered fresh)
    |> Enum.filter(&(html =~ "#{&1}@example.com"))
  end

  defp params(extra) do
    Map.merge(%{"tenant_id" => tenant_id(), "view" => "deliveries"}, Map.new(extra))
  end

  test "absence=awaiting_report lists only the sent-but-unconfirmed row", %{conn: conn} do
    seed!()

    {:ok, view, _html} =
      live(
        operator_conn(conn),
        operator_path(params(%{"absence" => "awaiting_report", "window_hours" => "168"}))
      )

    assert listed(view) == ["awaiting"]
  end

  test "without absence every row lists", %{conn: conn} do
    seed!()

    {:ok, view, _html} =
      live(operator_conn(conn), operator_path(params(%{"window_hours" => "168"})))

    assert listed(view) == ~w(awaiting delivered fresh)
  end

  test "an invalid absence value is dropped with a visible note", %{conn: conn} do
    seed!()

    {:ok, view, _html} =
      live(
        operator_conn(conn),
        operator_path(params(%{"absence" => "bogus", "window_hours" => "168"}))
      )

    assert listed(view) == ~w(awaiting delivered fresh)

    assert view
           |> element("[data-testid='filters-url-invalid-note']")
           |> render() =~ "Showing results without the delivery report filter."
  end
end
