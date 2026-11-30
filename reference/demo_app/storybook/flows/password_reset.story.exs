defmodule Storybook.Flows.PasswordReset do
  @moduledoc false
  use PhoenixStorybook.Story, :component

  alias MailglassDemo.PasswordResetScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    search_results:
      {"Search results",
       "Search for their email address to find the delivery, and see at a glance whether " <>
         "anything needs attention."},
    quick_view_failed:
      {"A quick look at the record",
       "Select the row to open Quick view without leaving the list. It confirms the " <>
         "failure; the reason is in Full detail."},
    detail_typo_bounce:
      {"Why it failed",
       "Choose Open full detail to read the cause and the next step, with the event " <>
         "timeline and suppression check."},
    detail_sent_no_report:
      {"Sent, but nothing says it arrived",
       "Handed to the provider, with no delivery report recorded."},
    detail_nil_reason_bounce:
      {"Bounced without a reason", "The email failed, and no reason was recorded."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>A customer says their password reset never arrived, " <>
          "so you ask for their email address.</p>"
    }
  end

  def container, do: :iframe

  # One column: beside the source listing, the page centres a short state far down
  # an empty frame and shows every state at phone width.
  def layout, do: :one_column

  # Storybook's header picker themes this wrapper, so the flow needs no control of its
  # own. The sandbox centres its content, so the wrapper takes the full width;
  # otherwise a narrow state or an overlay collapses it.
  def template do
    """
    <div data-theme-owner="password-reset-story" style="min-height: 900px; width: 100%" class="mg-admin-root bg-base-100 text-base-content">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- PasswordResetScenarios.variation_ids() do
      {heading, note} = Map.fetch!(@states, id)

      %Variation{
        id: id,
        description: heading,
        note: note,
        attributes: PasswordResetScenarios.flow(id)
      }
    end
  end

  def render_screen(assigns), do: PasswordResetScenarios.screen(assigns)

  def function, do: &__MODULE__.render_screen/1
end
