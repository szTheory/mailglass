defmodule Storybook.Areas.PreviewChrome do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.SurfaceNav
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="preview-chrome-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px" class="mg-admin-root bg-base-100 p-md text-base-content">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [:valid_return, :direct_entry] do
      %Variation{id: id, attributes: QuickViewScenarios.preview_chrome(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    <main
      data-testid="preview-chrome-story"
      data-scenario-id={@scenario_id}
      data-state={@state}
      class="mx-auto max-w-6xl space-y-md px-md pb-md"
    >
      <header class="space-y-xs">
        <p class="text-label font-bold text-secondary">Retained production composition</p>
        <h1 class="text-display font-bold text-base-content">Preview chrome</h1>
        <p class="max-w-prose text-body text-secondary">{@role_job}</p>
        <p class="text-label text-secondary">
          Static rendering only. The real return route is proven by the connected tests.
        </p>
      </header>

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
    </main>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
