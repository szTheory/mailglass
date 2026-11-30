defmodule Storybook.Areas.InboundEvidence do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Inbound.DetailHeader
  alias MailglassAdmin.Inbound.EvidenceCard
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="inbound-evidence-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px" class="mg-admin-root bg-base-100 p-md text-base-content">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [
          :normal_contacts,
          :long_local_part,
          :unicode,
          :spoofed_display_name,
          :many_recipients,
          :missing_headers,
          :unparseable,
          :evidence_unknown,
          :evidence_empty_revealed,
          :evidence_large_revealed,
          :evidence_denied
        ] do
      %Variation{id: id, attributes: QuickViewScenarios.inbound_evidence(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    <main
      data-testid="inbound-evidence-story"
      data-scenario-id={@scenario_id}
      data-state={@state}
      class="mx-auto max-w-6xl space-y-md px-md pb-md"
    >
      <header class="space-y-xs">
        <p class="text-label font-bold text-secondary">Retained production composition</p>
        <h1 class="text-display font-bold text-base-content">Inbound contacts and raw source</h1>
        <p class="max-w-prose text-body text-secondary">{@role_job}</p>
        <p class="text-label text-secondary">
          Static rendering only. Reveal is not connected to authorization.
        </p>
      </header>

      <DetailHeader.detail_header detail={@detail} account_labels={@account_labels} />
      <EvidenceCard.evidence_card
        evidence={@evidence}
        reveal_state={@reveal_state}
        received_at={@received_at}
      />
    </main>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
