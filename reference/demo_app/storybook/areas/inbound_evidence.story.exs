defmodule Storybook.Areas.InboundEvidence do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Inbound.DetailHeader
  alias MailglassAdmin.Inbound.EvidenceCard
  alias MailglassDemo.QuickViewScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    normal_contacts:
      {"Sender and recipients",
       "Names and addresses are listed in full, with the address the email was delivered " <>
         "to shown separately."},
    long_local_part:
      {"A very long address", "The sender's whole address stays readable and can be copied."},
    unicode:
      {"Non-English names and addresses",
       "A Japanese sender address and an accented recipient name appear exactly as they " <>
         "arrived."},
    spoofed_display_name:
      {"A sender name that poses as another address",
       "The name claims one address while the email came from another, so both are shown " <>
         "with a warning."},
    many_recipients:
      {"Many recipients", "Five recipients show first, and the other two sit behind Show 2 more."},
    missing_headers:
      {"No sender or recipients recorded",
       "The email has no From, To or delivery address, and the screen says so for each."},
    unparseable:
      {"A sender that is not an address",
       "The From value is marked as unparseable and kept as written."},
    evidence_unknown:
      {"No raw source stored",
       "Size and header count read as unavailable rather than zero, and there is nothing " <>
         "to reveal."},
    evidence_empty_revealed:
      {"An empty provider payload",
       "The source is revealed and the provider sent nothing, which the screen states " <>
         "outright."},
    evidence_large_revealed:
      {"A long raw source, revealed",
       "The whole message sits in its own box, with its size and a button to hide it " <>
         "again."},
    evidence_denied:
      {"Not allowed to reveal",
       "You asked to see the raw source without permission, so none of it is shown."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>An inbound email shows who sent it, who it reached and which mailbox took it, " <>
          "and keeps the raw provider source hidden until you reveal it.</p>"
    }
  end

  def container, do: :iframe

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
      {heading, note} = Map.fetch!(@states, id)
      scenario = QuickViewScenarios.inbound_evidence(id)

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
    <div data-theme-owner="inbound-evidence-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="inbound-evidence-story" data-scenario-id="#{scenario_id}" data-state="#{state}" class="mx-auto w-full max-w-6xl space-y-md px-md pb-md">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(assigns) do
    ~H"""
    <DetailHeader.detail_header detail={@detail} account_labels={@account_labels} />
    <EvidenceCard.evidence_card
      evidence={@evidence}
      reveal_state={@reveal_state}
      received_at={@received_at}
    />
    """
  end

  def function, do: &__MODULE__.render_case/1
end
