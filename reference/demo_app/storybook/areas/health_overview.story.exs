defmodule Storybook.Areas.HealthOverview do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.HealthOverview
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="health-overview-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px" class="mg-admin-root bg-base-100 p-md text-base-content">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [:northstar_normal, :helios_empty, :stale, :unavailable, :fjordline_long_unicode] do
      %Variation{id: id, attributes: QuickViewScenarios.health_overview(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    <main
      data-testid="health-overview-story"
      data-scenario-id={@scenario_id}
      data-state={@state}
      class="mx-auto max-w-6xl space-y-md px-md pb-md"
    >
      <header class="space-y-xs">
        <p class="text-label font-bold text-secondary">Retained production composition</p>
        <h1 class="text-display font-bold text-base-content">Health</h1>
        <p class="max-w-prose text-body text-secondary">{@role_job}</p>
        <p class="text-label text-secondary">
          Static rendering only. Links and Refresh are not connected to an Account.
        </p>
      </header>

      <div data-testid="operator-overview-health" class="grid gap-md">
        <HealthOverview.overview
          issues={@issues}
          activity={@activity}
          states={@states}
          deliveries_path={@deliveries_path}
          inbound_path={@inbound_path}
          window_copy={@window_copy}
          window_description={@window_description}
          observed_at={@observed_at}
        />
      </div>
    </main>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
