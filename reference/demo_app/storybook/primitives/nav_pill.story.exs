defmodule Storybook.Primitives.NavPill do
  @moduledoc false
  # Compact operator navigation pill. Theme-sensitive (active pill paints the
  # Glass accent). Template-level data-theme bridge per PROJECT D-08.
  use PhoenixStorybook.Story, :component

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>The compact form of a section link, used where there is no room for the " <>
          "sidebar.</p>"
    }
  end

  def function, do: &MailglassAdmin.Components.nav_pill/1

  def template do
    """
    <div data-theme="mailglass-light" class="mg-admin-root bg-base-100 text-base-content p-md">
      <.psb-variation/>
    </div>
    """
  end

  @dark_template """
  <div data-theme="mailglass-dark" class="mg-admin-root bg-base-100 text-base-content p-md">
    <.psb-variation/>
  </div>
  """

  def variations do
    [
      %Variation{
        id: :active_light,
        description: "Current section, light",
        note: "The section you are on is marked.",
        attributes: %{label: "Overview", href: "#", active: true}
      },
      %Variation{
        id: :active_dark,
        description: "Current section, dark",
        note: "The same mark in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Overview", href: "#", active: true}
      },
      %Variation{
        id: :inactive_light,
        description: "Another section, light",
        note: "A section you can move to.",
        attributes: %{label: "Activity", href: "#", active: false}
      },
      %Variation{
        id: :inactive_dark,
        description: "Another section, dark",
        note: "The same pill in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Activity", href: "#", active: false}
      },
      %Variation{
        id: :disabled,
        description: "Unavailable section",
        note: "The pill stays visible but cannot be followed.",
        attributes: %{label: "Inbound", href: "#", disabled: true}
      },
      %Variation{
        id: :long_label,
        description: "A long section name",
        note: "A long name stays on one pill.",
        attributes: %{label: "Inbound mail without a matching mailbox", href: "#", active: false}
      }
    ]
  end
end
