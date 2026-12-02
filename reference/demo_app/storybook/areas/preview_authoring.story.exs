defmodule Storybook.Areas.PreviewAuthoring do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Preview.{AssignsForm, Sidebar}
  alias MailglassDemo.QuickViewScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    typed_values:
      {"Editing sample values",
       "Text, numbers, checkboxes and dates can be edited; the other values are " <>
         "read-only."},
    no_editable:
      {"Nothing to edit", "Every value here is read-only, so the form says where to change them."},
    field_error:
      {"A value that is not a whole number",
       "Seats needs a whole number, so 2.5 stays in the field with the reason under it."},
    long_unicode:
      {"A long scenario name",
       "A readable name comes first, with the exact function name wrapping underneath."},
    duplicate_label:
      {"Names that look alike",
       "Two scenarios would read the same, so the open menu shows their exact names, " <>
         "grouped by full Mailable name."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>Preview lets you pick one of your emails and change the sample values it is " <>
          "rendered with.</p>"
    }
  end

  def container, do: :iframe

  def variations do
    for id <- [:typed_values, :no_editable, :field_error, :long_unicode, :duplicate_label] do
      {heading, note} = Map.fetch!(@states, id)
      scenario = QuickViewScenarios.preview_authoring(id)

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
    <div data-theme-owner="preview-authoring-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="preview-authoring-story" data-scenario-id="#{scenario_id}" data-state="#{state}" class="mx-auto w-full max-w-3xl space-y-md px-md pb-md">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(assigns) do
    ~H"""
    <div data-testid="preview-authoring-menu" style={if @menu.open, do: "min-height: 30rem"}>
      <Sidebar.menu
        mailables={@menu.mailables}
        current_mailable={@menu.current_mailable}
        current_scenario={@menu.current_scenario}
        device_width={@menu.device_width}
        mount_path={@menu.mount_path}
        open={@menu.open}
      />
    </div>

    <AssignsForm.assigns_form
      scenario_assigns={@form.scenario_assigns}
      draft_assigns={@form.draft_assigns}
      field_errors={@form.field_errors}
    />
    """
  end

  def function, do: &__MODULE__.render_case/1
end
