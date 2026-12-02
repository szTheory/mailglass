defmodule Storybook.Areas.DeliveryInvestigation do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.ReplayAction
  alias MailglassAdmin.Operator.ReplayModal
  alias MailglassAdmin.Operator.SuppressionCard
  alias MailglassDemo.QuickViewScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    northstar_complete:
      {"Reviewing a replay",
       "The email was delivered, the address has a complaint suppression, and the one " <>
         "stored report is waiting for you to confirm."},
    fjordline_long_unicode:
      {"A long mailer name and long ids",
       "The mailer name and provider ids wrap, so you can read exactly which request you " <>
         "are about to replay."},
    suppression_stale:
      {"The suppression result may be out of date",
       "Refreshing failed, so the last record found stays on screen and is marked as " <>
         "stale."},
    suppression_unavailable:
      {"Suppression and replay could not be loaded",
       "Neither record loaded, so the screen says so and offers a retry for each."},
    unknown_expiry:
      {"No expiry date on record",
       "The suppression has no recorded expiry, and the screen does not call it " <>
         "permanent."},
    replay_ambiguous:
      {"Two reports to choose from",
       "Two stored reports match this email, so you pick one yourself; neither is " <>
         "preselected."},
    replay_unavailable:
      {"Nothing to replay",
       "No stored report is linked to this email, so the review explains why and offers " <>
         "no confirm button."},
    replay_denied:
      {"Replay not allowed",
       "Your account lacks permission to replay, so the review says who to ask."},
    replay_failed:
      {"Replay did not complete",
       "The replay failed, and you have to review it again before another try."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>Full detail shows what happened to one email, any suppression on its address, " <>
          "and whether the provider's report can be replayed.</p>"
    }
  end

  def container, do: :iframe

  def variations do
    for id <- [
          :northstar_complete,
          :fjordline_long_unicode,
          :suppression_stale,
          :suppression_unavailable,
          :unknown_expiry,
          :replay_ambiguous,
          :replay_unavailable,
          :replay_denied,
          :replay_failed
        ] do
      {heading, note} = Map.fetch!(@states, id)
      scenario = QuickViewScenarios.delivery_investigation(id)

      %Variation{
        id: id,
        description: heading,
        note: note,
        template: frame(scenario),
        attributes: QuickViewScenarios.component_assigns(scenario)
      }
    end
  end

  # The theme owner and test hooks sit around the component, outside the code listing.
  defp frame(%{scenario_id: scenario_id, state: state}) do
    """
    <div data-theme-owner="delivery-investigation-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="delivery-investigation-story" data-scenario-id="#{scenario_id}" data-state="#{state}" class="mx-auto w-full max-w-6xl space-y-md px-md pb-md">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(assigns) do
    ~H"""
    <DetailHeader.detail_header delivery={@delivery} account_labels={@account_labels} />
    <SuppressionCard.suppression_card
      suppression_state={@suppression_state}
      read_state={@suppression_read_state}
    />
    <ReplayAction.replay_action replay_targets={@replay_targets} />
    <ReplayModal.replay_modal
      open?={@modal_open?}
      delivery={@delivery}
      replay_targets={@replay_targets}
      selected_target_id={@selected_target_id}
      review_id={@review_id}
      account_label={MailglassAdmin.Operator.Accounts.label(@delivery.tenant_id, @account_labels)}
      feedback={@feedback}
      pending?={@pending?}
      consumed?={@consumed?}
    />
    """
  end

  def function, do: &__MODULE__.render_case/1
end
