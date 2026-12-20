defmodule MailglassAdmin.Operator.AbsenceCardTest do
  @moduledoc """
  The delivery-absence card and the all-clear gate on the health overview.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Mailglass.Operator.DeliveryAbsence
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

  defp render_card(absence, links \\ []) do
    render_component(&HealthOverview.absence_card/1, absence: absence, links: links)
  end

  defp heading(html), do: text(html, "h2")

  describe "closed copy" do
    test "every verdict and reason has a heading, body and next step" do
      for verdict <- DeliveryAbsence.verdicts(),
          reason <- Map.fetch!(DeliveryAbsence.verdict_reasons(), verdict) do
        html = render_card(result(verdict, reason, %{zero_days_now: 9, envelope_days: 3}))
        tree = parse(html)

        assert [h2] = Floki.find(tree, "h2")
        assert Floki.text(h2) |> String.trim() != ""
        assert Floki.attribute(h2, "data-absence-verdict") == [Atom.to_string(verdict)]

        paragraphs = Floki.find(tree, "p.text-body")

        if verdict == :confirmed_flowing do
          assert length(paragraphs) == 1
        else
          assert length(paragraphs) == 2
        end

        for p <- paragraphs, do: assert(Floki.text(p) |> String.trim() != "")
      end
    end

    test "heading is visible text, the icon is aria-hidden and the section is labelled" do
      html = render_card(result(:stalled, :confirmations_stopped))
      tree = parse(html)

      assert [section] = Floki.find(tree, "section")
      assert Floki.attribute(section, "aria-labelledby") == ["operator-health-absence-title"]
      assert [_] = Floki.find(tree, "h2#operator-health-absence-title")
      assert heading(html) =~ "Delivery reports have slowed or stopped"

      for icon <- Floki.find(tree, "span.hero-exclamation-triangle, [class*=hero-]") do
        assert Floki.attribute(icon, "aria-hidden") == ["true"]
      end
    end

    test "no success look for any verdict other than confirmed_flowing" do
      for verdict <- DeliveryAbsence.verdicts() -- [:confirmed_flowing],
          reason <- Map.fetch!(DeliveryAbsence.verdict_reasons(), verdict) do
        html = render_card(result(verdict, reason))
        refute html =~ "text-success"
        refute html =~ "hero-check-circle"
      end
    end

    test "numbers come from evidence, the window and the defaults" do
      silent =
        render_card(
          result(:silent, :zero_days_exceed_envelope, %{zero_days_now: 9, envelope_days: 3})
        )

      assert silent =~ "sent nothing for 9 days"
      assert silent =~ "usual gap is under 3 days"

      no_zero = render_card(result(:silent, :zero_days_exceed_envelope, %{envelope_days: 3}))
      refute no_zero =~ "sent nothing"
      assert no_zero =~ "usual gap is under 3 days"

      bare = render_card(result(:silent, :zero_days_exceed_envelope, %{}))
      assert heading(bare) =~ "No email sent for longer than usual"

      stalled =
        render_card(result(:stalled, :confirmations_stopped, %{}, %{stall_recent_hours: 48}))

      assert stalled =~ "in the last 48 hours"

      unconfirmable =
        render_card(
          result(:unconfirmable, :no_delivered_in_horizon, %{}, %{proof_horizon_hours: 240})
        )

      assert unconfirmable =~ "in the last 10 days"

      defaults = DeliveryAbsence.verdict_defaults()

      for {reason, key} <- [
            below_dispatch_floor: :min_dispatches,
            below_active_days_floor: :min_active_days,
            history_too_short: :min_history_days
          ] do
        from_window = render_card(result(:insufficient_data, reason, %{}, %{key => 99}))
        assert from_window =~ "at least 99" or from_window =~ "least 99"

        fallback = render_card(result(:insufficient_data, reason, %{}, %{}))
        assert fallback =~ Integer.to_string(Map.fetch!(defaults, key))
      end

      quiet =
        render_card(result(:quiet, :no_recent_dispatch, %{}, %{unconfirmed_after_hours: 36}))

      assert quiet =~ "last 36 hours"
    end

    test "unknown verdicts, reasons and missing data render the fallback without raising" do
      for absence <- [
            result(:mystery, :other),
            result(:stalled, :mystery),
            %{verdict: :quiet, reason: :no_recent_dispatch, evidence: nil, window: nil},
            %{verdict: :silent, evidence: nil},
            %{}
          ] do
        html = render_card(absence)
        assert heading(html) != ""
      end

      assert heading(render_card(result(:mystery, :other))) =~ "Can't tell if emails are arriving"
    end

    test "copy avoids banned words" do
      for verdict <- DeliveryAbsence.verdicts(),
          reason <- Map.fetch!(DeliveryAbsence.verdict_reasons(), verdict) do
        html = render_card(result(verdict, reason, %{zero_days_now: 9, envelope_days: 3}))
        plain = html |> parse() |> Floki.text()

        refute plain =~
                 ~r/dispatched|unconfirmable|orphan|oops|whoops|uh oh|something went wrong/i
      end
    end
  end

  describe "links" do
    @awaiting %{kind: :awaiting_report, path: "/ops/mail?absence=awaiting_report", count: 5}
    @queued %{kind: :not_handed_off, path: "/ops/mail?absence=not_handed_off", count: 4}

    test "the awaiting-report link renders only for stalled and unconfirmable" do
      for verdict <- DeliveryAbsence.verdicts() do
        reason = verdict |> then(&Map.fetch!(DeliveryAbsence.verdict_reasons(), &1)) |> hd()
        html = render_card(result(verdict, reason), [@awaiting])
        shown = html =~ "operator-health-absence-link-awaiting-report"

        assert shown == verdict in [:stalled, :unconfirmable]
      end

      html = render_card(result(:stalled, :confirmations_stopped), [@awaiting])
      assert html =~ "View emails with no delivery report"
      assert html =~ "min-h-11"
      assert html =~ "mg-focus-ring"
    end

    test "the queued link renders for every verdict except loading" do
      for verdict <- DeliveryAbsence.verdicts() do
        reason = verdict |> then(&Map.fetch!(DeliveryAbsence.verdict_reasons(), &1)) |> hd()
        html = render_card(result(verdict, reason), [@queued])

        assert html =~ "4 emails are still queued and were not handed to your provider."
        assert html =~ "operator-health-absence-link-queued"
        assert html =~ "View queued emails"
      end

      for loading <- [nil, :loading] do
        refute render_card(loading, [@queued]) =~ "View queued emails"
      end

      assert render_card(flowing(), [%{@queued | count: 1}]) =~
               "1 email is still queued and was not handed to your provider."
    end

    test "ineligible counts and unknown kinds render nothing" do
      stalled = result(:stalled, :confirmations_stopped)

      for count <- [0, nil, -1, "3", 2.0] do
        html = render_card(stalled, [%{@awaiting | count: count}, %{@queued | count: count}])
        refute html =~ "operator-health-absence-link"
      end

      refute render_card(stalled, [%{kind: :other, path: "/x", count: 3}]) =~ "href"
    end
  end

  describe "gate matrix" do
    test "No issues found only for confirmed_flowing with a known-zero queued count" do
      queued_values = [
        @queued_none,
        nil,
        %{count: 2, lookback_hours: 720},
        %{count: "0"},
        %{count: -1},
        0
      ]

      absences =
        [nil, :loading, :mystery, %{verdict: :mystery}] ++
          for verdict <- DeliveryAbsence.verdicts(),
              reason <- Map.fetch!(DeliveryAbsence.verdict_reasons(), verdict),
              do: result(verdict, reason)

      for absence <- absences, queued <- queued_values do
        html = render_overview(absence: absence, absence_queued: queued)
        earned? = match?(%{verdict: :confirmed_flowing}, absence) and queued == @queued_none

        assert html =~ "No issues found" == earned?

        unless earned? do
          status = status_text(html)

          for pattern <- [
                ~r/no issues/i,
                ~r/no problems/i,
                ~r/all clear/i,
                ~r/\bhealthy\b/i,
                ~r/\bsafe\b/i
              ] do
            refute status =~ pattern
          end
        end
      end
    end
  end
end
