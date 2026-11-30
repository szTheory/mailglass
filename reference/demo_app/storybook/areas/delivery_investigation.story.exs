defmodule Storybook.Areas.DeliveryInvestigation do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.ReplayAction
  alias MailglassAdmin.Operator.ReplayModal
  alias MailglassAdmin.Operator.SuppressionCard
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="delivery-investigation-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px" class="mg-admin-root bg-base-100 p-md text-base-content">
      <.psb-variation/>
    </div>
    """
  end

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
      %Variation{id: id, attributes: QuickViewScenarios.delivery_investigation(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    <main
      data-testid="delivery-investigation-story"
      data-scenario-id={@scenario_id}
      data-state={@state}
      class="mx-auto max-w-6xl space-y-md px-md pb-md"
    >
      <header class="space-y-xs">
        <p class="text-label font-bold text-secondary">Retained production composition</p>
        <h1 class="text-display font-bold text-base-content">Delivery investigation</h1>
        <p class="max-w-prose text-body text-secondary">{@role_job}</p>
        <p class="text-label text-secondary">Static rendering only. Refresh and replay actions are not connected to commands.</p>
      </header>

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
    </main>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
