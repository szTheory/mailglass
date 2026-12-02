defmodule Storybook.Areas.QuickViews.Delivery do
  @moduledoc false
  # Retain the real operator quick-view implementation in Storybook. The iframe
  # gives the fixed overlay its own document so it can cover the story viewport.
  use PhoenixStorybook.Story, :component

  # Each state's heading, and the one line shown under it.
  @states %{
    northstar_normal:
      {"A bounced email in the middle of the list",
       "No reason was recorded, so Quick view says that and suggests what to check."},
    northstar_first:
      {"The first result", "There is no earlier email, so you can only step forward."},
    northstar_last: {"The last result", "There is no later email, so you can only step back."},
    fjordline_single_unicode:
      {"The only result", "This email was delivered, and there is nothing to step to either way."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>Quick view opens over the Activity list with one email's status, why it ended " <>
          "that way and what to do next.</p>"
    }
  end

  def function, do: &MailglassAdmin.Operator.QuickView.quick_view/1
  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="quick-view-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 600px" class="mg-admin-root bg-base-100 text-base-content p-md">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [:northstar_normal, :northstar_first, :northstar_last, :fjordline_single_unicode] do
      {heading, note} = Map.fetch!(@states, id)

      %Variation{
        id: id,
        description: heading,
        note: note,
        attributes: MailglassDemo.QuickViewScenarios.delivery(id)
      }
    end
  end
end
