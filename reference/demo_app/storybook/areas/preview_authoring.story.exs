defmodule Storybook.Areas.PreviewAuthoring do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Preview.{AssignsForm, Sidebar}
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="preview-authoring-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px" class="mg-admin-root bg-base-100 p-md text-base-content">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [:typed_values, :no_editable, :field_error, :long_unicode, :duplicate_label] do
      %Variation{id: id, attributes: QuickViewScenarios.preview_authoring(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    <main
      data-testid="preview-authoring-story"
      data-scenario-id={@scenario_id}
      data-state={@state}
      class="mx-auto max-w-3xl space-y-md px-md pb-md"
    >
      <header class="space-y-xs">
        <p class="text-label font-bold text-secondary">Retained production composition</p>
        <h1 class="text-display font-bold text-base-content">Preview authoring</h1>
        <p class="max-w-prose text-body text-secondary">{@role_job}</p>
        <p class="text-label text-secondary">
          Static rendering only. Editing, Restore defaults and navigation are proven by the connected tests.
        </p>
      </header>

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
    </main>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
