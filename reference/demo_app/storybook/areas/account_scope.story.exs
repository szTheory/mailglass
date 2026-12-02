defmodule Storybook.Areas.AccountScope do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.Shell
  alias MailglassAdmin.SurfaceNav
  alias MailglassDemo.QuickViewScenarios

  # Each state's heading, and the one line shown under it.
  @states %{
    none:
      {"No Account yet",
       "There is no Account for this person to read, so the sidebar says so instead of " <>
         "offering a picker."},
    one:
      {"One Account",
       "With only one Account there is nothing to choose, so the sidebar simply names it."},
    many:
      {"Several Accounts",
       "The sidebar names the current Account; select it to open the list and switch."},
    long_label:
      {"A long Account name",
       "The name wraps onto more lines, so you can read all of it before you switch."}
  }

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header:
        "<p>The sidebar shows whose mail you are looking at in Health, Activity and Inbound, " <>
          "and lets you switch when there is more than one Account.</p>"
    }
  end

  def container, do: :iframe

  def variations do
    for id <- [:none, :one, :many, :long_label] do
      {heading, note} = Map.fetch!(@states, id)
      scenario = QuickViewScenarios.account_scope(id)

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
    <div data-theme-owner="account-scope-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 440px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <main data-testid="account-scope-story" data-scenario-id="#{scenario_id}" data-state="#{state}">
        <.psb-variation psb-code-hidden/>
      </main>
    </div>
    """
  end

  def render_case(assigns) do
    ~H"""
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
    """
  end

  def function, do: &__MODULE__.render_case/1
end
