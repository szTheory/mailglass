defmodule Storybook.Primitives.ThemePicker do
  @moduledoc false
  # Three-choice theme picker (System/Light/Dark). Theme-sensitive (selected
  # segment paints the Glass accent). Static selection examples only: these do
  # not resolve or follow the operating-system preference. Template-level
  # data-theme bridge per PROJECT D-08. Covers selection + disabled states.
  use PhoenixStorybook.Story, :component

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header: "<p>The control for choosing the System, Light or Dark appearance.</p>"
    }
  end

  def function, do: &MailglassAdmin.Components.theme_picker/1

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
        id: :system_selected_light,
        description: "System selected, light",
        note: "System, which follows your device setting, is the chosen option.",
        attributes: %{selected: :system, name: "storybook_theme_system_selected_light"}
      },
      %Variation{
        id: :system_selected_dark,
        description: "System selected, dark",
        note: "The same choice in the dark theme.",
        template: @dark_template,
        attributes: %{selected: :system, name: "storybook_theme_system_selected_dark"}
      },
      %Variation{
        id: :light_selected,
        description: "Light selected",
        note: "The light appearance is chosen.",
        attributes: %{selected: :light, name: "storybook_theme_light_selected"}
      },
      %Variation{
        id: :dark_selected,
        description: "Dark selected",
        note: "The dark appearance is chosen.",
        template: @dark_template,
        attributes: %{selected: :dark, name: "storybook_theme_dark_selected"}
      },
      %Variation{
        id: :disabled,
        description: "Unavailable",
        note: "No choice can be made.",
        attributes: %{
          selected: :system,
          disabled: true,
          name: "storybook_theme_disabled"
        }
      }
    ]
  end
end
