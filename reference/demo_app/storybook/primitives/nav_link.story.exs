defmodule Storybook.Primitives.NavLink do
  @moduledoc false
  # Desktop operator navigation link. Theme-sensitive (active state paints the
  # Glass accent + base-content), so every variation is wrapped at the TEMPLATE
  # level with data-theme on a .mg-admin-root root (PROJECT D-08). Light is the
  # default story template; dark variations override `template:` with the dark
  # root. Mirrors the gallery's nav_link state enumeration (structural.spec.js).
  use PhoenixStorybook.Story, :component

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header: "<p>A sidebar link to one section of the admin.</p>"
    }
  end

  def function, do: &MailglassAdmin.Components.nav_link/1

  # Default (light) wrapper. `data-theme="mailglass-light"` is set here, not via a
  # CSS class alias. The bg-base-100 + p-md give the sandboxed primitive its
  # surface so contrast reads true.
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
        attributes: %{label: "Activity", icon: "hero-paper-airplane", href: "#", active: true}
      },
      %Variation{
        id: :active_dark,
        description: "Current section, dark",
        note: "The same mark in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Activity", icon: "hero-paper-airplane", href: "#", active: true}
      },
      %Variation{
        id: :inactive_light,
        description: "Another section, light",
        note: "A section you can move to.",
        attributes: %{label: "Inbound", icon: "hero-inbox", href: "#", active: false}
      },
      %Variation{
        id: :inactive_dark,
        description: "Another section, dark",
        note: "The same link in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Inbound", icon: "hero-inbox", href: "#", active: false}
      },
      %Variation{
        id: :disabled,
        description: "Unavailable section",
        note: "The link stays visible but cannot be followed.",
        attributes: %{label: "Inbound", icon: "hero-inbox", href: "#", disabled: true}
      }
    ]
  end
end
