defmodule Storybook.Areas.AccountScope do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.Shell
  alias MailglassAdmin.SurfaceNav
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe

  def template do
    """
    <div data-theme-owner="account-scope-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px" class="mg-admin-root bg-base-100 p-md text-base-content">
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- [:none, :one, :many, :long_label] do
      %Variation{id: id, attributes: QuickViewScenarios.account_scope(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    <main
      data-testid="account-scope-story"
      data-scenario-id={@scenario_id}
      data-state={@state}
      class="mx-auto max-w-6xl space-y-md px-md pb-md"
    >
      <header class="space-y-xs">
        <p class="text-label font-bold text-secondary">Retained production composition</p>
        <h1 class="text-display font-bold text-base-content">Account scope</h1>
        <p class="max-w-prose text-body text-secondary">{@role_job}</p>
        <p class="text-label text-secondary">
          Static rendering only. Choosing an Account is not connected to a route.
        </p>
      </header>

      <div class="w-full max-w-[15rem]" data-testid="account-scope-sidebar">
        <SurfaceNav.nav
          active={@active}
          scope={:account}
          layout={@layout}
          preview_path={@preview_path}
          overview_path={@overview_path}
          deliveries_path={@deliveries_path}
          inbound_path={@inbound_path}
          inbound_available?={@inbound_available?}
        >
          <:scope_header>
            <Shell.account_context
              layout={@layout}
              selected_tenant_id={@selected_tenant_id}
              tenant_options={@tenant_options}
              tenant_state={@tenant_state}
              account_labels={@account_labels}
              page_uri={@page_uri}
            />
          </:scope_header>
        </SurfaceNav.nav>
      </div>
    </main>
    """
  end

  def function, do: &__MODULE__.render_case/1
end
