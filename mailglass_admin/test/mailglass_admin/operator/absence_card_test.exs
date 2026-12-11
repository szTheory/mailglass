defmodule MailglassAdmin.Operator.AbsenceCardTest do
  @moduledoc """
  The delivery-absence card and the all-clear gate on the health overview.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MailglassAdmin.Operator.HealthOverview

  @checked_at ~U[2026-10-28 12:00:00Z]
  @queued_none %{count: 0, lookback_hours: 720}

  defp ready_states do
    for key <- [:failed_ingest, :orphan_backlog, :delivery_activity, :inbound_activity],
        into: %{},
        do: {key, %{status: :ready, checked_at: @checked_at}}
  end

  defp result(verdict, reason, evidence \\ %{}, window \\ %{}) do
    %{
      verdict: verdict,
      reason: reason,
      evidence: evidence,
      as_of: @checked_at,
      window: window
    }
  end

  defp flowing, do: result(:confirmed_flowing, :confirmations_current)

  defp render_overview(overrides) do
    assigns =
      Keyword.merge(
        [
          issues: [],
          activity: %{deliveries: %{total: 21}, inbound: %{total: 3}},
          states: ready_states(),
          deliveries_path: "/ops/mail?view=deliveries",
          inbound_path: "/ops/mail/inbound",
          window_copy: "Last 7 days",
          window_description: "Health looks at the last 7 days.",
          observed_at: @checked_at
        ],
        overrides
      )

    render_component(&HealthOverview.overview/1, assigns)
  end

  defp parse(html), do: Floki.parse_fragment!(html)

  defp text(html, selector),
    do: html |> parse() |> Floki.find(selector) |> Floki.text() |> String.trim()

  defp status_text(html), do: text(html, "[data-testid='operator-health-status']")
  defp card_text(html), do: text(html, "[data-testid='operator-health-absence']")

  describe "tracer: the gate and the card" do
    test "a flowing verdict with a known-zero queued count earns the all-clear" do
      html = render_overview(absence: flowing(), absence_queued: @queued_none)

      assert html =~ ~s(data-testid="operator-health-absence")
      assert card_text(html) =~ "Delivery reports are arriving"
      assert status_text(html) =~ "No issues found"
    end

    test "insufficient data names the minimum and withholds the all-clear" do
      html =
        render_overview(
          absence: result(:insufficient_data, :below_dispatch_floor),
          absence_queued: @queued_none
        )

      assert card_text(html) =~ "Not enough history yet"
      assert card_text(html) =~ "at least 10 sent emails"
      refute html =~ "No issues found"
      assert status_text(html) =~ "No failed emails recorded"
    end

    test "nil and :loading render the loading card and withhold the all-clear" do
      for absence <- [nil, :loading] do
        html = render_overview(absence: absence, absence_queued: @queued_none)

        assert html =~ ~s(aria-busy="true")
        assert card_text(html) =~ "Checking delivery reports"
        refute html =~ ~s(role="status")
        refute html =~ "No issues found"
        assert status_text(html) =~ "No failed emails recorded"
        assert status_text(html) =~ "Delivery reports are still being checked."
      end
    end

    test "an unknown or unfinished queued count withholds the all-clear for a flowing verdict" do
      for queued <- [nil, %{count: 3, lookback_hours: 720}, %{count: "0"}, 0] do
        html = render_overview(absence: flowing(), absence_queued: queued)

        refute html =~ "No issues found"
        assert status_text(html) =~ "No failed emails recorded"
        assert card_text(html) =~ "Delivery reports are arriving"
      end

      positive = render_overview(absence: flowing(), absence_queued: %{count: 3})
      assert status_text(positive) =~ "Some emails are still queued"

      unfinished = render_overview(absence: flowing(), absence_queued: nil)
      assert status_text(unfinished) =~ "The check for queued emails has not finished."
    end

    test "an unavailable result never reads as an all-clear" do
      html =
        render_overview(
          absence: result(:unavailable, :read_failed),
          absence_queued: @queued_none
        )

      assert card_text(html) =~ "Can't check right now"
      refute html =~ "No issues found"
    end
  end
end
