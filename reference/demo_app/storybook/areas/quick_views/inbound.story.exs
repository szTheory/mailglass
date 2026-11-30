defmodule Storybook.Areas.QuickViews.Inbound do
  @moduledoc false
  # Keep the production overlay in an isolated document so its fixed panel
  # covers the full Storybook example viewport.
  use PhoenixStorybook.Story, :component

  # Each state's heading, and the one line shown under it.
  @states %{
    northstar_normal:
      {"A message in the middle of the list",
       "The support mailbox accepted it, and you can step either way or review a replay."},
    northstar_first: {"The first result", "The previous arrow is switched off."},
    northstar_last: {"The last result", "The next arrow is switched off."},
    fjordline_single_unicode:
      {"The only result",
       "A Danish subject appears as it arrived, and both arrows are switched off."},
    selected_unavailable:
      {"The message could not be loaded",
       "Inbound data is unavailable, so Quick view says so and suggests trying again."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>Quick view opens over the Inbound list with one received email's outcome, " <>
          "mailbox and record ID.</p>"
    }
  end

  def function, do: &MailglassAdmin.Inbound.QuickView.quick_view/1
  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="quick-view-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 600px" class="mg-admin-root bg-base-100 text-base-content p-md">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [
          :northstar_normal,
          :northstar_first,
          :northstar_last,
          :fjordline_single_unicode,
          :selected_unavailable
        ] do
      {heading, note} = Map.fetch!(@states, id)

      %Variation{
        id: id,
        description: heading,
        note: note,
        attributes: MailglassDemo.QuickViewScenarios.inbound(id)
      }
    end
  end
end
