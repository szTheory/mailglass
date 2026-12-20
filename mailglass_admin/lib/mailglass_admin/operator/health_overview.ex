defmodule MailglassAdmin.Operator.HealthOverview do
  @moduledoc false
  use Phoenix.Component

  alias MailglassAdmin.Components
  alias Mailglass.Operator.DeliveryAbsence

  attr(:issues, :list, required: true)
  attr(:activity, :map, required: true)
  attr(:states, :map, required: true)
  attr(:deliveries_path, :string, required: true)
  attr(:inbound_path, :string, required: true)
  attr(:window_copy, :string, required: true)
  attr(:window_description, :string, required: true)
  attr(:observed_at, :any, required: true)
  attr(:absence, :any, default: nil)
  attr(:absence_queued, :any, default: nil)
  attr(:absence_links, :list, default: [])

  def overview(assigns) do
    complete? = Enum.all?(assigns.states, fn {_, state} -> state.status == :ready end)
    active? = Enum.any?(assigns.activity, fn {_, value} -> value && value.total > 0 end)

    {title, icon, color, detail} =
      cond do
        assigns.issues != [] ->
          {"Needs attention", "hero-exclamation-triangle", "text-warning",
           if(complete?, do: nil, else: "Some checks couldn't be updated. Refresh to try again.")}

        not complete? ->
          {"Health check incomplete", "hero-exclamation-triangle", "text-warning",
           "Refresh to try again."}

        not active? ->
          {"No mail activity in this period", "hero-minus-circle", "text-secondary", nil}

        absence_flowing?(assigns.absence) and queued_none?(assigns.absence_queued) ->
          {"No issues found", "hero-check-circle", "text-success",
           "No recorded problems in this period."}

        true ->
          {"No failed emails recorded", "hero-minus-circle", "text-secondary",
           withheld_detail(assigns.absence, assigns.absence_queued)}
      end

    assigns = assign(assigns, title: title, icon: icon, color: color, detail: detail)

    ~H"""
    <div data-testid="operator-health-layout" class="operator-health-layout">
      <div data-testid="operator-health-column" class="operator-health-column">
        <.observation
          window_copy={@window_copy}
          window_description={@window_description}
          observed_at={@observed_at}
        />
        <.absence_card absence={@absence} links={@absence_links} />
        <section data-testid="operator-health-status" class="mt-md min-w-0">
          <.verdict title={@title} icon={@icon} color={@color} detail={@detail} />
          <.issue_list issues={@issues} />
          <.notices states={@states} />
        </section>
        <.activity
          activity={@activity}
          states={@states}
          deliveries_path={@deliveries_path}
          inbound_path={@inbound_path}
        />
      </div>
    </div>
    """
  end

  defp absence_flowing?(%{verdict: :confirmed_flowing}), do: true
  defp absence_flowing?(_absence), do: false

  defp queued_none?(%{count: 0}), do: true
  defp queued_none?(_queued), do: false

  defp withheld_detail(absence, _queued) when absence in [nil, :loading],
    do: "Delivery reports are still being checked."

  defp withheld_detail(%{verdict: :confirmed_flowing}, %{count: n}) when is_integer(n) and n > 0,
    do:
      "Some emails are still queued and were not handed to your provider. See Delivery reports above."

  defp withheld_detail(%{verdict: :confirmed_flowing}, _queued),
    do: "The check for queued emails has not finished."

  defp withheld_detail(_absence, _queued),
    do: "That is not a confirmation that emails are arriving. See Delivery reports above."

  attr(:absence, :any, default: nil)
  attr(:links, :list, default: [])

  def absence_card(assigns) do
    loading? = assigns.absence in [nil, :loading]
    absence = if is_map(assigns.absence), do: assigns.absence, else: %{}

    copy =
      if loading? do
        %{
          icon: "hero-arrow-path",
          color: "text-secondary",
          heading: "Checking delivery reports",
          body: nil,
          next: nil
        }
      else
        absence_copy(
          Map.get(absence, :verdict),
          Map.get(absence, :reason),
          Map.get(absence, :evidence),
          Map.get(absence, :window)
        )
      end

    assigns =
      assign(assigns,
        loading?: loading?,
        copy: copy,
        verdict_word: if(loading?, do: "loading", else: verdict_word(absence)),
        verdict: Map.get(absence, :verdict),
        shown_links: eligible_links(assigns.links, Map.get(absence, :verdict), loading?)
      )

    ~H"""
    <section
      data-testid="operator-health-absence"
      aria-labelledby="operator-health-absence-title"
      aria-busy={if @loading?, do: "true"}
      class="mt-md min-w-0"
    >
      <p class="text-label text-secondary">Delivery reports</p>
      <div class="mt-xs flex items-start gap-sm">
        <Components.icon name={@copy.icon} class={["mt-xs h-5 w-5 shrink-0", @copy.color]} />
        <div class="min-w-0">
          <h2
            id="operator-health-absence-title"
            data-absence-verdict={@verdict_word}
            class="text-heading font-bold text-base-content"
          >
            {@copy.heading}
          </h2>
          <p :if={@copy.body} class="mt-xs max-w-prose text-body text-secondary">{@copy.body}</p>
          <p :if={@copy.next} class="mt-xs max-w-prose text-body text-secondary">{@copy.next}</p>
          <div :for={link <- @shown_links} class="mt-xs flex min-w-0 flex-col items-start">
            <p :if={link.kind == :not_handed_off} class="max-w-prose text-body text-secondary">
              {queued_sentence(link.count)}
            </p>
            <.link
              patch={link.path}
              data-testid={link_testid(link.kind)}
              class="mg-focus-ring inline-flex min-h-11 min-w-0 items-center rounded-field text-body text-base-content underline decoration-base-300 underline-offset-4 hover:decoration-current"
            >
              {link_text(link.kind)}
            </.link>
          </div>
        </div>
      </div>
    </section>
    """
  end

  # The card enforces eligibility itself, so a caller cannot show a link where
  # none belongs. An awaiting-report link needs a stalled or unconfirmable
  # verdict; a queued link needs any loaded verdict. Both need a positive count.
  defp eligible_links(links, verdict, loading?) when is_list(links) do
    Enum.filter(links, &eligible_link?(&1, verdict, loading?))
  end

  defp eligible_links(_links, _verdict, _loading?), do: []

  defp eligible_link?(%{kind: :awaiting_report, count: n, path: path}, verdict, false)
       when is_integer(n) and n > 0 and is_binary(path),
       do: verdict in [:stalled, :unconfirmable]

  defp eligible_link?(%{kind: :not_handed_off, count: n, path: path}, _verdict, false)
       when is_integer(n) and n > 0 and is_binary(path),
       do: true

  defp eligible_link?(_link, _verdict, _loading?), do: false

  defp link_testid(:awaiting_report), do: "operator-health-absence-link-awaiting-report"
  defp link_testid(:not_handed_off), do: "operator-health-absence-link-queued"

  defp link_text(:awaiting_report), do: "View emails with no delivery report"
  defp link_text(:not_handed_off), do: "View queued emails"

  defp queued_sentence(1), do: "1 email is still queued and was not handed to your provider."

  defp queued_sentence(count),
    do: "#{count} emails are still queued and were not handed to your provider."

  defp verdict_word(%{verdict: verdict}) when is_atom(verdict), do: Atom.to_string(verdict)
  defp verdict_word(_absence), do: "unknown"

  defp defaults_for(window) when is_map(window),
    do: Map.merge(DeliveryAbsence.verdict_defaults(), window)

  defp defaults_for(_window), do: DeliveryAbsence.verdict_defaults()

  defp card(icon, color, heading, body, next),
    do: %{icon: icon, color: color, heading: heading, body: body, next: next}

  defp silent_clause(n, lead, tail) when is_integer(n), do: lead <> Integer.to_string(n) <> tail
  defp silent_clause(_n, _lead, _tail), do: nil

  defp absence_copy(:insufficient_data, reason, _evidence, window) do
    t = defaults_for(window)

    body =
      case reason do
        :below_dispatch_floor ->
          "mailglass needs at least #{t.min_dispatches} sent emails to judge this Account."

        :below_active_days_floor ->
          "mailglass needs email sent on at least #{t.min_active_days} different days to judge this Account."

        :history_too_short ->
          "mailglass needs at least #{t.min_history_days} days of history to judge this Account."

        _other ->
          "mailglass needs more sent email to judge this Account."
      end

    card(
      "hero-information-circle",
      "text-secondary",
      "Not enough history yet",
      body,
      "Check back after more email has gone out."
    )
  end

  defp absence_copy(:quiet, reason, _evidence, window) do
    t = defaults_for(window)

    body =
      case reason do
        :no_recent_dispatch ->
          "No emails were sent in the last #{t.unconfirmed_after_hours} hours."

        :no_recent_confirmation ->
          "Recent emails have no delivery report yet."

        :too_few_unconfirmed_to_judge ->
          "A few emails are waiting on a delivery report, too few to call a problem."

        _other ->
          "There is too little recent activity to judge."
      end

    card(
      "hero-minus-circle",
      "text-secondary",
      "Nothing to judge right now",
      body,
      "This is not a confirmation that emails are arriving. Check again after more email has gone out."
    )
  end

  defp absence_copy(:stalled, reason, _evidence, window) do
    t = defaults_for(window)

    body =
      case reason do
        :confirmations_stopped ->
          "Delivery reports were arriving, but none has arrived in the last #{t.stall_recent_hours} hours."

        _other ->
          "Many emails sent more than #{t.unconfirmed_after_hours} hours ago have no delivery report."
      end

    card(
      "hero-exclamation-triangle",
      "text-warning",
      "Delivery reports have slowed or stopped",
      body,
      "Open the emails still waiting, then check that your provider sends delivered events to mailglass."
    )
  end

  defp absence_copy(:silent, _reason, evidence, _window) do
    evidence = if is_map(evidence), do: evidence, else: %{}

    body =
      [
        silent_clause(
          Map.get(evidence, :zero_days_now),
          "This Account has sent nothing for ",
          " days."
        ),
        silent_clause(Map.get(evidence, :envelope_days), "Its usual gap is under ", " days.")
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")

    card(
      "hero-exclamation-triangle",
      "text-warning",
      "No email sent for longer than usual",
      body,
      "Check that your app is still sending for this Account."
    )
  end

  defp absence_copy(:unconfirmable, _reason, _evidence, window) do
    t = defaults_for(window)
    days = div(t.proof_horizon_hours, 24)

    card(
      "hero-question-mark-circle",
      "text-secondary",
      "Can't tell if emails are arriving",
      "mailglass has seen no delivery report from your provider in the last #{days} days, so it can't tell. The emails were sent.",
      "Check that your provider sends delivered events to mailglass."
    )
  end

  defp absence_copy(:unavailable, _reason, _evidence, _window) do
    card(
      "hero-question-mark-circle",
      "text-secondary",
      "Can't check right now",
      "The check didn't finish. That says nothing about whether emails are arriving.",
      "Refresh health to try again."
    )
  end

  defp absence_copy(:confirmed_flowing, _reason, _evidence, _window) do
    card(
      "hero-check-circle",
      "text-success",
      "Delivery reports are arriving",
      "Recent emails were sent and the receiving servers are reporting them delivered.",
      nil
    )
  end

  defp absence_copy(_verdict, _reason, _evidence, _window) do
    card(
      "hero-question-mark-circle",
      "text-secondary",
      "Can't tell if emails are arriving",
      "mailglass can't tell from the latest check.",
      "Check that your provider sends delivered events to mailglass."
    )
  end

  attr(:title, :string, required: true)
  attr(:icon, :string, required: true)
  attr(:color, :string, required: true)
  attr(:detail, :string, default: nil)

  def verdict(assigns) do
    ~H"""
    <div class="flex items-start gap-sm">
      <Components.icon name={@icon} class={["mt-xs h-5 w-5 shrink-0", @color]} />
      <div class="min-w-0">
        <h2 class="text-heading font-bold text-base-content">{@title}</h2>
        <p :if={@detail} class="mt-xs max-w-prose text-body text-secondary">{@detail}</p>
      </div>
    </div>
    """
  end

  attr(:issues, :list, required: true)

  def issue_list(assigns) do
    ~H"""
    <ul :if={@issues != []} class="mt-md divide-y divide-base-300 border-y border-base-300">
      <li :for={issue <- @issues} data-testid={issue.testid} class="flex min-w-0 items-center gap-sm">
        <p
          data-testid={issue.testid <> "-count"}
          class="min-w-10 shrink-0 text-right text-body font-bold tabular-nums text-base-content"
        >
          {issue.count}
        </p>
        <div class="flex min-w-0 flex-1 flex-wrap items-center gap-xs">
          <.link
            :if={issue.surface == :deliveries}
            patch={issue.path}
            data-testid={issue.testid <> "-link"}
            class="mg-focus-ring inline-flex min-h-11 min-w-0 items-center rounded-field text-body text-base-content underline decoration-base-300 underline-offset-4 hover:decoration-current"
          >
            {issue.label}
          </.link>
          <.link
            :if={issue.surface == :inbound}
            navigate={issue.path}
            data-testid={issue.testid <> "-link"}
            class="mg-focus-ring inline-flex min-h-11 min-w-0 items-center rounded-field text-body text-base-content underline decoration-base-300 underline-offset-4 hover:decoration-current"
          >
            {issue.label}
          </.link>
          <Components.field_help
            id={issue.testid <> "-help"}
            label={issue.label}
            text={issue.help}
          />
          <span :if={issue.stale?} class="text-label text-secondary">Not refreshed</span>
        </div>
      </li>
    </ul>
    """
  end

  attr(:states, :map, required: true)

  def notices(assigns) do
    ~H"""
    <p
      :for={{panel, state} <- @states}
      :if={state.status != :ready}
      data-testid={"operator-health-#{state.status}-#{panel}"}
      class="mt-sm text-body text-secondary"
    >
      <%= if state.status == :stale do %>
        {notice_copy(:stale, panel)} <Components.timestamp at={state.checked_at} />.
      <% else %>
        {notice_copy(:unavailable, panel)}
      <% end %>
    </p>
    """
  end

  attr(:activity, :map, required: true)
  attr(:states, :map, required: true)
  attr(:deliveries_path, :string, required: true)
  attr(:inbound_path, :string, required: true)

  def activity(assigns) do
    ~H"""
    <section
      class="mt-lg min-w-0 border-t border-base-300 pt-md"
      data-testid="operator-health-activity"
      aria-labelledby="operator-health-activity-title"
    >
      <h2 id="operator-health-activity-title" class="text-label font-bold text-secondary">
        Recent activity
      </h2>
      <div class="mt-sm flex flex-col gap-sm @[30rem]:flex-row @[30rem]:gap-xl">
        <div>
          <div class="flex items-center gap-xs text-label text-secondary">
            <span>Outbound</span>
            <Components.field_help
              id="operator-health-outbound-activity-help"
              label="outbound activity"
              text="Emails with a recorded event in this period, including pending and failed emails. Activity alone does not confirm successful delivery."
            />
          </div>
          <.link
            patch={@deliveries_path}
            data-testid="operator-health-outbound-activity"
            class="mg-focus-ring inline-flex min-h-11 items-center gap-xs rounded-field text-body text-base-content underline decoration-base-300 underline-offset-4 hover:decoration-current"
          >
            <span :if={@activity.deliveries} class="font-bold tabular-nums">
              {@activity.deliveries.total}
            </span>
            <span>
              {if @activity.deliveries,
                do:
                  if(@activity.deliveries.total == 1,
                    do: "email updated",
                    else: "emails updated"
                  ),
                else: "Outbound activity unavailable"}
            </span>
          </.link>
        </div>
        <div :if={Map.has_key?(@states, :inbound_activity)}>
          <div class="flex items-center gap-xs text-label text-secondary">
            <span>Inbound</span>
            <Components.field_help
              id="operator-health-inbound-activity-help"
              label="inbound activity"
              text="Messages received in this period, across all mailbox outcomes."
            />
          </div>
          <.link
            navigate={@inbound_path}
            data-testid="operator-health-inbound-activity"
            class="mg-focus-ring inline-flex min-h-11 items-center gap-xs rounded-field text-body text-base-content underline decoration-base-300 underline-offset-4 hover:decoration-current"
          >
            <span :if={@activity.inbound} class="font-bold tabular-nums">
              {@activity.inbound.total}
            </span>
            <span>
              {if @activity.inbound,
                do:
                  if(@activity.inbound.total == 1,
                    do: "message received",
                    else: "messages received"
                  ),
                else: "Inbound activity unavailable"}
            </span>
          </.link>
        </div>
      </div>
    </section>
    """
  end

  attr(:window_copy, :string, required: true)
  attr(:window_description, :string, required: true)
  attr(:observed_at, :any, required: true)

  def observation(assigns) do
    ~H"""
    <div
      data-testid="operator-health-observation"
      role="group"
      aria-label="Health check period and freshness"
      class="flex flex-wrap items-center gap-x-sm gap-y-xs text-label text-secondary"
    >
      <div class="inline-flex items-center gap-xs">
        <p data-testid="operator-health-window">{@window_copy}</p>
        <Components.field_help
          id="operator-health-window-help"
          label="observation period"
          text={@window_description}
        />
      </div>
      <div class="inline-flex flex-wrap items-center gap-x-sm gap-y-xs">
        <p data-testid="operator-health-last-checked">
          Last checked <Components.timestamp at={@observed_at} />
        </p>
        <button
          id="operator-health-refresh"
          type="button"
          phx-click="retry_health"
          class="btn btn-ghost min-h-11"
        >
          <Components.icon name="hero-arrow-path" class="h-4 w-4" />
          <span class="grid">
            <span class="[grid-area:1/1] [.phx-click-loading_&]:invisible">Refresh health</span>
            <span class="invisible [grid-area:1/1] [.phx-click-loading_&]:visible">
              Refreshing…
            </span>
          </span>
        </button>
      </div>
    </div>
    """
  end

  # Closed clause set (status x panel). No notice is built by interpolating a
  # panel name into free text, so every sentence is reviewed as a whole.
  # A stale notice returns the lead-in only; the timestamp and the closing
  # period follow it in the template.
  defp notice_copy(:stale, :failed_ingest),
    do: "Webhook processing wasn't refreshed. Showing results from"

  defp notice_copy(:stale, :orphan_backlog),
    do: "Provider reports that match no email weren't refreshed. Showing results from"

  defp notice_copy(:stale, :delivery_activity),
    do: "Outbound activity and delivery results weren't refreshed. Showing results from"

  defp notice_copy(:stale, :inbound_activity),
    do: "Inbound activity and processing results weren't refreshed. Showing results from"

  defp notice_copy(:unavailable, :failed_ingest), do: "Webhook processing couldn't be loaded."

  defp notice_copy(:unavailable, :orphan_backlog),
    do: "Provider reports that match no email couldn't be loaded."

  defp notice_copy(:unavailable, :delivery_activity),
    do: "Outbound activity and delivery results couldn't be loaded."

  defp notice_copy(:unavailable, :inbound_activity),
    do: "Inbound activity and processing results couldn't be loaded."
end
