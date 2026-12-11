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

  describe "the filter in the toolbar" do
    test "the chip names the filter in words with a 44px Remove control", %{conn: conn} do
      seed!()

      for {value, words} <- [
            {"awaiting_report", "Sent, no delivery report yet"},
            {"not_handed_off", "Queued, not handed to the provider"}
          ] do
        {:ok, view, _html} =
          live(operator_conn(conn), operator_path(params(%{"absence" => value})))

        assert has_element?(view, "[data-testid='filters-absence-chip']", words)

        assert has_element?(
                 view,
                 "[data-testid='filters-absence-chip'] a.min-h-11[data-testid='filters-absence-remove']",
                 "Remove"
               )
      end
    end

    test "no chip without the parameter", %{conn: conn} do
      seed!()
      {:ok, view, _html} = live(operator_conn(conn), operator_path(params(%{})))
      refute has_element?(view, "[data-testid='filters-absence-chip']")
    end

    test "the filter survives a Provider change", %{conn: conn} do
      seed!()

      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(params(%{"absence" => "awaiting_report", "window_hours" => "168"}))
        )

      view
      |> form("#operator-filters", %{"filters" => %{"provider" => "postmark"}})
      |> render_change()

      query = view |> assert_patch() |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert query["absence"] == "awaiting_report"
      assert query["provider"] == "postmark"
    end

    test "Remove and Clear filters both drop the filter", %{conn: conn} do
      seed!()

      {:ok, view, _html} =
        live(operator_conn(conn), operator_path(params(%{"absence" => "awaiting_report"})))

      href =
        view
        |> element("[data-testid='filters-absence-remove']")
        |> render()
        |> Floki.parse_fragment!()
        |> Floki.attribute("href")
        |> hd()

      refute href =~ "absence"
      assert href =~ "tenant_id=#{tenant_id()}"

      view |> element("button[phx-click='clear_filters']") |> render_click()
      query = view |> assert_patch() |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      refute Map.has_key?(query, "absence")
    end

    test "an empty filtered list shows the filtered-empty pane", %{conn: conn} do
      insert_delivery!(recipient: "fresh@example.com")

      {:ok, view, _html} =
        live(operator_conn(conn), operator_path(params(%{"absence" => "not_handed_off"})))

      assert has_element?(view, "[data-testid='operator-empty-filtered']")
      refute has_element?(view, "[data-testid='operator-empty-truly']")
    end
  end
end
