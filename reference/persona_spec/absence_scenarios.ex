defmodule MailglassDemo.AbsenceScenarios do
  @moduledoc false
  # One source for every delivery-absence Storybook state. The story generates
  # its variations from `ids/0`, and a test compares `verdict_ids/0` with the
  # core verdict list, so a verdict cannot ship without a state. The copy the
  # card renders belongs to the card; only the heading and note for Storybook's
  # own slots live here.

  # The admin test build compiles this shared fixture source with the boundary
  # compiler enabled. Classify it as test support there, while keeping the demo
  # build independent of the boundary compiler.
  if Code.ensure_loaded?(Boundary) do
    use Boundary, top_level?: true, check: [in: false, out: false]
  end

  alias MailglassDemo.QuickViewScenarios

  @verdict_ids [
    :confirmed_flowing,
    :quiet,
    :stalled,
    :silent,
    :unconfirmable,
    :insufficient_data,
    :unavailable
  ]

  @ids @verdict_ids ++ [:loading, :whole_screen_unconfirmable, :whole_screen_stalled_long_unicode]

  @tenant "northstar-outfitters"
  @as_of ~U[2026-11-24 12:00:00Z]
  @window %{
    baseline_days: 60,
    proof_horizon_hours: 720,
    stall_lookback_hours: 168,
    stall_recent_hours: 72,
    unconfirmed_after_hours: 24,
    deferred_after_hours: 72
  }

  @doc "The seven verdict ids, as a literal list."
  def verdict_ids, do: @verdict_ids

  @doc "Every story state: the verdicts, the loading state, then the two whole screens."
  def ids, do: @ids

  @doc "Returns `%{id, heading, note, mode, absence, links}` for a state id."
  def scenario(id) when id in @ids do
    {heading, note} = copy(id)

    %{
      id: id,
      heading: heading,
      note: note,
      mode: mode(id),
      absence: absence(id),
      links: links(id)
    }
  end

  def scenario(id), do: raise(ArgumentError, "unknown delivery absence scenario #{inspect(id)}")

  @doc "The assigns `HealthOverview.absence_card/1` accepts, for a card-mode state."
  def card_assigns(id) do
    case scenario(id) do
      %{mode: :card, absence: absence, links: links} ->
        %{absence: absence, links: links}

      _overview ->
        raise ArgumentError, "#{inspect(id)} is a whole screen; use overview_assigns/1"
    end
  end

  @doc "The assigns `HealthOverview.overview/1` accepts, for a whole-screen state."
  def overview_assigns(id) do
    case scenario(id) do
      %{mode: :overview, absence: absence, links: links} ->
        id
        |> base_screen()
        |> QuickViewScenarios.health_overview()
        |> QuickViewScenarios.component_assigns()
        |> Map.merge(%{
          absence: absence,
          absence_queued: %{count: 0, lookback_hours: 720},
          absence_links: links
        })

      _card ->
        raise ArgumentError, "#{inspect(id)} is a card; use card_assigns/1"
    end
  end

  defp base_screen(:whole_screen_unconfirmable), do: :northstar_normal
  defp base_screen(:whole_screen_stalled_long_unicode), do: :fjordline_long_unicode

  defp mode(id) when id in [:whole_screen_unconfirmable, :whole_screen_stalled_long_unicode],
    do: :overview

  defp mode(_id), do: :card

  defp copy(:confirmed_flowing),
    do:
      {"Delivery reports are arriving",
       "Recent emails were sent and delivery reports are coming back, so the card says so and offers no link."}

  defp copy(:quiet),
    do:
      {"Nothing to judge, with three emails still queued",
       "No email went out in the last 24 hours, so the card makes no claim about delivery reports. The queued emails get their own sentence and link."}

  defp copy(:stalled),
    do:
      {"Delivery reports have slowed or stopped",
       "The Account sends every day, but no delivery report has come in for 72 hours, so the card links to the 38 emails still waiting."}

  defp copy(:silent),
    do:
      {"No email sent for longer than usual",
       "The Account has sent nothing for 4 days when its usual gap is under 2, so the card says so and offers no link because there is nothing to list."}

  defp copy(:unconfirmable),
    do:
      {"Delivery reports cannot be confirmed",
       "No delivery report has come in for 30 days, so the card says it can't tell and links to the 38 emails with no report."}

  defp copy(:insufficient_data),
    do:
      {"A new Account with little history",
       "Only 6 emails have been sent, below the 10 needed, so the card says how many it needs and offers no link."}

  defp copy(:unavailable),
    do:
      {"The check did not finish",
       "The read failed, so the card says it can't check right now and that this says nothing about whether emails are arriving."}

  defp copy(:loading),
    do:
      {"The check is still running",
       "While the check runs the card says it is checking and shows no result."}

  defp copy(:whole_screen_unconfirmable),
    do:
      {"Health without an all-clear",
       "The card says delivery reports cannot be confirmed and replaces the all-clear: the status reads \"No failed emails recorded\" and no issue list is shown."}

  defp copy(:whole_screen_stalled_long_unicode),
    do:
      {"A stalled card above every other problem",
       "The stalled card sits above the issue list, so the eight problems with large counts never push the delivery-report finding out of the screen."}

  defp absence(:loading), do: nil

  defp absence(:confirmed_flowing),
    do:
      result(:confirmed_flowing, :confirmations_current, %{
        baseline_dispatches: 412,
        active_days: 52,
        history_days: 60,
        confirmed_horizon: 405,
        confirmed_recent: 61
      })

  defp absence(:quiet),
    do:
      result(:quiet, :no_recent_dispatch, %{
        baseline_dispatches: 412,
        active_days: 52,
        history_days: 60,
        dispatched_short: 0,
        unconfirmed: 0
      })

  defp absence(id) when id in [:stalled, :whole_screen_stalled_long_unicode],
    do:
      result(:stalled, :confirmations_stopped, %{
        baseline_dispatches: 412,
        active_days: 52,
        history_days: 60,
        dispatched_short: 96,
        unconfirmed: 38,
        judged: 96,
        confirmed_horizon: 311,
        confirmed_recent: 0
      })

  defp absence(:silent),
    do:
      result(:silent, :zero_days_exceed_envelope, %{
        baseline_dispatches: 412,
        active_days: 52,
        history_days: 60,
        last_dispatch_day: ~D[2026-11-20],
        zero_days_now: 4,
        envelope_days: 2
      })

  defp absence(id) when id in [:unconfirmable, :whole_screen_unconfirmable],
    do:
      result(:unconfirmable, :no_delivered_in_horizon, %{
        baseline_dispatches: 412,
        active_days: 52,
        history_days: 60,
        dispatched_long: 412,
        unconfirmed: 38,
        confirmed_horizon: 0
      })

  defp absence(:insufficient_data),
    do:
      result(:insufficient_data, :below_dispatch_floor, %{
        baseline_dispatches: 6,
        active_days: 2,
        history_days: 9
      })

  defp absence(:unavailable), do: result(:unavailable, :read_failed, %{failed_read: :dispatch})

  defp result(verdict, reason, evidence) do
    %{verdict: verdict, reason: reason, evidence: evidence, as_of: @as_of, window: @window}
  end

  defp links(:quiet), do: [queued_link(3)]
  defp links(:stalled), do: [awaiting_link(38)]
  defp links(:unconfirmable), do: [awaiting_link(38)]
  defp links(:whole_screen_unconfirmable), do: [awaiting_link(38)]
  defp links(:whole_screen_stalled_long_unicode), do: [awaiting_link(38)]
  defp links(_id), do: []

  defp awaiting_link(count) do
    %{
      kind: :awaiting_report,
      count: count,
      path:
        "/ops/mail?absence=awaiting_report&tenant_id=#{@tenant}&view=deliveries&window_hours=168"
    }
  end

  defp queued_link(count) do
    %{
      kind: :not_handed_off,
      count: count,
      path:
        "/ops/mail?absence=not_handed_off&tenant_id=#{@tenant}&view=deliveries&window_hours=720"
    }
  end
end
