defmodule Storybook.Areas.HealthOverview do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.HealthOverview
  alias MailglassDemo.QuickViewScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    northstar_normal:
      {"Nothing needs attention",
       "There was recent mail and no recorded problem, so Health says it found no " <>
         "issues."},
    helios_empty:
      {"A quiet Account",
       "With no mail in the period, Health says there was no activity instead of calling " <>
         "it healthy."},
    stale:
      {"One check could not be refreshed",
       "That row keeps its earlier count, is marked as not refreshed, and says when it " <>
         "was last read."},
    unavailable:
      {"Some checks could not be loaded",
       "Health calls the check incomplete instead of giving an all-clear."},
    fjordline_long_unicode:
      {"Every problem at once",
       "All eight kinds of problem appear with large counts and still read as one " <>
         "column."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>Health shows what needs attention for an Account and how much mail moved in " <>
          "the period.</p>"
    }
  end

  def container, do: :iframe

  def variations do
    for id <- [:northstar_normal, :helios_empty, :stale, :unavailable, :fjordline_long_unicode] do
      {heading, note} = Map.fetch!(@states, id)
      scenario = QuickViewScenarios.health_overview(id)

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
    <div data-theme-owner="health-overview-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 600px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="health-overview-story" data-scenario-id="#{scenario_id}" data-state="#{state}" class="mx-auto w-full max-w-6xl space-y-md px-md pb-md">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(assigns) do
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
        absence_links={[]}
      />
    </div>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
