defmodule Storybook.Areas.DeliveryAbsence do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.HealthOverview
  alias MailglassDemo.AbsenceScenarios

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>The Delivery reports card says whether delivery reports are arriving for an " <>
          "Account, in words, and links to the emails behind a finding.</p>"
    }
  end

  def container, do: :iframe

  def variations do
    for id <- AbsenceScenarios.ids() do
      scenario = AbsenceScenarios.scenario(id)

      %Variation{
        id: id,
        description: scenario.heading,
        note: scenario.note,
        template: frame(scenario),
        attributes: assigns_for(scenario)
      }
    end
  end

  defp assigns_for(%{id: id, mode: :card}), do: AbsenceScenarios.card_assigns(id)
  defp assigns_for(%{id: id, mode: :overview}), do: AbsenceScenarios.overview_assigns(id)

  # The theme owner and test hooks sit around the component, outside the code listing.
  # The frame is one phone wide, because the card is read on a phone first.
  defp frame(%{id: id, mode: mode}) do
    """
    <div data-theme-owner="delivery-absence-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 600px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="delivery-absence-story" data-scenario-id="#{id}" data-state="#{mode}" style="max-width: 375px" class="mx-auto w-full space-y-md pb-md">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(%{issues: _issues} = assigns) do
    ~H"""
    <div data-testid="operator-overview-health" class="grid gap-md">
      <HealthOverview.overview
        issues={@issues}
        activity={@activity}
        states={@states}
        deliveries_path={@deliveries_path}
        inbound_path={@inbound_path}
        window_copy={@window_copy}
        window_description={@window_description}
        observed_at={@observed_at}
        absence={@absence}
        absence_queued={@absence_queued}
        absence_links={@absence_links}
      />
    </div>
    """
  end

  def render_case(assigns) do
    ~H"""
    <div data-testid="operator-overview-health" class="grid gap-md">
      <HealthOverview.absence_card absence={@absence} links={@links} />
    </div>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
