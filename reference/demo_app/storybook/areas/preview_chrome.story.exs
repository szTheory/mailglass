defmodule Storybook.Areas.PreviewChrome do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.SurfaceNav
  alias MailglassDemo.QuickViewScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    valid_return: {"Opened from Activity", "A Back to Activity link takes you to where you were."},
    direct_entry: {"Opened directly", "There is no screen to go back to, so there is no back link."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>Preview is not tied to an Account, and its sidebar can take you back to the " <>
          "screen you came from.</p>"
    }
  end

  def container, do: :iframe

  def variations do
    for id <- [:valid_return, :direct_entry] do
      {heading, note} = Map.fetch!(@states, id)
      scenario = QuickViewScenarios.preview_chrome(id)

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
    <div data-theme-owner="preview-chrome-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 360px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="preview-chrome-story" data-scenario-id="#{scenario_id}" data-state="#{state}" class="mx-auto w-full max-w-6xl space-y-md px-md pb-md">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(assigns) do
    ~H"""
    <div class="w-full max-w-[15rem]" data-testid="preview-chrome-sidebar">
      <SurfaceNav.nav
        active={@active}
        scope={:preview}
        layout={@layout}
        preview_path={@preview_path}
        overview_path={@overview_path}
        deliveries_path={@deliveries_path}
        inbound_path={@inbound_path}
        inbound_available?={@inbound_available?}
        return_href={@return_href}
        return_label={@return_label}
      />
    </div>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
