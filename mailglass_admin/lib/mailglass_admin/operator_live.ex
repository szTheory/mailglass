defmodule MailglassAdmin.OperatorLive do
  @moduledoc """
  Read-only operator dashboard for recent deliveries, timeline history,
  and suppression visibility.

  The screen keeps filter and selection state in URL params so refresh,
  back/forward navigation, and copied links preserve the current
  operator context. All data access stays behind the core operator read
  model modules.
  """

  use Phoenix.LiveView

  alias Mailglass.Operator.{
    DeliveryAbsence,
    Deliveries,
    ReplayHistory,
    ReplayTargets,
    SupportSummary,
    Suppressions
  }

  alias Mailglass.Webhook.Replay
  alias Mailglass.Operator.Timeline, as: OperatorTimelineData
  alias MailglassAdmin.Components

  alias MailglassAdmin.Operator.{
    Accounts,
    DeliveriesList,
    DetailHeader,
    DestructiveAction,
    FilterCommit,
    FiltersForm,
    HealthOverview,
    QuickView,
    RepairState,
    ReplayAction,
    ReplayModal,
    ResultsStatus,
    SupportCards,
    SuppressionCard
  }

  alias MailglassAdmin.Operator.Tenants, as: TenantSelector
  alias MailglassAdmin.StatusMap
  alias MailglassAdmin.Operator.Timeline, as: OperatorTimeline
  alias Phoenix.LiveView.JS

  @event_values Mailglass.Outbound.Delivery.__event_types__()
  @default_window_hours 168
  # A million hours is roughly 114 years, leaving DateTime and PostgreSQL
  # timestamp arithmetic comfortably inside their supported ranges.
  @max_window_hours 1_000_000
  @deliveries_per_page 20
  @event_filter_error "Latest recorded event was not applied. Choose a listed event."
  @absence_values [:awaiting_report, :not_handed_off]
  @absence_filter_error "Delivery report filter was not applied. Choose a listed filter."
  @window_filter_error "Time window was not applied. Choose a positive listed time window."
  @window_options [
    {"Last 24 hours", "24"},
    {"Last 7 days", "168"},
    {"Last 30 days", "720"}
  ]

  # Outer bound on each delivery-absence read, and how long a settled result is
  # reused when a delivery update refreshes the overview.
  @absence_timeout_ms 8_000
  @absence_reuse_ms 30_000
  @absence_unavailable %{
    verdict: :unavailable,
    reason: :read_failed,
    evidence: %{},
    as_of: nil,
    window: %{}
  }

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket), do: send(self(), :canonicalize_tenant)

    socket =
      socket
      |> assign_new(:operator_actor, fn -> nil end)
      |> assign_new(:operator_auth, fn -> %{status: :unknown, recent_auth?: false} end)
      |> assign_new(:operator_read_fault, fn -> nil end)
      |> assign_new(:absence_reader, fn -> &DeliveryAbsence.verdict/2 end)
      |> assign_new(:absence_queue_reader, fn -> &DeliveryAbsence.read_tenant/1 end)
      |> assign_new(:absence_timeout_ms, fn -> @absence_timeout_ms end)
      |> assign(:absence, nil)
      |> assign(:absence_queued, nil)
      |> assign(:absence_for, nil)
      |> assign(:absence_checked_at, nil)
      |> assign(:view, :overview)
      |> assign(:full_detail?, false)
      |> assign(:deliveries, [])
      |> assign(:deliveries_page_meta, empty_page_meta())
      |> assign(:deliveries_read_state, :ready)
      |> assign(:deliveries_loaded_for, nil)
      |> assign(:deliveries_loaded_at, nil)
      |> assign(:results_status_text, initial_results_status_text())
      |> assign(:pending_commit_kind, nil)
      |> assign(:last_commit_kind, nil)
      |> assign(:selected_delivery, nil)
      |> assign(:requested_delivery_id, nil)
      |> assign(:quick_view_focus_return_id, nil)
      |> assign(:timeline_events, [])
      |> assign(:timeline_state, :ready)
      |> assign(:selected_timeline_event, nil)
      |> assign(:suppression_state, nil)
      |> assign(:suppression_read_state, :ready)
      |> assign(:suppression_scope_key, nil)
      |> assign(:suppression_count, nil)
      |> assign(:support_summary, nil)
      |> assign(:support_state, default_support_state())
      |> assign(:support_exact_evidence, default_support_exact_evidence())
      |> assign(:health_panel_states, default_health_panel_states())
      |> assign(:health_observed_at, nil)
      |> assign(:health_window, nil)
      |> assign(:health_loaded_for, nil)
      |> assign(:health_activity, %{deliveries: nil, inbound: nil})
      |> assign(:detail_error, nil)
      |> assign(:replay_targets, nil)
      |> assign(:replay_history, [])
      |> assign(:replay_history_read_state, :ready)
      |> assign(:replay_command_feedback, nil)
      |> assign(:replay_dialog_feedback, nil)
      |> assign(:replay_modal_open?, false)
      |> assign(:replay_origin, nil)
      |> assign(:replay_focus_return_id, nil)
      |> assign(:replay_selected_target_id, nil)
      |> assign(:replay_target_changed?, false)
      |> assign(:replay_review_scope, nil)
      |> assign(:replay_review_snapshot, nil)
      |> assign(:replay_review_id, nil)
      |> assign(:replay_review_consumed?, false)
      |> assign(:replay_pending?, false)
      |> assign(:recent_auth_at, get_in(socket.assigns, [:operator_actor, :recent_auth_at]))
      |> assign(:base_path, "/operator")
      |> assign(:page_uri, "/operator")
      |> assign(:dark_chrome, false)
      |> assign(:theme_choice, :system)
      |> assign(:theme_cookie, theme_cookie_value(session))
      |> assign(:preview_path, navigation_path(session, :preview_path))
      |> assign(:account_labels, session_account_labels(session))
      |> assign(:tenant_options, [])
      |> assign(:tenant_state, :none)
      |> assign(:selected_tenant_id, nil)
      |> assign(:events_topic, nil)
      |> assign(:provider_options, [])
      |> assign(:event_values, @event_values)
      |> assign(:window_options, @window_options)
      |> assign(:filter_params, default_filter_params())
      |> assign(:filter_form, to_form(default_filter_params(), as: :filters))
      |> assign(:filter_errors, %{})
      |> assign(:filter_error_source, nil)
      |> assign(:filter_url_invalid, %{})
      |> assign(:page_title, "mailglass — Admin")

    {:ok, socket}
  end

  # The document title names the screen the h1 names, so a tab reads Activity on the
  # Activity screen (D-11). The overview keeps the product-level Admin title.
  defp sync_page_title(socket), do: assign(socket, :page_title, page_title(socket.assigns.view))

  defp page_title(:deliveries), do: "mailglass — Activity"
  defp page_title(_view), do: "mailglass — Admin"

  # Persisted theme cookie value, surfaced into the LiveView via the router's
  # operator session callback (`__operator_session__` → "admin_chrome_theme_cookie").
  # The shell resolves theme from this when the URL carries no explicit ?theme=.
  defp theme_cookie_value(session) when is_map(session),
    do: Map.get(session, "admin_chrome_theme_cookie")

  defp theme_cookie_value(_session), do: nil

  defp navigation_path(%{"navigation" => navigation}, key) when is_map(navigation) do
    blank_to_nil(Map.get(navigation, key) || Map.get(navigation, Atom.to_string(key)))
  end

  defp navigation_path(_session, _key), do: nil

  defp session_account_labels(session) when is_map(session),
    do: Accounts.normalize_labels(Map.get(session, "account_labels"))

  defp session_account_labels(_session), do: %{}

  @impl true
  def handle_params(params, uri, socket) do
    if redirect_path = MailglassAdmin.Theme.legacy_query_redirect_path(params, uri) do
      {:noreply, redirect(socket, to: redirect_path)}
    else
      {filter_params, filter_errors} = normalize_filter_params_with_errors(params)
      support_state = normalize_support_state(params)
      view = params["view"]
      delivery_id = blank_to_nil(params["delivery_id"])
      full? = params["full"] == "1" and not is_nil(delivery_id)

      tenant_options =
        TenantSelector.list_tenants(socket.assigns.operator_actor,
          account_labels: socket.assigns.account_labels
        )

      selected_tenant_id = blank_to_nil(filter_params["tenant_id"])
      theme_choice = MailglassAdmin.Operator.Shell.theme_choice(%{}, socket.assigns.theme_cookie)

      tenant_state =
        tenant_state(selected_tenant_id, tenant_options, Map.has_key?(params, "tenant_id"))

      provider_options = load_provider_options(filter_params)

      socket =
        socket
        |> settle_commit_kind()
        |> assign(:base_path, URI.parse(uri).path || "/operator")
        |> assign(:page_uri, uri)
        |> assign(:dark_chrome, theme_choice == :dark)
        |> assign(:theme_choice, theme_choice)
        |> assign(:filter_params, filter_params)
        |> assign(:filter_form, to_form(filter_draft_params(params, filter_params), as: :filters))
        |> assign(:filter_errors, filter_errors)
        |> assign(:filter_error_source, if(map_size(filter_errors) > 0, do: :url))
        |> assign(:filter_url_invalid, filter_errors)
        |> assign(:support_state, support_state)
        |> assign(:tenant_options, tenant_options)
        |> assign(:tenant_state, tenant_state)
        |> assign(:selected_tenant_id, selected_tenant_id)
        |> assign(:provider_options, provider_options)
        |> sync_event_subscription(selected_tenant_id, tenant_state)

      if connected?(socket) and tenant_state == :auto_select do
        send(self(), :canonicalize_tenant)
      end

      cond do
        tenant_state == :auto_select ->
          {:noreply, clear_surface_state(socket) |> close_replay_modal() |> sync_page_title()}

        tenant_state in [:select_required, :none] ->
          {:noreply, clear_surface_state(socket) |> close_replay_modal() |> sync_page_title()}

        view == "deliveries" or not is_nil(delivery_id) ->
          {:noreply,
           socket
           |> assign_delivery_state(
             filter_params,
             delivery_id,
             full?,
             support_focus?(support_state)
           )
           |> close_replay_modal()
           |> sync_page_title()}

        true ->
          {:noreply,
           socket
           |> assign_overview_state(filter_params)
           |> close_replay_modal()
           |> sync_page_title()}
      end
    end
  end

  @impl true
  def handle_info(:canonicalize_tenant, %{assigns: %{tenant_state: :auto_select}} = socket) do
    [tenant] = socket.assigns.tenant_options

    {:noreply,
     push_patch(socket,
       to: MailglassAdmin.Operator.Shell.tenant_switch_path(socket.assigns.page_uri, tenant.id),
       replace: true
     )}
  end

  def handle_info(:canonicalize_tenant, socket), do: {:noreply, socket}

  def handle_info(
        {:delivery_updated, _delivery_id, _event_type, metadata},
        %{assigns: %{selected_tenant_id: tenant_id}} = socket
      )
      when is_binary(tenant_id) and is_map(metadata) do
    if matching_tenant?(metadata, tenant_id) do
      {:noreply, refresh_visible_state(socket)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:delivery_updated, _delivery_id, _event_type, _metadata}, socket),
    do: {:noreply, socket}

  @impl true
  def handle_event("apply_filters", %{"filters" => filters}, socket) do
    commit_filters(socket, filters, :enter)
  end

  # phx-auto-recover: after a reconnect the browser resends the form it still holds. Treat
  # it as a commit that never adds history (D-11): valid and different restores the URL
  # with replace, invalid stays a draft, identical is a no-op.
  def handle_event("recover_filters", %{"filters" => filters}, socket) do
    commit_filters(socket, filters, :recover)
  end

  def handle_event("recover_filters", _params, socket), do: {:noreply, socket}

  def handle_event("set_theme", %{"theme" => theme}, socket) do
    {:noreply,
     redirect(socket,
       to: MailglassAdmin.Operator.Shell.set_theme_path(socket.assigns.page_uri, theme)
     )}
  end

  def handle_event("validate_filters", %{"filters" => filters} = params, socket) do
    commit_filters(socket, filters, FilterCommit.kind_for_target(params["_target"]))
  end

  def handle_event("select_delivery", %{"id" => delivery_id} = params, socket) do
    select_delivery(socket, delivery_id, params)
  end

  def handle_event("select_delivery", %{"delivery-id" => delivery_id} = params, socket) do
    select_delivery(socket, delivery_id, params)
  end

  # Keyboard mirror of the `‹ ›` buttons + Enter/Escape. Bound only while the Quick
  # view is open (see `keyboard?`), so it cannot hijack typing in the filters (which
  # are inert behind the scrim). Unknown keys are no-ops.
  def handle_event("detail_key", %{"key" => key}, socket) do
    case key do
      k when k in ["ArrowUp", "ArrowLeft", "k"] ->
        navigate_record(socket, "prev")

      k when k in ["ArrowDown", "ArrowRight", "j"] ->
        navigate_record(socket, "next")

      "Enter" ->
        case socket.assigns.selected_delivery do
          %{id: id} ->
            {:noreply,
             push_patch(socket,
               to:
                 detail_path(
                   socket.assigns.base_path,
                   socket.assigns.filter_params,
                   id,
                   socket.assigns.dark_chrome,
                   true
                 )
             )}

          _ ->
            {:noreply, socket}
        end

      "Escape" ->
        {:noreply,
         push_patch(socket,
           to:
             build_path_with_view(
               socket.assigns.base_path,
               socket.assigns.filter_params,
               socket.assigns.dark_chrome
             )
         )}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("clear_filters", _params, socket) do
    filter_params = %{
      "tenant_id" => socket.assigns.selected_tenant_id || "",
      "view" => "deliveries"
    }

    path = build_path(socket.assigns.base_path, filter_params, nil, socket.assigns.dark_chrome)

    # Clear with nothing applied changes nothing: no patch, no history entry. It still
    # resets a draft the operator typed but never committed.
    if same_location?(socket.assigns.page_uri, path) do
      {:noreply,
       socket
       |> assign(:filter_form, to_form(socket.assigns.filter_params, as: :filters))
       |> assign(:filter_errors, %{})
       |> assign(:filter_error_source, nil)}
    else
      {:noreply, push_commit(socket, path, :clear)}
    end
  end

  def handle_event("open_support_exemplar", params, socket) do
    support_state = support_state_from_event(params)

    delivery_id =
      blank_to_nil(params["delivery_id"]) ||
        get_in(socket.assigns, [Access.key(:selected_delivery), Access.key(:id)])

    # Support cards render in Full detail; keep the operator there when drilling into
    # an exemplar from a selected delivery (otherwise the drill-down would drop to the
    # Quick view, which does not show the cards).
    filter_params =
      if socket.assigns.full_detail? and not is_nil(delivery_id),
        do: Map.put(socket.assigns.filter_params, "full", "1"),
        else: socket.assigns.filter_params

    {:noreply,
     push_patch(socket,
       to:
         build_path(
           socket.assigns.base_path,
           filter_params,
           delivery_id,
           socket.assigns.dark_chrome,
           support_state
         )
     )}
  end

  def handle_event("open_replay", params, socket) do
    expected_origin = if socket.assigns.full_detail?, do: "full_detail", else: "quick_view"

    if Map.get(params, "origin", expected_origin) == expected_origin do
      replay_targets =
        load_replay_targets(
          socket.assigns.filter_params,
          socket.assigns.selected_delivery,
          socket.assigns[:operator_read_fault]
        )

      selected_target_id = default_replay_target_id(replay_targets)
      review_id = Ecto.UUID.generate()
      origin = if expected_origin == "full_detail", do: :full_detail, else: :quick_view

      focus_return_id =
        if origin == :full_detail,
          do: "replay-open-btn",
          else: "operator-quick-view-replay-open-btn"

      review_scope = replay_review_scope(socket.assigns.selected_delivery)

      {:noreply,
       socket
       |> assign(:replay_targets, replay_targets)
       |> assign(:replay_modal_open?, true)
       |> assign(:replay_origin, origin)
       |> assign(:replay_focus_return_id, focus_return_id)
       |> assign(:replay_command_feedback, nil)
       |> assign(:replay_dialog_feedback, nil)
       |> assign(:replay_selected_target_id, selected_target_id)
       |> assign(:replay_target_changed?, false)
       |> assign(:replay_review_scope, review_scope)
       |> assign(:replay_review_snapshot, replay_review_snapshot(socket, replay_targets))
       |> assign(:replay_review_id, review_id)
       |> assign(:replay_review_consumed?, false)
       |> assign(:replay_pending?, false)}
    else
      {:noreply, socket}
    end
  end

  def handle_event("close_replay", _params, socket) do
    {:noreply, close_replay_modal(socket)}
  end

  def handle_event("retry_deliveries", _params, socket) do
    {:noreply,
     assign_delivery_state(
       socket,
       socket.assigns.filter_params,
       selected_delivery_id(socket),
       socket.assigns.full_detail?,
       support_focus?(socket.assigns.support_state)
     )}
  end

  def handle_event("retry_details", _params, socket) do
    {:noreply,
     assign_delivery_state(
       socket,
       socket.assigns.filter_params,
       get_in(socket.assigns, [Access.key(:selected_delivery), Access.key(:id)]) ||
         socket.assigns[:requested_delivery_id],
       socket.assigns.full_detail?,
       support_focus?(socket.assigns.support_state)
     )}
  end

  def handle_event("retry_timeline", _params, socket) do
    {:noreply,
     assign_delivery_state(
       socket,
       socket.assigns.filter_params,
       get_in(socket.assigns, [Access.key(:selected_delivery), Access.key(:id)]) ||
         socket.assigns[:requested_delivery_id],
       socket.assigns.full_detail?,
       support_focus?(socket.assigns.support_state)
     )}
  end

  def handle_event("retry_replay_evidence", _params, socket) do
    case load_replay_history(
           socket.assigns.filter_params,
           socket.assigns.selected_delivery,
           socket.assigns[:operator_read_fault],
           socket.assigns.replay_history
         ) do
      {history, :ready} ->
        {:noreply,
         socket
         |> assign(:replay_history, history)
         |> assign(:replay_history_read_state, :ready)}

      {history, state} ->
        {:noreply,
         socket
         |> assign(:replay_history, history)
         |> assign(:replay_history_read_state, state)}
    end
  end

  def handle_event("retry_suppression", _params, socket) do
    suppression_scope =
      suppression_scope_key(socket.assigns.filter_params, socket.assigns.selected_delivery)

    case read_suppression(
           socket.assigns.filter_params,
           socket.assigns.selected_delivery,
           socket.assigns[:operator_read_fault]
         ) do
      {:ok, suppression} ->
        {:noreply,
         socket
         |> assign(:suppression_state, suppression)
         |> assign(:suppression_read_state, :ready)
         |> assign(:suppression_scope_key, suppression_scope)
         |> push_event("mailglass:suppression-refresh-complete", %{})}

      {:error, :unavailable} ->
        previous_suppression =
          if socket.assigns[:suppression_scope_key] == suppression_scope do
            socket.assigns[:suppression_state]
          end

        read_state =
          if has_suppression_facts?(previous_suppression), do: :stale, else: :unavailable

        {:noreply,
         socket
         |> assign(:suppression_state, previous_suppression)
         |> assign(:suppression_read_state, read_state)
         |> assign(:suppression_scope_key, suppression_scope)
         |> push_event("mailglass:suppression-refresh-complete", %{})}
    end
  end

  def handle_event("retry_health", _params, socket) do
    socket = assign_overview_state(socket, socket.assigns.filter_params)

    refreshed? =
      Enum.all?(socket.assigns.health_panel_states, fn {_panel, state} ->
        state.status == :ready
      end)

    message =
      if refreshed?,
        do: "Email health refreshed.",
        else: "Some health checks couldn't be refreshed. Showing the last results retrieved."

    {:noreply, push_event(socket, "mailglass:toast", %{message: message, error: !refreshed?})}
  end

  def handle_event("choose_replay_target", %{"webhook_event_id" => webhook_event_id}, socket) do
    socket = select_frozen_replay_target(socket, webhook_event_id)

    socket =
      if socket.assigns.replay_review_consumed?,
        do: socket,
        else: assign(socket, :replay_dialog_feedback, nil)

    {:noreply, socket}
  end

  def handle_event(
        "choose_replay_target",
        %{"replay" => %{"webhook_event_id" => webhook_event_id}},
        socket
      ) do
    handle_event("choose_replay_target", %{"webhook_event_id" => webhook_event_id}, socket)
  end

  def handle_event(
        "review_replay_again",
        _params,
        %{
          assigns: %{
            replay_modal_open?: true,
            replay_review_scope: %{tenant_id: tenant_id, delivery_id: delivery_id}
          }
        } = socket
      ) do
    if replay_review_scope_matches?(socket) do
      refresh_replay_review(socket, tenant_id, delivery_id)
    else
      {:noreply, replay_dialog_failure(socket, :review_changed)}
    end
  end

  def handle_event("review_replay_again", _params, socket), do: {:noreply, socket}

  def handle_event(
        "confirm_replay",
        %{"review" => review_id},
        %{
          assigns: %{
            replay_modal_open?: true,
            replay_review_consumed?: false,
            replay_review_id: review_id
          }
        } = socket
      ) do
    socket =
      socket
      |> assign(:replay_review_consumed?, true)
      |> assign(:replay_pending?, true)
      |> assign(:replay_dialog_feedback, nil)
      |> assign(:replay_command_feedback, nil)

    with true <- replay_review_scope_matches?(socket),
         %{id: delivery_id, tenant_id: tenant_id} <-
           socket.assigns.selected_delivery || {:error, :no_selected_delivery},
         %{} = delivery <-
           read_confirmation_delivery(socket, tenant_id, delivery_id),
         {:ok, fresh_targets} <- read_confirmation_targets(socket, tenant_id, delivery_id),
         {:ok, target} <-
           resolve_reviewed_replay_target(
             socket.assigns.replay_review_snapshot,
             tenant_id,
             delivery_id,
             fresh_targets,
             socket.assigns.replay_selected_target_id
           ),
         {:ok, socket} <-
           DestructiveAction.authorize(
             socket,
             socket.assigns.operator_auth[:adapter],
             delivery,
             target
           ),
         {:ok, result} <-
           Replay.execute(%{
             tenant_id: tenant_id,
             delivery_id: delivery_id,
             webhook_event_id: target.webhook_event_id,
             actor: socket.assigns.operator_actor
           }) do
      feedback = RepairState.command_feedback(result)
      full_detail? = socket.assigns.replay_origin == :full_detail

      {:noreply,
       socket
       |> clear_flash()
       |> assign(:replay_command_feedback, feedback)
       |> assign_delivery_state(socket.assigns.filter_params, delivery_id, full_detail?, false)
       |> close_replay_modal()
       |> push_event("mailglass:toast", %{message: feedback, error: false})}
    else
      {:error, :no_selected_delivery} ->
        {:noreply, replay_dialog_failure(socket, :no_selected_delivery)}

      false ->
        {:noreply, replay_dialog_failure(socket, :review_changed)}

      {:error, :unavailable} ->
        {:noreply, replay_dialog_failure(socket, :read_unavailable)}

      {:error, :read_unavailable} ->
        {:noreply, replay_dialog_failure(socket, :read_unavailable)}

      {:error, :review_changed} ->
        {:noreply, replay_dialog_failure(socket, :review_changed)}

      {:error, :target_required} ->
        {:noreply, replay_dialog_failure(socket, :target_required)}

      {:error, {:auth, reason, message}} ->
        {:noreply, replay_dialog_failure(socket, {:authorization, reason, message})}

      {:error, _reason} ->
        {:noreply, replay_dialog_failure(socket, :command_failure)}
    end
  end

  def handle_event("confirm_replay", _params, %{assigns: %{selected_delivery: nil}} = socket) do
    {:noreply, replay_dialog_failure(socket, :no_selected_delivery)}
  end

  def handle_event("confirm_replay", _params, socket), do: {:noreply, socket}

  defp select_delivery(socket, delivery_id, params) do
    allowed_focus_ids = [
      "operator-delivery-desktop-#{delivery_id}",
      "operator-delivery-mobile-#{delivery_id}"
    ]

    requested_focus_id = params["focus_return_id"] || params["focus-return-id"]

    focus_return_id =
      if requested_focus_id in allowed_focus_ids,
        do: requested_focus_id,
        else: nil

    socket = assign(socket, :quick_view_focus_return_id, focus_return_id)

    {:noreply,
     push_patch(socket,
       to:
         build_path(
           socket.assigns.base_path,
           socket.assigns.filter_params,
           delivery_id,
           socket.assigns.dark_chrome
         )
     )}
  end

  @impl true
  def render(assigns) do
    paths =
      MailglassAdmin.Operator.Shell.surface_paths(
        assigns.base_path,
        :deliveries,
        assigns.dark_chrome,
        blank_to_nil(assigns.filter_params["tenant_id"])
      )

    assigns =
      assign(assigns,
        preview_path: assigns.preview_path,
        overview_path: paths.overview,
        deliveries_path: paths.deliveries,
        inbound_path: Map.get(assigns, :inbound_path, paths.inbound),
        inbound_available?: MailglassAdmin.Operator.Shell.inbound_available?()
      )

    ~H"""
    <MailglassAdmin.Operator.Shell.shell
      active={@view}
      preview_path={@preview_path}
      overview_path={@overview_path}
      deliveries_path={@deliveries_path}
      inbound_path={@inbound_path}
      inbound_available?={@inbound_available?}
      dark_chrome={@dark_chrome}
      theme_choice={@theme_choice}
      selected_tenant_id={@selected_tenant_id}
      tenant_options={@tenant_options}
      tenant_state={@tenant_state}
      account_labels={@account_labels}
      page_uri={@page_uri}
      title={if @view == :overview, do: "Email health", else: "Activity"}
      subtitle={page_subtitle(@view)}
      flash={@flash}
    >
      <%= if @tenant_state in [:select_required, :none] do %>
        <MailglassAdmin.Operator.Shell.tenant_selector
          state={@tenant_state}
          tenant_options={@tenant_options}
          current_uri={@page_uri}
        />
      <% else %>
        <%= if @view == :overview do %>
          <div data-testid="operator-overview" class="grid gap-lg">
            <%= if blank_to_nil(@filter_params["tenant_id"]) do %>
              <div data-testid="operator-overview-health" class="grid gap-md">
                <HealthOverview.overview
                  issues={
                    health_issues(
                      @support_summary,
                      @health_activity,
                      @health_panel_states,
                      @base_path,
                      @filter_params,
                      @dark_chrome,
                      @inbound_path
                    )
                  }
                  activity={@health_activity}
                  states={@health_panel_states}
                  deliveries_path={
                    build_path_with_view(@base_path, health_filters(@filter_params), @dark_chrome)
                  }
                  inbound_path={health_inbound_path(@inbound_path, @filter_params)}
                  window_copy={health_window_copy(@health_window)}
                  window_description={health_window_description(@health_window)}
                  observed_at={@health_observed_at}
                  absence={@absence}
                  absence_queued={@absence_queued}
                  absence_links={
                    absence_links(
                      @absence,
                      @absence_queued,
                      @base_path,
                      @filter_params,
                      @dark_chrome
                    )
                  }
                />
              </div>
            <% else %>
              <div
                data-testid="operator-overview-no-tenant"
                class="card bg-base-200 border border-base-300 rounded-box p-md flex flex-col gap-sm"
              >
                <div class="text-body font-bold text-base-content">Choose an Account</div>
                <div class="text-body text-secondary">
                  Select an Account to see its activity. mailglass keeps that account boundary
                  in the URL as <code class="mono">tenant_id</code> so refreshes and shared links stay
                  scoped.
                </div>
                <div>
                  <.link navigate={@deliveries_path} class="btn btn-primary btn-sm min-h-11">
                    Go to Activity
                  </.link>
                </div>
              </div>
            <% end %>
          </div>
        <% else %>
          <%!-- One persistent status region for the Deliveries surface: it exists from first
              render and its text changes only when a read settles, never on drafts. --%>
          <div
            id="operator-results-status"
            data-testid="operator-results-status"
            role="status"
            aria-live="polite"
            aria-atomic="true"
            class="sr-only"
          >
            {@results_status_text}
          </div>
          <%= cond do %>
            <% @deliveries == [] and @deliveries_read_state == :ready and
                is_nil(@requested_delivery_id) and @deliveries_page_meta.total_count == 0 and
                not filters_active?(@filter_params) and @filter_errors == %{} -> %>
              <%!-- Genuine no-data: a single calm pane only — operator-empty-truly + orientation strip.
                  The filters toolbar, the Open-delivery CTA, and the entire master-detail grid (and
                  therefore the "Select a delivery…" helper nested inside it) are all withheld.
                  An in-progress invalid filter submission (@filter_errors non-empty) is NOT genuine
                  no-data — the toolbar stays so the operator sees the recovery copy and Clear-filters.
                  A non-default time window is a filter too (filters_active?/1), so a window that
                  contains nothing keeps the toolbar and the way back. --%>
              <div class="space-y-lg">
                <section
                  data-testid="operator-deliveries-empty-pane"
                  class="min-w-0"
                >
                  <DeliveriesList.deliveries_list
                    deliveries={[]}
                    page_meta={@deliveries_page_meta}
                    previous_page_path={
                      pagination_path(@base_path, @filter_params, @dark_chrome, :previous)
                    }
                    next_page_path={pagination_path(@base_path, @filter_params, @dark_chrome, :next)}
                    filters_active?={false}
                  />
                </section>
                <MailglassAdmin.Operator.Shell.orientation_strip surface={:deliveries} />
              </div>
            <% true -> %>
              <%= if @full_detail? and (@selected_delivery || @detail_error) do %>
                <%!-- FULL DETAIL: the complete record on its own, full width (list hidden).
                    Reached from the Quick view's "Open full detail" or a &full=1 deep link. --%>
                <div data-testid="operator-detail-column" class="space-y-4">
                  <.link
                    patch={build_path_with_view(@base_path, @filter_params, @dark_chrome)}
                    data-testid="operator-detail-back"
                    class="mg-focus-ring btn btn-ghost !h-11 min-h-11"
                  >
                    <Components.icon name="hero-arrow-left" class="mr-xs h-4 w-4" /> Back to Activity
                  </.link>

                  <%= cond do %>
                    <% @detail_error -> %>
                      <div
                        data-testid="operator-detail-error"
                        class="card rounded-box border border-error bg-base-100 p-6"
                      >
                        <div class="flex items-center gap-2">
                          <Components.icon name="hero-exclamation-circle" class="h-5 w-5 text-error" />
                          <h2 class="text-body font-bold text-base-content">
                            {detail_error_copy(@detail_error)}
                          </h2>
                        </div>
                        <button
                          :if={@detail_error == :unavailable}
                          type="button"
                          phx-click="retry_details"
                          class="btn btn-ghost min-h-11 mt-md"
                        >
                          Retry details
                        </button>
                      </div>
                    <% true -> %>
                      <div
                        id={"delivery-detail-#{@selected_delivery.id}"}
                        data-region
                        class="motion-reveal space-y-4"
                      >
                        <DetailHeader.detail_header
                          delivery={@selected_delivery}
                          account_labels={@account_labels}
                          timeline_events={@timeline_events}
                          timeline_state={@timeline_state}
                          suppression_state={@suppression_state}
                          suppression_read_state={@suppression_read_state}
                        />
                        <%!-- Event timeline leads: it is the record-specific "what happened"
                            evidence the operator came to read. Suppression state (also
                            record-specific) follows; the account-level support cards trail. --%>
                        <OperatorTimeline.timeline
                          timeline_events={@timeline_events}
                          highlight_event_id={@support_state.event_id}
                          read_state={@timeline_state}
                          selected_event={@selected_timeline_event}
                        />
                        <SuppressionCard.suppression_card
                          suppression_state={@suppression_state}
                          read_state={@suppression_read_state}
                        />
                        <ReplayAction.replay_action
                          replay_targets={@replay_targets}
                          latest_replay={latest_replay(@replay_history)}
                          replay_history_read_state={@replay_history_read_state}
                          replay_command_feedback={@replay_command_feedback}
                        />
                        <details
                          open={support_focus?(@support_state)}
                          class="min-w-0 border-t border-base-300 pt-md"
                        >
                          <summary class="mg-focus-ring min-h-11 cursor-pointer content-center rounded-field text-body font-bold text-base-content">
                            Account diagnostics
                          </summary>
                          <div class="mt-md">
                            <SupportCards.support_cards
                              support_summary={@support_summary}
                              support_state={@support_state}
                              suppression_count={@suppression_count}
                              exact_support_evidence={@support_exact_evidence}
                              exact_delivery_path={
                                exact_support_delivery_path(
                                  @base_path,
                                  @filter_params,
                                  @dark_chrome,
                                  @support_exact_evidence,
                                  @support_state
                                )
                              }
                            />
                          </div>
                        </details>
                      </div>
                  <% end %>
                </div>
              <% else %>
                <section
                  data-testid="operator-filters"
                  class="border-b border-base-300 pb-md"
                >
                  <%!-- One form: the email search leads at every width, then the toggle and the
                      collapsible panel. The toggle class (shared with Inbound, already in the
                      committed bundle) keeps the desktop breakpoint working after a mobile close;
                      no inline display is written. --%>
                  <.form
                    for={@filter_form}
                    id="operator-filters"
                    phx-change="validate_filters"
                    phx-submit="apply_filters"
                    phx-auto-recover="recover_filters"
                    class="grid gap-md"
                  >
                    <%!-- The two common controls stay visible: the address to search and how
                        far back to look. Everything else waits behind "More filters". --%>
                    <div class="flex flex-wrap items-end gap-md">
                      <div class="w-full min-w-0 md:w-auto md:flex-1">
                        <FiltersForm.search_field
                          form={@filter_form}
                          committed_search={@filter_params["search"] || ""}
                        />
                      </div>
                      <div class="w-40 shrink-0 md:w-56 md:flex-none">
                        <FiltersForm.window_field
                          form={@filter_form}
                          window_options={@window_options}
                          errors={@filter_errors}
                        />
                      </div>
                      <button
                        type="button"
                        id="operator-filters-toggle"
                        phx-click={
                          JS.toggle_class("mg-inbound-filters-open", to: "#operator-filter-panel")
                          |> JS.toggle_attribute({"aria-expanded", "true", "false"})
                        }
                        data-testid="operator-filters-toggle"
                        aria-controls="operator-filter-panel"
                        aria-expanded="false"
                        class="btn btn-ghost !h-11 min-h-11 px-md"
                      >
                        More filters
                        <span :if={more_filter_count(@filter_params) > 0} class="font-normal">
                          ({more_filter_count(@filter_params)} applied)
                        </span>
                        <Components.icon name="hero-chevron-down" class="h-4 w-4" />
                      </button>
                      <%!-- With nothing to clear and an empty search box, the stylesheet hides
                          this; typing brings it back before the search is committed. --%>
                      <button
                        type="button"
                        phx-click="clear_filters"
                        class={[
                          "btn btn-ghost !h-11 min-h-11 px-md",
                          (not filters_active?(@filter_params) and @filter_errors == %{}) &&
                            "mg-filters-clear-idle"
                        ]}
                      >
                        Clear filters
                      </button>
                    </div>

                    <div
                      id="operator-filter-panel"
                      class="hidden"
                      phx-mounted={
                        show_more_filters?(@filter_params, @filter_errors) && open_more_filters()
                      }
                    >
                      <FiltersForm.more_fields
                        form={@filter_form}
                        provider_options={@provider_options}
                        event_values={@event_values}
                        errors={@filter_errors}
                      />
                    </div>
                    <input type="hidden" name="filters[absence]" value={@filter_params["absence"]} />
                  </.form>

                  <div
                    :if={@filter_params["absence"] in ["awaiting_report", "not_handed_off"]}
                    data-testid="filters-absence-chip"
                    class="mt-sm flex flex-wrap items-center gap-sm text-label text-secondary"
                  >
                    <span>{absence_chip_text(@filter_params["absence"])}</span>
                    <.link
                      patch={
                        build_path_with_view(
                          @base_path,
                          Map.put(@filter_params, "absence", ""),
                          @dark_chrome
                        )
                      }
                      data-testid="filters-absence-remove"
                      class="mg-focus-ring inline-flex min-h-11 items-center rounded-field px-sm underline"
                    >
                      Remove
                    </.link>
                  </div>

                  <%!-- Outside the collapsible panel so the label stays visible when the mobile
                      panel is closed. Not live-announced: the invalid field already is (D-12/D-13).
                      The URL note follows the committed URL (D-13): it stays while the URL carries an
                      invalid value, whatever the draft does. The draft note shows whenever a change
                      event leaves the draft invalid (D-12). Both may show together; each is true. --%>
                  <p
                    :if={@filter_error_source == :draft}
                    data-testid="filters-draft-pending-note"
                    class="mt-sm text-label text-secondary"
                  >
                    Showing results for your previous filters until the highlighted field is fixed.
                  </p>
                  <p
                    :if={map_size(@filter_url_invalid) > 0}
                    data-testid="filters-url-invalid-note"
                    class="mt-sm text-label text-secondary"
                  >
                    <span :for={note <- url_invalid_notes(@filter_url_invalid)} class="block">{note}</span>
                  </p>
                </section>

                <%!-- LIST PAGE: filters lead the collection; supporting evidence follows.
                    The Quick view overlay (below) sits on top when a record is focused. --%>
                <.attention_summary
                  :if={
                    @filter_params["event"] in [nil, ""] and @deliveries_read_state == :ready and
                      Map.has_key?(@deliveries_page_meta, :outcome_groups)
                  }
                  page_meta={@deliveries_page_meta}
                />

                <section data-testid="operator-master-detail" class="mt-6">
                  <aside
                    data-testid="operator-deliveries-list-card"
                    class="min-w-0"
                  >
                    <DeliveriesList.deliveries_list
                      deliveries={@deliveries}
                      page_meta={@deliveries_page_meta}
                      account_labels={@account_labels}
                      show_account?={false}
                      previous_page_path={
                        pagination_path(@base_path, @filter_params, @dark_chrome, :previous)
                      }
                      next_page_path={
                        pagination_path(@base_path, @filter_params, @dark_chrome, :next)
                      }
                      selected_delivery={@selected_delivery}
                      data_state={@deliveries_read_state}
                      loaded_at={@deliveries_loaded_at}
                      filters_active?={filters_active?(@filter_params)}
                    />
                  </aside>
                </section>

                <div
                  :if={support_focus?(@support_state) and is_nil(@selected_delivery)}
                  id="operator-support-focus-detail"
                  data-testid="operator-support-focus-detail"
                  class="mt-6 motion-reveal space-y-4"
                >
                  <div class="rounded-box border border-base-300 bg-base-200 p-md">
                    <h2 class="text-body font-bold text-base-content">
                      {support_focus_title(@support_state)}
                    </h2>
                    <p class="mt-xs text-body text-secondary">{support_focus_body(@support_state)}</p>
                  </div>
                  <SupportCards.support_cards
                    support_summary={@support_summary}
                    support_state={@support_state}
                    suppression_count={@suppression_count}
                    exact_support_evidence={@support_exact_evidence}
                    exact_delivery_path={
                      exact_support_delivery_path(
                        @base_path,
                        @filter_params,
                        @dark_chrome,
                        @support_exact_evidence,
                        @support_state
                      )
                    }
                  />
                </div>
              <% end %>

              <%!-- Quick view (peek) overlay: a record is focused and we are NOT in Full detail. --%>
              <span
                :if={not @full_detail? and (@selected_delivery != nil or @detail_error != nil)}
                data-testid="operator-quick-view-focus-return"
                data-focus-return-id={@quick_view_focus_return_id}
                phx-mounted={JS.focus(to: "#operator-quick-view-close")}
                phx-remove={
                  if @quick_view_focus_return_id,
                    do: JS.focus(to: "##{@quick_view_focus_return_id}"),
                    else: %JS{}
                }
              />
              <QuickView.quick_view
                :if={not @full_detail? and (@selected_delivery != nil or @detail_error != nil)}
                delivery={@selected_delivery}
                detail_error={@detail_error}
                account_labels={@account_labels}
                full_path={
                  detail_path(
                    @base_path,
                    @filter_params,
                    @selected_delivery && @selected_delivery.id,
                    @dark_chrome,
                    true
                  )
                }
                close_path={build_path_with_view(@base_path, @filter_params, @dark_chrome)}
                previous_path={
                  neighbor_path(
                    "prev",
                    @deliveries,
                    @selected_delivery,
                    @base_path,
                    @filter_params,
                    @dark_chrome,
                    false
                  )
                }
                next_path={
                  neighbor_path(
                    "next",
                    @deliveries,
                    @selected_delivery,
                    @base_path,
                    @filter_params,
                    @dark_chrome,
                    false
                  )
                }
                position={record_position(@deliveries, @selected_delivery, @deliveries_page_meta)}
                keyboard?={not @replay_modal_open?}
                focus_return_id={@quick_view_focus_return_id}
                replay_targets={@replay_targets}
                replay_command_feedback={@replay_command_feedback}
                timeline_events={@timeline_events}
                timeline_state={@timeline_state}
                suppression_state={@suppression_state}
                suppression_read_state={@suppression_read_state}
              />

              <%!-- Focus trap: phx-mounted moves focus into the modal on open; phx-remove returns focus to trigger on close --%>
              <span
                :if={@replay_modal_open?}
                phx-mounted={JS.focus(to: "#operator-replay-close")}
                phx-remove={
                  if @replay_focus_return_id,
                    do: JS.focus(to: "##{@replay_focus_return_id}"),
                    else: %JS{}
                }
              />
              <ReplayModal.replay_modal
                open?={@replay_modal_open?}
                delivery={@selected_delivery}
                replay_targets={@replay_targets}
                selected_target_id={@replay_selected_target_id}
                target_changed?={@replay_target_changed?}
                review_id={@replay_review_id}
                account_label={Accounts.label(@selected_tenant_id, @account_labels)}
                pending?={@replay_pending?}
                consumed?={@replay_review_consumed?}
                feedback={@replay_dialog_feedback}
              />
          <% end %>
        <% end %>
      <% end %>
    </MailglassAdmin.Operator.Shell.shell>
    """
  end

  defp default_filter_params do
    %{
      "tenant_id" => "",
      "provider" => "",
      "event" => "",
      "search" => "",
      "absence" => "",
      "window_hours" => Integer.to_string(@default_window_hours),
      "page" => "1"
    }
  end

  defp tenant_state(nil, [], _tenant_param_present?), do: :none
  defp tenant_state(nil, [_tenant], false), do: :auto_select
  defp tenant_state(nil, _tenants, _tenant_param_present?), do: :select_required
  defp tenant_state(_selected_tenant_id, _tenants, _tenant_param_present?), do: :selected

  defp sync_event_subscription(socket, selected_tenant_id, tenant_state) do
    desired_topic =
      if connected?(socket) and tenant_state == :selected and is_binary(selected_tenant_id) do
        Mailglass.PubSub.Topics.events(selected_tenant_id)
      end

    current_topic = socket.assigns.events_topic

    if current_topic == desired_topic do
      socket
    else
      if current_topic, do: Phoenix.PubSub.unsubscribe(Mailglass.PubSub, current_topic)
      if desired_topic, do: Phoenix.PubSub.subscribe(Mailglass.PubSub, desired_topic)
      assign(socket, :events_topic, desired_topic)
    end
  end

  defp matching_tenant?(metadata, tenant_id) do
    case Map.get(metadata, :tenant_id) || Map.get(metadata, "tenant_id") do
      nil -> true
      ^tenant_id -> true
      _foreign_tenant -> false
    end
  end

  defp refresh_visible_state(%{assigns: %{view: :deliveries}} = socket) do
    # D-16: the polite status region speaks after a commit (handle_params) or a Retry, never
    # on another actor's background activity. The rows refresh; the announced text is kept.
    status_text = socket.assigns.results_status_text

    socket
    |> assign(:provider_options, load_provider_options(socket.assigns.filter_params))
    |> assign_delivery_state(
      socket.assigns.filter_params,
      selected_delivery_id(socket),
      socket.assigns.full_detail?,
      support_focus?(socket.assigns.support_state)
    )
    |> assign(:results_status_text, status_text)
  end

  defp refresh_visible_state(socket) do
    socket
    |> assign(:provider_options, load_provider_options(socket.assigns.filter_params))
    |> assign_overview_state(socket.assigns.filter_params, force_absence?: false)
  end

  defp selected_delivery_id(%{assigns: %{selected_delivery: %{id: id}}}), do: id
  defp selected_delivery_id(%{assigns: %{requested_delivery_id: id}}) when is_binary(id), do: id
  defp selected_delivery_id(_socket), do: nil

  defp clear_surface_state(socket) do
    socket
    |> assign(:pending_commit_kind, nil)
    |> assign(:last_commit_kind, nil)
    |> assign(:view, :overview)
    |> assign(:full_detail?, false)
    |> assign(:deliveries, [])
    |> assign(:deliveries_page_meta, empty_page_meta())
    |> assign(:deliveries_read_state, :ready)
    |> assign(:deliveries_loaded_at, nil)
    |> assign(:results_status_text, initial_results_status_text())
    |> assign(:selected_delivery, nil)
    |> assign(:requested_delivery_id, nil)
    |> assign(:timeline_events, [])
    |> assign(:timeline_state, :ready)
    |> assign(:selected_timeline_event, nil)
    |> assign(:suppression_state, nil)
    |> assign(:suppression_read_state, :ready)
    |> assign(:suppression_scope_key, nil)
    |> assign(:support_summary, nil)
    |> assign(:health_panel_states, default_health_panel_states())
    |> assign(:health_observed_at, nil)
    |> assign(:health_window, nil)
    |> assign(:health_loaded_for, nil)
    |> assign(:health_activity, %{deliveries: nil, inbound: nil})
    |> assign(:absence, nil)
    |> assign(:absence_queued, nil)
    |> assign(:absence_for, nil)
    |> assign(:absence_checked_at, nil)
    |> assign(:suppression_count, nil)
    |> assign(:detail_error, nil)
    |> assign(:replay_targets, nil)
    |> assign(:replay_history, [])
    |> assign(:replay_selected_target_id, nil)
  end

  # Committed filters only (the URL-backed params, never the draft), so the mobile toggle
  # tells the truth about what the list is narrowed by. The default window is not a filter;
  # any other window is (it shares non_default_window?/1 with filters_active?/1).
  # How many filters behind "More filters" are applied.
  defp more_filter_count(filter_params) do
    Enum.count(["event", "provider"], &(not is_nil(blank_to_nil(filter_params[&1]))))
  end

  # An applied or rejected filter must never sit out of sight on arrival.
  defp show_more_filters?(filter_params, filter_errors) do
    more_filter_count(filter_params) > 0 or Map.has_key?(filter_errors, "event") or
      Map.has_key?(filter_errors, "provider")
  end

  defp open_more_filters do
    JS.add_class("mg-inbound-filters-open", to: "#operator-filter-panel")
    |> JS.set_attribute({"aria-expanded", "true"}, to: "#operator-filters-toggle")
  end

  # A present, non-blank window different from the default is a filter; the default 168 h
  # (written out or implied) is not.
  defp non_default_window?(window_hours) do
    case blank_to_nil(window_hours) do
      nil -> false
      window -> window != Integer.to_string(@default_window_hours)
    end
  end

  defp absence_chip_text("awaiting_report"), do: "Sent, no delivery report yet"
  defp absence_chip_text("not_handed_off"), do: "Queued, not handed to the provider"

  # One label per filter the URL carried invalid, so fallback results are never unlabelled.
  defp url_invalid_notes(filter_errors) do
    [
      {"event", "Showing results without the Latest recorded event filter."},
      {"absence", "Showing results without the delivery report filter."},
      {"window_hours", "Showing results for the default time window instead."}
    ]
    |> Enum.filter(fn {field, _note} -> Map.has_key?(filter_errors, field) end)
    |> Enum.map(&elem(&1, 1))
  end

  defp initial_results_status_text do
    ResultsStatus.text(%{
      collection: :deliveries,
      state: :ready,
      count: 0,
      filters_active?: false,
      loaded_at: nil
    })
  end

  # A non-default time window narrows the list, so it is a filter (as on Inbound): an empty
  # window must keep the toolbar and the filtered-empty pane, not the genuine no-data pane.
  defp filters_active?(filter_params) do
    Map.drop(filter_params, ["tenant_id", "window_hours", "page"]) !=
      Map.drop(default_filter_params(), ["tenant_id", "window_hours", "page"]) or
      non_default_window?(filter_params["window_hours"])
  end

  defp normalize_filter_params_with_errors(params) do
    defaults = default_filter_params()

    {event, event_error} =
      normalize_enum_filter(params, "event", @event_values, @event_filter_error)

    {absence, absence_error} =
      normalize_enum_filter(params, "absence", @absence_values, @absence_filter_error)

    {window_hours, window_error} = normalize_window_filter(params, defaults)

    filter_params = %{
      "tenant_id" => normalize_string(Map.get(params, "tenant_id", defaults["tenant_id"])),
      "provider" => normalize_string(Map.get(params, "provider", defaults["provider"])),
      "event" => event,
      "search" =>
        normalize_string(Map.get(params, "search", defaults["search"])) |> String.trim(),
      "absence" => absence,
      "window_hours" => window_hours,
      "page" => normalize_page(params, defaults)
    }

    {filter_params,
     filter_error_map([
       {"event", event_error},
       {"absence", absence_error},
       {"window_hours", window_error}
     ])}
  end

  # Every filter change is a commit (D-01). The Account comes from the server, never the
  # payload (D-09); an invalid draft stays a draft and never patches; a commit that
  # resolves to the current location is a no-op.
  defp commit_filters(socket, filters, kind) do
    filters = FilterCommit.commit_params(filters, socket.assigns.selected_tenant_id)
    {normalized, filter_errors} = normalize_filter_params_with_errors(filters)

    if map_size(filter_errors) == 0 do
      path = commit_path(socket, normalized)

      # A commit that lands on the current URL would still re-run handle_params and
      # re-render for nothing; skip it and just keep the draft in step.
      if same_location?(socket.assigns.page_uri, path) do
        {:noreply,
         socket
         |> assign(:filter_form, to_form(filter_draft_params(filters, normalized), as: :filters))
         |> assign(:filter_errors, %{})
         |> assign(:filter_error_source, nil)}
      else
        {:noreply, push_commit(socket, path, kind)}
      end
    else
      {:noreply,
       socket
       |> assign(:filter_form, to_form(filter_draft_params(filters, normalized), as: :filters))
       |> assign(:filter_errors, filter_errors)
       |> assign(:filter_error_source, :draft)}
    end
  end

  # The only place a commit patch is pushed. The pending kind is assigned here and nowhere
  # else, so a no-op or invalid commit can never mislabel the next non-commit patch.
  defp push_commit(socket, path, kind) do
    replace? = FilterCommit.history_kind(kind, socket.assigns.last_commit_kind) == :replace

    socket
    |> assign(:pending_commit_kind, kind)
    |> push_patch(to: path, replace: replace?)
  end

  # Moves the kind of the commit that produced this patch into last_commit_kind. A patch
  # that arrives without a pending kind (Back/Forward, pagination links, the Account
  # canonicalization) is not a commit and ends any in-flight search edit.
  defp settle_commit_kind(socket) do
    socket
    |> assign(:last_commit_kind, socket.assigns.pending_commit_kind)
    |> assign(:pending_commit_kind, nil)
  end

  defp commit_path(socket, normalized) do
    if socket.assigns[:view] == :deliveries do
      build_path_with_view(
        socket.assigns.base_path,
        normalized,
        socket.assigns.dark_chrome,
        socket.assigns.support_state
      )
    else
      build_path(socket.assigns.base_path, normalized, nil, socket.assigns.dark_chrome)
    end
  end

  defp filter_draft_params(params, normalized) do
    # A blank value is "nothing chosen", not a draft to preserve: the select shows the
    # normalized default rather than an empty Custom period.
    Enum.reduce(["event", "window_hours"], normalized, fn key, draft ->
      case normalize_string(Map.get(params, key)) do
        "" -> draft
        value -> Map.put(draft, key, value)
      end
    end)
  end

  defp load_deliveries_page(%{"tenant_id" => ""}), do: empty_page_meta()

  defp load_deliveries_page(filter_params) do
    Deliveries.list_recent_deliveries_page(
      %{
        tenant_id: filter_params["tenant_id"],
        provider: blank_to_nil(filter_params["provider"]),
        event: cast_enum(filter_params["event"], @event_values),
        search: blank_to_nil(filter_params["search"]),
        absence: cast_enum(filter_params["absence"], @absence_values),
        window_hours:
          parse_positive_integer(filter_params["window_hours"]) || @default_window_hours,
        page: parse_positive_integer(filter_params["page"]) || 1,
        per_page: @deliveries_per_page
      },
      []
    )
  end

  defp load_provider_options(filter_params) do
    selected_provider = blank_to_nil(filter_params["provider"])

    case blank_to_nil(filter_params["tenant_id"]) do
      nil ->
        []

      tenant_id ->
        providers =
          try do
            Deliveries.list_providers(%{
              tenant_id: tenant_id,
              window_hours:
                parse_positive_integer(filter_params["window_hours"]) || @default_window_hours
            })
          rescue
            error ->
              if transient_read_error?(error), do: [], else: reraise(error, __STACKTRACE__)
          end

        providers =
          if selected_provider && selected_provider not in providers do
            [selected_provider | providers]
          else
            providers
          end

        providers
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()
        |> Enum.sort_by(&String.downcase/1)
        |> Enum.map(&{provider_label(&1), &1})
    end
  end

  defp provider_label("sendgrid"), do: "SendGrid"
  defp provider_label("postmark"), do: "Postmark"
  defp provider_label("mailgun"), do: "Mailgun"
  defp provider_label("ses"), do: "SES"

  defp provider_label(provider) when is_binary(provider) do
    provider
    |> String.replace(["_", "-"], " ")
    |> String.split(" ", trim: true)
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp load_timeline(_filter_params, nil, _read_fault), do: {[], :ready}

  defp load_timeline(filter_params, delivery, read_fault) do
    run_read_fault(read_fault, :delivery_timeline)

    events =
      OperatorTimelineData.list_delivery_events(
        %{
          tenant_id: filter_params["tenant_id"],
          delivery_id: delivery.id
        },
        limit: 101
      )

    {Enum.map(events, &safe_timeline_event/1), :ready}
  rescue
    error ->
      if transient_read_error?(error),
        do: {[], :unavailable},
        else: reraise(error, __STACKTRACE__)
  end

  defp safe_timeline_event(event) do
    safe_metadata =
      Map.take(event.metadata || %{}, [
        "provider",
        :provider,
        "source",
        :source,
        "provider_event_id",
        :provider_event_id,
        "provider_occurred_at",
        :provider_occurred_at,
        "outcome",
        :outcome,
        "reconciled_provider",
        :reconciled_provider,
        "reconciled_provider_event_id",
        :reconciled_provider_event_id,
        "reconciled_from_event_id",
        :reconciled_from_event_id
      ])

    event
    |> Map.put(:metadata, safe_metadata)
    |> Map.put(
      :provider_occurred_at,
      Map.get(safe_metadata, "provider_occurred_at") ||
        Map.get(safe_metadata, :provider_occurred_at)
    )
  end

  defp load_selected_timeline_event(_filter_params, nil, _support_state, _read_fault), do: nil

  defp load_selected_timeline_event(filter_params, delivery, support_state, read_fault) do
    event_id = support_state.event_id

    if is_binary(event_id) do
      try do
        run_read_fault(read_fault, :selected_delivery_event)

        event =
          OperatorTimelineData.get_delivery_event(
            filter_params["tenant_id"],
            delivery.id,
            event_id
          )

        %{id: event_id, event: event, status: if(event, do: :ready, else: :not_found)}
      rescue
        error ->
          if transient_read_error?(error) do
            %{id: event_id, event: nil, status: :unavailable}
          else
            reraise(error, __STACKTRACE__)
          end
      end
    else
      nil
    end
  end

  defp read_suppression(_filter_params, nil, _read_fault), do: {:ok, nil}

  defp read_suppression(filter_params, delivery, read_fault) do
    run_read_fault(read_fault, :delivery_suppression)

    {:ok,
     Suppressions.get_delivery_suppression_state(
       %{
         tenant_id: filter_params["tenant_id"],
         recipient: delivery.recipient,
         stream: delivery.stream
       },
       []
     )}
  rescue
    error ->
      if transient_read_error?(error),
        do: {:error, :unavailable},
        else: reraise(error, __STACKTRACE__)
  end

  defp suppression_scope_key(_filter_params, nil), do: nil

  defp suppression_scope_key(filter_params, delivery) do
    {filter_params["tenant_id"], String.downcase(delivery.recipient), delivery.stream}
  end

  defp has_suppression_facts?(state), do: is_map(state) and map_size(state) > 0

  defp find_selected_delivery(_deliveries, nil), do: nil

  defp find_selected_delivery(deliveries, delivery_id),
    do: Enum.find(deliveries, &(&1.id == delivery_id))

  defp detail_error_for(nil, _selected_delivery), do: nil

  defp detail_error_for(delivery_id, nil) do
    case Ecto.UUID.cast(delivery_id) do
      {:ok, _} -> :not_found
      :error -> :invalid_id
    end
  end

  defp detail_error_for(_delivery_id, _selected_delivery), do: nil

  defp detail_error_copy(:invalid_id),
    do: "This delivery link is invalid. Return to Activity and open a listed record."

  defp detail_error_copy(:not_found),
    do: "This delivery is not available in the selected Account. Return to Activity to continue."

  defp detail_error_copy(:unavailable),
    do:
      "Delivery details are temporarily unavailable. Retry the scoped read or return to Activity."

  defp detail_error_copy(_),
    do: "Delivery details are unavailable. Return to Activity to continue."

  defp load_replay_targets(_filter_params, nil, _read_fault), do: nil

  defp load_replay_targets(filter_params, delivery, read_fault) do
    run_read_fault(read_fault, :replay_targets)

    case ReplayTargets.list_delivery_targets(%{
           tenant_id: filter_params["tenant_id"],
           delivery_id: delivery.id
         }) do
      {:ok, targets} ->
        targets

      {:error, _reason} ->
        %{status: :unavailable, reason: :missing_replay_linkage, candidates: []}
    end
  rescue
    error ->
      if transient_read_error?(error) do
        %{status: :unavailable, reason: :read_unavailable, candidates: []}
      else
        reraise(error, __STACKTRACE__)
      end
  end

  defp load_replay_history(_filter_params, nil, _read_fault, _prior_history),
    do: {[], :ready}

  defp load_replay_history(filter_params, delivery, read_fault, prior_history) do
    run_read_fault(read_fault, :replay_history)

    history =
      ReplayHistory.list_delivery_replay_history(%{
        tenant_id: filter_params["tenant_id"],
        delivery_id: delivery.id
      })

    {history, :ready}
  rescue
    error ->
      if transient_read_error?(error) do
        {prior_history, if(prior_history == [], do: :unavailable, else: :stale)}
      else
        reraise(error, __STACKTRACE__)
      end
  end

  # Two-tier load: a selected record always reads its event timeline and suppression
  # match, through the same tenant-scoped readers in the Quick view and Full detail,
  # because both screens say why from them. Replay history and the exemplar event load
  # only in Full detail (`full?`). `support_summary` is loaded for Full detail and for
  # a support-focus drill-down (both render SupportCards); the Quick view skips it.
  defp assign_delivery_state(socket, filter_params, selected_delivery_id, full?, support_focus?) do
    query_key = delivery_query_key(filter_params)
    prior_delivery = socket.assigns[:selected_delivery]

    replay_command_feedback =
      if prior_delivery && prior_delivery.id == selected_delivery_id &&
           prior_delivery.tenant_id == filter_params["tenant_id"],
         do: socket.assigns[:replay_command_feedback],
         else: nil

    prior_replay_history =
      if prior_delivery && prior_delivery.id == selected_delivery_id &&
           prior_delivery.tenant_id == filter_params["tenant_id"],
         do: socket.assigns.replay_history,
         else: []

    {deliveries, page_meta, deliveries_read_state} =
      case read_deliveries_page(filter_params, socket.assigns[:operator_read_fault]) do
        {:ok, deliveries_page} ->
          {deliveries_page.entries, page_meta_without_entries(deliveries_page), :ready}

        {:error, :unavailable}
        when socket.assigns.deliveries != [] and socket.assigns.deliveries_loaded_for == query_key ->
          {socket.assigns.deliveries, socket.assigns.deliveries_page_meta, :stale}

        {:error, :unavailable} ->
          {[], page_meta_without_entries(empty_page_meta()), :error}
      end

    # The load time belongs to the rows on screen: stamped only by a successful read and
    # carried unchanged through a failed one (an :error read shows no rows at all).
    deliveries_loaded_at =
      if deliveries_read_state == :ready,
        do: DateTime.utc_now() |> DateTime.truncate(:second),
        else: socket.assigns[:deliveries_loaded_at]

    {selected_delivery, detail_error} =
      resolve_selected_delivery(
        deliveries,
        filter_params,
        selected_delivery_id,
        socket.assigns[:operator_read_fault]
      )

    replay_targets =
      load_replay_targets(
        filter_params,
        selected_delivery,
        socket.assigns[:operator_read_fault]
      )

    {replay_history, replay_history_read_state} =
      if full?,
        do:
          load_replay_history(
            filter_params,
            selected_delivery,
            socket.assigns[:operator_read_fault],
            prior_replay_history
          ),
        else: {[], :ready}

    {timeline, timeline_state} =
      load_timeline(filter_params, selected_delivery, socket.assigns[:operator_read_fault])

    selected_timeline_event =
      if full?,
        do:
          load_selected_timeline_event(
            filter_params,
            selected_delivery,
            socket.assigns.support_state,
            socket.assigns[:operator_read_fault]
          ),
        else: nil

    current_suppression_scope = suppression_scope_key(filter_params, selected_delivery)

    previous_suppression =
      if socket.assigns[:suppression_scope_key] == current_suppression_scope do
        socket.assigns[:suppression_state]
      end

    {suppression, suppression_read_state} =
      case read_suppression(
             filter_params,
             selected_delivery,
             socket.assigns[:operator_read_fault]
           ) do
        {:ok, state} ->
          {state, :ready}

        {:error, :unavailable} ->
          read_state =
            if has_suppression_facts?(previous_suppression), do: :stale, else: :unavailable

          {previous_suppression, read_state}
      end

    {support_summary, health_panel_states, suppression_count, health_observed_at, health_window} =
      if full? or support_focus? do
        load_health_observations(socket, filter_params)
      else
        {nil, default_health_panel_states(), nil, nil, nil}
      end

    socket
    |> assign(:view, :deliveries)
    |> assign(:full_detail?, full?)
    |> assign(:deliveries, deliveries)
    |> assign(:deliveries_page_meta, page_meta)
    |> assign(:deliveries_read_state, deliveries_read_state)
    |> assign(
      :deliveries_loaded_for,
      if(deliveries_read_state == :ready,
        do: query_key,
        else: socket.assigns[:deliveries_loaded_for]
      )
    )
    |> assign(:deliveries_loaded_at, deliveries_loaded_at)
    |> assign(
      :results_status_text,
      ResultsStatus.text(%{
        collection: :deliveries,
        state: deliveries_read_state,
        count: Map.get(page_meta, :total_count),
        filters_active?: filters_active?(filter_params),
        loaded_at: deliveries_loaded_at
      })
    )
    |> assign(:selected_delivery, selected_delivery)
    |> assign(:requested_delivery_id, selected_delivery_id)
    |> assign(:timeline_events, timeline)
    |> assign(:timeline_state, timeline_state)
    |> assign(:selected_timeline_event, selected_timeline_event)
    |> assign(:suppression_state, suppression)
    |> assign(:suppression_read_state, suppression_read_state)
    |> assign(:suppression_scope_key, current_suppression_scope)
    |> assign(:support_summary, support_summary)
    |> assign(:suppression_count, suppression_count)
    |> assign(:health_panel_states, health_panel_states)
    |> assign(:health_observed_at, health_observed_at)
    |> assign(:health_window, health_window)
    |> assign(:health_loaded_for, health_observation_cache_key(filter_params))
    |> assign(:detail_error, detail_error)
    |> assign(:replay_targets, replay_targets)
    |> assign(:replay_history, replay_history)
    |> assign(:replay_history_read_state, replay_history_read_state)
    |> assign(:replay_command_feedback, replay_command_feedback)
    |> assign(
      :replay_selected_target_id,
      preserve_replay_selection(replay_targets, socket.assigns[:replay_selected_target_id])
    )
    |> assign(
      :support_exact_evidence,
      load_support_exact_evidence(socket, filter_params, socket.assigns.support_state)
    )
  end

  defp read_deliveries_page(filter_params, read_fault) do
    run_read_fault(read_fault, :deliveries)
    {:ok, load_deliveries_page(filter_params)}
  rescue
    error ->
      if transient_read_error?(error),
        do: {:error, :unavailable},
        else: reraise(error, __STACKTRACE__)
  end

  defp resolve_selected_delivery(_deliveries, _filter_params, nil, _read_fault),
    do: {nil, nil}

  defp resolve_selected_delivery(deliveries, filter_params, delivery_id, read_fault) do
    case find_selected_delivery(deliveries, delivery_id) do
      %{} = delivery ->
        {delivery, nil}

      nil ->
        case load_exact_delivery(filter_params, delivery_id, read_fault) do
          {:ok, %{} = delivery} -> {delivery, nil}
          {:ok, nil} -> {nil, detail_error_for(delivery_id, nil)}
          {:error, :unavailable} -> {nil, :unavailable}
        end
    end
  end

  defp load_exact_delivery(_filter_params, nil, _read_fault), do: {:ok, nil}

  defp load_exact_delivery(filter_params, delivery_id, read_fault) do
    tenant_id = blank_to_nil(filter_params["tenant_id"])

    if tenant_id do
      try do
        run_read_fault(read_fault, :exact_delivery)
        {:ok, Deliveries.get_delivery(%{tenant_id: tenant_id, delivery_id: delivery_id}, [])}
      rescue
        error ->
          if transient_read_error?(error),
            do: {:error, :unavailable},
            else: reraise(error, __STACKTRACE__)
      end
    else
      {:ok, nil}
    end
  end

  defp read_confirmation_delivery(socket, tenant_id, delivery_id) do
    run_read_fault(socket.assigns[:operator_read_fault], :selected_delivery)

    Deliveries.get_delivery(%{tenant_id: tenant_id, delivery_id: delivery_id}, []) ||
      {:error, :unavailable}
  rescue
    error ->
      if transient_read_error?(error),
        do: {:error, :read_unavailable},
        else: reraise(error, __STACKTRACE__)
  end

  defp read_confirmation_targets(socket, tenant_id, delivery_id) do
    run_read_fault(socket.assigns[:operator_read_fault], :replay_targets)

    ReplayTargets.list_delivery_targets(%{tenant_id: tenant_id, delivery_id: delivery_id})
  rescue
    error ->
      if transient_read_error?(error),
        do: {:error, :read_unavailable},
        else: reraise(error, __STACKTRACE__)
  end

  defp run_read_fault(callback, operation) when is_function(callback, 1),
    do: callback.(operation)

  defp run_read_fault(_callback, _operation), do: :ok

  defp transient_read_error?(%DBConnection.ConnectionError{}), do: true

  defp transient_read_error?(%Postgrex.Error{postgres: %{code: code}})
       when code in [
              :query_canceled,
              :admin_shutdown,
              :connection_exception,
              "57014",
              "57P01"
            ],
       do: true

  defp transient_read_error?(%Postgrex.Error{postgres: %{code: code}}) when is_binary(code),
    do: String.starts_with?(code, "08")

  defp transient_read_error?(_error), do: false

  defp delivery_query_key(filter_params),
    do:
      Map.take(filter_params, [
        "tenant_id",
        "provider",
        "event",
        "search",
        "absence",
        "window_hours",
        "page"
      ])

  defp assign_overview_state(socket, filter_params, opts \\ []) do
    {support_summary, health_panel_states, activity, observed_at, health_window} =
      load_overview_observations(socket, filter_params)

    paths =
      MailglassAdmin.Operator.Shell.surface_paths(
        socket.assigns.base_path,
        :deliveries,
        socket.assigns.dark_chrome,
        blank_to_nil(socket.assigns.filter_params["tenant_id"])
      )

    socket
    |> assign(:view, :overview)
    |> assign(:full_detail?, false)
    |> assign(:support_summary, support_summary)
    |> assign(:suppression_count, nil)
    |> assign(:health_activity, activity)
    |> assign(:health_panel_states, health_panel_states)
    |> assign(:health_observed_at, observed_at)
    |> assign(:health_window, health_window)
    |> assign(:health_loaded_for, health_observation_cache_key(filter_params))
    |> assign(:overview_path, paths.overview)
    |> assign(:inbound_path, paths.inbound)
    |> assign(:deliveries, [])
    |> assign(:deliveries_page_meta, empty_page_meta())
    |> assign(:selected_delivery, nil)
    |> assign(:timeline_events, [])
    |> assign(:suppression_state, nil)
    |> assign(:suppression_read_state, :ready)
    |> assign(:suppression_scope_key, nil)
    |> assign(:detail_error, nil)
    |> assign(:replay_targets, nil)
    |> assign(:replay_history, [])
    |> assign(:replay_selected_target_id, nil)
    |> start_absence_read(Keyword.get(opts, :force_absence?, true))
  end

  # The delivery-absence verdict and the stuck-queued count load beside the other
  # health reads. Each leg is tagged with the Account it was started for, runs in
  # its own task under a hard timeout, and fails closed.
  defp start_absence_read(socket, force?) do
    case socket.assigns.selected_tenant_id do
      tenant_id when is_binary(tenant_id) ->
        if not force? and
             (absence_in_flight?(socket, tenant_id) or absence_fresh?(socket, tenant_id)) do
          socket
        else
          socket
          |> assign(:absence, :loading)
          |> assign(:absence_queued, nil)
          |> assign(:absence_for, tenant_id)
          |> assign(:absence_checked_at, nil)
          |> start_absence_legs(tenant_id)
        end

      _none ->
        socket
        |> assign(:absence, nil)
        |> assign(:absence_queued, nil)
        |> assign(:absence_for, nil)
        |> assign(:absence_checked_at, nil)
    end
  end

  # A read for this Account is already running: a refresh keeps its legs and its
  # assigns instead of restarting them, so a busy Account's card can settle.
  defp absence_in_flight?(socket, tenant_id) do
    socket.assigns.absence == :loading and socket.assigns.absence_for == tenant_id
  end

  defp absence_fresh?(socket, tenant_id) do
    %{absence_for: for_tenant, absence: absence, absence_checked_at: checked_at} = socket.assigns

    for_tenant == tenant_id and is_map(absence) and is_integer(checked_at) and
      System.monotonic_time(:millisecond) - checked_at < @absence_reuse_ms
  end

  defp start_absence_legs(socket, tenant_id) do
    if connected?(socket) do
      reader = socket.assigns.absence_reader
      queue_reader = socket.assigns.absence_queue_reader
      timeout_ms = socket.assigns.absence_timeout_ms

      socket
      |> start_async(:absence, fn ->
        {tenant_id, run_absence_read(reader, tenant_id, timeout_ms)}
      end)
      |> start_async(:absence_queued, fn ->
        {tenant_id, run_queued_read(queue_reader, tenant_id, timeout_ms)}
      end)
    else
      socket
    end
  end

  defp run_absence_read(reader, tenant_id, timeout_ms) do
    case guarded_read(fn -> reader.(%{tenant_id: tenant_id}, []) end, timeout_ms) do
      {:ok, %{verdict: verdict} = result} when is_atom(verdict) -> result
      _failed -> @absence_unavailable
    end
  end

  defp run_queued_read(queue_reader, tenant_id, timeout_ms) do
    read = fn -> queue_reader.(%{tenant_id: tenant_id, sample_limit: 1}) end

    case guarded_read(read, timeout_ms) do
      {:ok, %{stuck_queued: %{count: count}} = result} when is_integer(count) and count >= 0 ->
        %{count: count, lookback_hours: queued_lookback_hours(result)}

      _failed ->
        nil
    end
  end

  defp queued_lookback_hours(%{window: %{queued_lookback_hours: hours}})
       when is_integer(hours) and hours > 0,
       do: hours

  defp queued_lookback_hours(_result), do: nil

  defp guarded_read(read, timeout_ms) do
    task =
      Task.async(fn ->
        try do
          {:ok, read.()}
        rescue
          _error -> :error
        catch
          _kind, _reason -> :error
        end
      end)

    case Task.yield(task, timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, {:ok, value}} -> {:ok, value}
      _failed -> :error
    end
  end

  @impl true
  def handle_async(:absence, {:ok, {tenant_id, result}}, socket) do
    if current_absence_tenant?(socket, tenant_id) do
      {:noreply,
       socket
       |> assign(:absence, result)
       |> assign(:absence_checked_at, System.monotonic_time(:millisecond))}
    else
      {:noreply, socket}
    end
  end

  def handle_async(:absence, {:exit, _reason}, socket) do
    if socket.assigns.absence == :loading do
      {:noreply,
       socket
       |> assign(:absence, @absence_unavailable)
       |> assign(:absence_checked_at, System.monotonic_time(:millisecond))}
    else
      {:noreply, socket}
    end
  end

  def handle_async(:absence_queued, {:ok, {tenant_id, shape}}, socket) do
    if current_absence_tenant?(socket, tenant_id) do
      {:noreply, assign(socket, :absence_queued, shape)}
    else
      {:noreply, socket}
    end
  end

  def handle_async(:absence_queued, {:exit, _reason}, socket), do: {:noreply, socket}

  defp current_absence_tenant?(socket, tenant_id) do
    tenant_id == socket.assigns.selected_tenant_id and tenant_id == socket.assigns.absence_for
  end

  # The overview reads only actionable problems and recent activity. Suppression
  # policy and replay/reconciliation history belong to record investigation.
  defp load_overview_observations(socket, filter_params) do
    filters = health_filters(filter_params)
    tenant_id = blank_to_nil(filters["tenant_id"])
    hours = parse_positive_integer(filters["window_hours"]) || @default_window_hours
    as_of = DateTime.utc_now()
    scope = %{tenant_id: tenant_id, window_hours: hours, as_of: as_of}
    same_scope? = socket.assigns[:health_loaded_for] == health_observation_cache_key(filters)
    prior_summary = if same_scope?, do: socket.assigns[:support_summary], else: nil
    prior_activity = if same_scope?, do: socket.assigns[:health_activity], else: nil
    prior_states = if same_scope?, do: socket.assigns[:health_panel_states], else: %{}

    readers = [
      {:failed_ingest, fn -> SupportSummary.read_failed_ingest(scope) end,
       prior_summary && prior_summary[:failed_ingest]},
      {:orphan_backlog, fn -> SupportSummary.read_orphan_backlog(scope) end,
       prior_summary && prior_summary[:orphan_backlog]},
      {:delivery_activity,
       fn ->
         page = Deliveries.list_recent_deliveries_page(Map.put(scope, :per_page, 1))
         %{total: page.total_count, outcome_groups: page.outcome_groups}
       end, prior_activity && prior_activity[:deliveries]}
    ]

    readers =
      if MailglassAdmin.Operator.Shell.inbound_available?() do
        readers ++
          [
            {:inbound_activity,
             fn -> apply(MailglassAdmin.OptionalDeps.MailglassInbound, :summary, [scope, []]) end,
             prior_activity && prior_activity[:inbound]}
          ]
      else
        readers
      end

    {values, states} =
      Enum.reduce(readers, {%{}, %{}}, fn {key, reader, previous}, {values, states} ->
        {value, state} =
          read_health_panel(
            socket.assigns[:operator_read_fault],
            key,
            reader,
            previous,
            prior_states[key],
            &is_map/1,
            as_of
          )

        {Map.put(values, key, value), Map.put(states, key, state)}
      end)

    current? = Enum.any?(states, fn {_, state} -> state.status == :ready end)
    summary = Map.take(values, [:failed_ingest, :orphan_backlog])
    activity = %{deliveries: values[:delivery_activity], inbound: values[:inbound_activity]}
    observed_at = if current?, do: as_of, else: prior_observed_at(socket, same_scope?)

    window =
      if current?,
        do: %{started_at: DateTime.add(as_of, -hours, :hour), ended_at: as_of},
        else: if(same_scope?, do: socket.assigns[:health_window], else: nil)

    {summary, states, activity, observed_at, window}
  end

  defp load_health_observations(socket, filter_params) do
    tenant_id = blank_to_nil(filter_params["tenant_id"])
    window_hours = parse_positive_integer(filter_params["window_hours"]) || @default_window_hours
    cache_key = health_observation_cache_key(filter_params)

    if is_nil(tenant_id) do
      {nil, default_health_panel_states(), nil, nil, nil}
    else
      same_scope? = socket.assigns[:health_loaded_for] == cache_key
      prior_summary = if same_scope?, do: socket.assigns[:support_summary], else: nil

      prior_states =
        if same_scope?,
          do: socket.assigns[:health_panel_states],
          else: default_health_panel_states()

      prior_count = if same_scope?, do: socket.assigns[:suppression_count], else: nil
      as_of = DateTime.utc_now()
      window = %{tenant_id: tenant_id, window_hours: window_hours, as_of: as_of}

      {failed, failed_state} =
        read_health_panel(
          socket.assigns[:operator_read_fault],
          :failed_ingest,
          fn ->
            SupportSummary.read_failed_ingest(window)
          end,
          prior_summary && prior_summary[:failed_ingest],
          prior_states[:failed_ingest],
          &is_map/1,
          as_of
        )

      {orphan, orphan_state} =
        read_health_panel(
          socket.assigns[:operator_read_fault],
          :orphan_backlog,
          fn ->
            SupportSummary.read_orphan_backlog(window)
          end,
          prior_summary && prior_summary[:orphan_backlog],
          prior_states[:orphan_backlog],
          &is_map/1,
          as_of
        )

      {replay, replay_state} =
        read_health_panel(
          socket.assigns[:operator_read_fault],
          :replay_outcomes,
          fn ->
            SupportSummary.read_replay_outcomes(window)
          end,
          prior_summary && prior_summary[:replay_outcomes],
          prior_states[:replay_outcomes],
          &is_map/1,
          as_of
        )

      {reconcile, reconcile_state} =
        read_health_panel(
          socket.assigns[:operator_read_fault],
          :reconcile_facts,
          fn ->
            SupportSummary.read_reconcile_facts(window)
          end,
          prior_summary && prior_summary[:reconcile_facts],
          prior_states[:reconcile_facts],
          &is_map/1,
          as_of
        )

      {suppression_count, suppression_state} =
        read_health_panel(
          socket.assigns[:operator_read_fault],
          :active_suppressions,
          fn ->
            Suppressions.count_active_suppressions(tenant_id)
          end,
          prior_count,
          prior_states[:active_suppressions],
          &is_integer/1,
          as_of
        )

      summary = %{
        failed_ingest: failed || %{count: nil, latest: nil},
        orphan_backlog: orphan || %{count: nil, oldest: nil, oldest_age_seconds: nil},
        replay_outcomes:
          replay || %{counts: %{failed: nil, noop: nil, replayed: nil}, latest: nil},
        reconcile_facts:
          reconcile ||
            %{
              reconciled_count: nil,
              still_unmatched_count: nil,
              latest_reconciled: nil,
              oldest_unmatched: nil
            }
      }

      states = %{
        failed_ingest: failed_state,
        orphan_backlog: orphan_state,
        replay_outcomes: replay_state,
        reconcile_facts: reconcile_state,
        active_suppressions: suppression_state
      }

      any_current_read? = Enum.any?(Map.values(states), &(&1.status == :ready))

      observed_at =
        if any_current_read?, do: as_of, else: prior_observed_at(socket, same_scope?)

      displayed_window =
        if any_current_read?,
          do: %{started_at: DateTime.add(as_of, -window_hours, :hour), ended_at: as_of},
          else: socket.assigns[:health_window]

      {summary, states, suppression_count, observed_at, displayed_window}
    end
  end

  defp read_health_panel(read_fault, operation, read_fun, prior_value, prior_state, value?, as_of) do
    try do
      run_read_fault(read_fault, operation)
      value = read_fun.()

      if not value?.(value),
        do: raise(ArgumentError, "invalid result for operator read #{operation}")

      {value, %{status: :ready, checked_at: as_of}}
    rescue
      error ->
        if transient_read_error?(error) do
          if (not is_nil(prior_value) and prior_state) && prior_state.status in [:ready, :stale] do
            {prior_value, %{status: :stale, checked_at: prior_state.checked_at}}
          else
            {nil, %{status: :unavailable, checked_at: nil}}
          end
        else
          reraise(error, __STACKTRACE__)
        end
    end
  end

  defp prior_observed_at(socket, true), do: socket.assigns[:health_observed_at]
  defp prior_observed_at(_socket, _same_scope?), do: nil

  defp health_observation_cache_key(filter_params) do
    case blank_to_nil(filter_params["tenant_id"]) do
      nil ->
        nil

      tenant_id ->
        window_hours =
          parse_positive_integer(filter_params["window_hours"]) || @default_window_hours

        {tenant_id, window_hours}
    end
  end

  defp default_health_panel_states do
    Map.new(
      [:failed_ingest, :orphan_backlog, :replay_outcomes, :reconcile_facts, :active_suppressions],
      fn key ->
        {key, %{status: :unavailable, checked_at: nil}}
      end
    )
  end

  defp close_replay_modal(socket) do
    socket
    |> assign(:replay_modal_open?, false)
    |> assign(:replay_origin, nil)
    |> assign(:replay_focus_return_id, nil)
    |> assign(:replay_selected_target_id, default_replay_target_id(socket.assigns.replay_targets))
    |> assign(:replay_target_changed?, false)
    |> assign(:replay_dialog_feedback, nil)
    |> assign(:replay_review_scope, nil)
    |> assign(:replay_review_snapshot, nil)
    |> assign(:replay_review_id, nil)
    |> assign(:replay_review_consumed?, false)
    |> assign(:replay_pending?, false)
  end

  defp refresh_replay_review(socket, tenant_id, delivery_id) do
    with %{id: ^delivery_id, tenant_id: ^tenant_id} <-
           read_confirmation_delivery(socket, tenant_id, delivery_id),
         {:ok, replay_targets} <- read_confirmation_targets(socket, tenant_id, delivery_id) do
      prior_target_id = socket.assigns.replay_selected_target_id
      selected_target_id = reviewed_replay_selection(replay_targets, prior_target_id)

      feedback =
        if is_binary(prior_target_id) and is_nil(selected_target_id) and
             replay_targets.status in [:exact, :ambiguous] do
          RepairState.dialog_feedback(:review_changed)
        end

      target_changed? =
        socket.assigns.replay_target_changed? or
          (is_binary(prior_target_id) and is_nil(selected_target_id) and
             replay_targets.status in [:exact, :ambiguous])

      {:noreply,
       socket
       |> assign(:replay_targets, replay_targets)
       |> assign(:replay_selected_target_id, selected_target_id)
       |> assign(:replay_target_changed?, target_changed?)
       |> assign(:replay_review_snapshot, replay_review_snapshot(socket, replay_targets))
       |> assign(:replay_review_id, Ecto.UUID.generate())
       |> assign(:replay_review_consumed?, false)
       |> assign(:replay_pending?, false)
       |> assign(:replay_dialog_feedback, feedback)}
    else
      {:error, _reason} ->
        {:noreply, replay_dialog_failure(socket, :read_unavailable)}

      _other ->
        {:noreply, replay_dialog_failure(socket, :review_changed)}
    end
  end

  defp replay_dialog_failure(socket, reason) do
    socket
    |> assign(:replay_pending?, false)
    |> assign(:replay_dialog_feedback, RepairState.dialog_feedback(reason))
  end

  defp replay_review_scope(%{id: delivery_id, tenant_id: tenant_id}) do
    %{tenant_id: tenant_id, delivery_id: delivery_id}
  end

  defp replay_review_scope(_delivery), do: nil

  defp replay_review_scope_matches?(%{
         assigns: %{
           replay_review_scope: %{tenant_id: tenant_id, delivery_id: delivery_id},
           filter_params: %{"tenant_id" => tenant_id},
           selected_delivery: %{id: delivery_id, tenant_id: tenant_id}
         }
       }),
       do: true

  defp replay_review_scope_matches?(_socket), do: false

  defp reviewed_replay_selection(%{status: :exact, candidate: candidate}, prior_target_id) do
    if candidate.webhook_event_id == prior_target_id, do: prior_target_id, else: nil
  end

  defp reviewed_replay_selection(%{status: :ambiguous, candidates: candidates}, prior_target_id) do
    if Enum.any?(candidates, &(&1.webhook_event_id == prior_target_id)),
      do: prior_target_id,
      else: nil
  end

  defp reviewed_replay_selection(_replay_targets, _prior_target_id), do: nil

  defp replay_review_snapshot(socket, %{status: status, candidates: candidates})
       when status in [:exact, :ambiguous] do
    case socket.assigns.selected_delivery do
      %{id: delivery_id, tenant_id: tenant_id} ->
        %{tenant_id: tenant_id, delivery_id: delivery_id, status: status, candidates: candidates}

      _ ->
        nil
    end
  end

  defp replay_review_snapshot(_socket, _targets), do: nil

  defp select_frozen_replay_target(socket, value) do
    target_id = blank_to_nil(value)
    snapshot = socket.assigns[:replay_review_snapshot]

    if snapshot && Enum.any?(snapshot.candidates, &(&1.webhook_event_id == target_id)) do
      socket
      |> assign(:replay_selected_target_id, target_id)
      |> assign(:replay_target_changed?, false)
    else
      assign(socket, :replay_selected_target_id, nil)
    end
  end

  defp resolve_reviewed_replay_target(
         %{tenant_id: tenant_id, delivery_id: delivery_id, candidates: candidates},
         tenant_id,
         delivery_id,
         %{candidates: fresh_candidates},
         selected_target_id
       ) do
    selected = Enum.find(candidates, &(&1.webhook_event_id == selected_target_id))

    if candidates == fresh_candidates && selected,
      do: {:ok, selected},
      else: {:error, :review_changed}
  end

  defp resolve_reviewed_replay_target(_snapshot, _tenant_id, _delivery_id, _targets, _selected),
    do: {:error, :review_changed}

  defp preserve_replay_selection(
         %{status: :ambiguous, candidates: candidates},
         selected_target_id
       )
       when is_binary(selected_target_id) do
    if Enum.any?(candidates, &(&1.webhook_event_id == selected_target_id)) do
      selected_target_id
    else
      nil
    end
  end

  defp preserve_replay_selection(replay_targets, _selected_target_id),
    do: default_replay_target_id(replay_targets)

  defp default_replay_target_id(%{status: :exact, candidate: candidate}),
    do: candidate.webhook_event_id

  defp default_replay_target_id(_replay_targets), do: nil

  defp latest_replay([]), do: nil
  defp latest_replay(replay_history), do: List.last(replay_history)

  defp build_path(
         base_path,
         filter_params,
         delivery_id,
         _dark_chrome,
         support_state \\ default_support_state()
       ) do
    params =
      filter_params
      |> Map.merge(%{"delivery_id" => delivery_id})
      |> Map.merge(support_state_to_params(support_state))

    case FilterCommit.encode_query(params) do
      "" -> base_path
      query -> base_path <> "?" <> query
    end
  end

  # Full-detail path = the record's URL plus `full=1`, merged into the params map (not
  # appended) so it sorts with the other keys. build_path drops a nil id (and page=1);
  # we only add `full` when there is an id to attach it to.
  defp detail_path(base_path, filter_params, delivery_id, dark_chrome, full?) do
    filter_params =
      if full? and not is_nil(delivery_id),
        do: Map.put(filter_params, "full", "1"),
        else: filter_params

    build_path(base_path, filter_params, delivery_id, dark_chrome)
  end

  # Prev/next id within the loaded page, relative to the current selection. Returns nil
  # at the page edges (no wrap) and when there is no selection.
  defp neighbor_id(deliveries, %{id: id}, dir) do
    count = length(deliveries)

    case Enum.find_index(deliveries, &(&1.id == id)) do
      nil ->
        nil

      index ->
        case neighbor_index(index, dir, count) do
          nil -> nil
          neighbor -> deliveries |> Enum.at(neighbor) |> record_id()
        end
    end
  end

  defp neighbor_id(_deliveries, _selected, _dir), do: nil

  defp neighbor_index(index, "prev", _count) when index > 0, do: index - 1
  defp neighbor_index(index, "next", count) when index < count - 1, do: index + 1
  defp neighbor_index(_index, _dir, _count), do: nil

  defp record_id(%{id: id}), do: id
  defp record_id(_record), do: nil

  defp neighbor_path(
         dir,
         deliveries,
         selected_delivery,
         base_path,
         filter_params,
         dark_chrome,
         full?
       ) do
    case neighbor_id(deliveries, selected_delivery, dir) do
      nil -> nil
      id -> detail_path(base_path, filter_params, id, dark_chrome, full?)
    end
  end

  # "N of M" position across the whole result set (page offset + local index).
  defp record_position(deliveries, %{id: id}, page_meta) do
    with index when is_integer(index) <- Enum.find_index(deliveries, &(&1.id == id)),
         total when is_integer(total) <- Map.get(page_meta, :total_count) do
      page = Map.get(page_meta, :page, 1)
      per_page = Map.get(page_meta, :per_page, @deliveries_per_page)
      %{index: (page - 1) * per_page + index + 1, total: total}
    else
      _ -> nil
    end
  end

  defp record_position(_deliveries, _selected, _page_meta), do: nil

  defp navigate_record(socket, dir) do
    case neighbor_id(socket.assigns.deliveries, socket.assigns.selected_delivery, dir) do
      nil ->
        {:noreply, socket}

      id ->
        {:noreply,
         push_patch(socket,
           to:
             detail_path(
               socket.assigns.base_path,
               socket.assigns.filter_params,
               id,
               socket.assigns.dark_chrome,
               socket.assigns.full_detail?
             )
         )}
    end
  end

  # True when a target path points at the same location as the current URL — same path
  # and same query params (order-independent). Used to skip needless re-renders.
  defp same_location?(current_uri, target_path) do
    current = URI.parse(current_uri)
    target = URI.parse(target_path)

    # Entry URLs often omit window_hours while commit targets carry it, so both queries are
    # canonicalized (default window filled) before the comparison.
    (current.path || "/") == (target.path || "/") and
      canonical_location_query(current.query) == canonical_location_query(target.query)
  end

  defp canonical_location_query(query) do
    (query || "")
    |> URI.decode_query()
    |> FilterCommit.canonical_current_query()
    |> URI.decode_query()
  end

  defp build_path_with_view(
         base_path,
         filter_params,
         _dark_chrome,
         support_state \\ default_support_state()
       ) do
    filter_params_with_view = Map.put(filter_params, "view", "deliveries")
    build_path(base_path, filter_params_with_view, nil, false, support_state)
  end

  defp unmatched_events_path(base_path, filter_params, dark_chrome, support_summary) do
    support_state = %{
      focus: :orphan_backlog,
      event_id: orphan_backlog_event_id(support_summary),
      webhook_event_id: nil
    }

    build_path(
      base_path,
      Map.put(filter_params, "view", "deliveries"),
      nil,
      dark_chrome,
      support_state
    )
  end

  defp orphan_backlog_event_id(%{orphan_backlog: %{oldest: %{event_id: event_id}}})
       when is_binary(event_id),
       do: event_id

  defp orphan_backlog_event_id(_support_summary), do: nil

  defp exact_support_delivery_path(base_path, filter_params, dark_chrome, evidence, support_state) do
    case get_in(evidence || %{}, [:record, :delivery_id]) do
      delivery_id when is_binary(delivery_id) ->
        build_path(
          base_path,
          filter_params |> Map.put("view", "deliveries") |> Map.put("full", "1"),
          delivery_id,
          dark_chrome,
          support_state
        )

      _ ->
        nil
    end
  end

  defp pagination_path(base_path, filter_params, _dark_chrome, direction) do
    page = parse_positive_integer(filter_params["page"]) || 1

    next_page =
      case direction do
        :previous -> max(page - 1, 1)
        :next -> page + 1
      end

    filter_params =
      filter_params
      |> Map.put("page", Integer.to_string(next_page))
      |> Map.put("view", "deliveries")

    build_path(base_path, filter_params, nil, false)
  end

  defp cast_enum("", _allowed), do: nil

  defp cast_enum(value, allowed) when is_binary(value) do
    enum = String.to_existing_atom(value)

    if enum in allowed, do: enum, else: nil
  rescue
    ArgumentError -> nil
  end

  defp parse_positive_integer(value) when is_integer(value) and value > 0, do: value

  defp parse_positive_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {integer, ""} when integer > 0 -> integer
      _ -> nil
    end
  end

  defp parse_positive_integer(_value), do: nil

  defp normalize_page(params, defaults) do
    params
    |> Map.get("page", defaults["page"])
    |> parse_positive_integer()
    |> case do
      nil -> defaults["page"]
      page -> Integer.to_string(page)
    end
  end

  defp empty_page_meta do
    %{
      entries: [],
      total_count: 0,
      page: 1,
      per_page: @deliveries_per_page,
      total_pages: 0,
      has_previous?: false,
      has_next?: false
    }
  end

  defp page_meta_without_entries(page) when is_map(page), do: Map.delete(page, :entries)

  defp normalize_enum_filter(params, field, allowed, message) do
    value = normalize_string(Map.get(params, field, ""))

    cond do
      value == "" -> {"", nil}
      enum_string_allowed?(value, allowed) -> {value, nil}
      true -> {"", message}
    end
  end

  defp enum_string_allowed?(value, allowed) do
    Enum.any?(allowed, &(Atom.to_string(&1) == value))
  end

  defp normalize_window_filter(params, defaults) do
    raw_value = Map.get(params, "window_hours", defaults["window_hours"])
    raw_string = normalize_string(raw_value)

    case parse_positive_integer(raw_value) do
      integer when is_integer(integer) and integer <= @max_window_hours ->
        {Integer.to_string(integer), nil}

      # A blank window (key absent or present-but-empty) is "no window chosen", read as the
      # default exactly as Inbound does; only a non-blank invalid value is an error (D-13).
      _ when raw_string == "" ->
        {Integer.to_string(@default_window_hours), nil}

      _ ->
        {Integer.to_string(@default_window_hours), @window_filter_error}
    end
  end

  defp filter_error_map(entries) do
    entries
    |> Enum.reject(fn {_field, error} -> is_nil(error) end)
    |> Map.new()
  end

  defp normalize_string(value) when is_binary(value), do: String.trim(value)
  defp normalize_string(_value), do: ""

  defp default_support_state do
    %{focus: nil, event_id: nil, webhook_event_id: nil}
  end

  defp default_support_exact_evidence do
    %{tenant_id: nil, focus: nil, id: nil, status: :none, record: nil, checked_at: nil}
  end

  defp load_support_exact_evidence(socket, filter_params, support_state) do
    tenant_id = blank_to_nil(filter_params["tenant_id"])

    {focus, id, operation, read} =
      case support_state do
        %{focus: :failed_ingest, webhook_event_id: id} when is_binary(id) ->
          {:failed_ingest, id, :exact_failed_ingest,
           fn ->
             SupportSummary.get_webhook_event(tenant_id, id)
           end}

        %{focus: :orphan_backlog, event_id: id} when is_binary(id) ->
          {:orphan_backlog, id, :exact_unmatched_event,
           fn ->
             SupportSummary.get_unmatched_event(tenant_id, id)
           end}

        _ ->
          {nil, nil, nil, nil}
      end

    if is_nil(tenant_id) or is_nil(id) do
      default_support_exact_evidence()
    else
      prior = socket.assigns[:support_exact_evidence]

      same_request? =
        prior && prior.tenant_id == tenant_id && prior.focus == focus && prior.id == id

      try do
        run_read_fault(socket.assigns[:operator_read_fault], operation)
        record = read.()

        %{
          tenant_id: tenant_id,
          focus: focus,
          id: id,
          status: if(is_map(record), do: :ready, else: :not_found),
          record: record,
          checked_at: DateTime.utc_now()
        }
      rescue
        error ->
          if transient_read_error?(error) do
            if same_request? && prior.status in [:ready, :stale] && is_map(prior.record) do
              %{prior | status: :stale}
            else
              %{
                tenant_id: tenant_id,
                focus: focus,
                id: id,
                status: :unavailable,
                record: nil,
                checked_at: nil
              }
            end
          else
            reraise(error, __STACKTRACE__)
          end
      end
    end
  end

  defp normalize_support_state(params) do
    %{
      focus: normalize_support_focus(params["support_focus"]),
      event_id: blank_to_nil(params["support_event_id"]),
      webhook_event_id: blank_to_nil(params["support_webhook_event_id"])
    }
  end

  defp normalize_support_focus("failed_ingest"), do: :failed_ingest
  defp normalize_support_focus("orphan_backlog"), do: :orphan_backlog
  defp normalize_support_focus("replay_outcomes"), do: :replay_outcomes
  defp normalize_support_focus("reconcile_facts"), do: :reconcile_facts
  defp normalize_support_focus(_value), do: nil

  defp support_state_from_event(params) do
    %{
      focus: normalize_support_focus(params["focus"]),
      event_id: blank_to_nil(params["event_id"]),
      webhook_event_id: blank_to_nil(params["webhook_event_id"])
    }
  end

  defp support_state_to_params(%{
         focus: focus,
         event_id: event_id,
         webhook_event_id: webhook_event_id
       }) do
    %{
      "support_focus" => support_focus_param(focus),
      "support_event_id" => event_id,
      "support_webhook_event_id" => webhook_event_id
    }
  end

  defp support_focus_param(nil), do: nil
  defp support_focus_param(focus), do: Atom.to_string(focus)

  @undetermined_summary MailglassAdmin.Copy.undetermined_sentence()

  # The three summary buckets, counted by delivery class. When a group lacks the
  # lifecycle keys (an older core that returns the three-field shape), the class
  # cannot be read honestly, so the summary says so instead of printing counts.
  @doc false
  @spec delivery_summary(map()) ::
          {:undetermined, String.t()}
          | [{atom(), String.t(), non_neg_integer(), String.t()}]
  def delivery_summary(page_meta) do
    groups = Map.get(page_meta, :outcome_groups, [])

    if Enum.any?(groups, &(not Map.has_key?(&1, :bounced_at))) do
      {:undetermined, @undetermined_summary}
    else
      counts =
        Enum.reduce(groups, %{}, fn group, counts ->
          # One rule for the summary and the row marks: bucket by the delivery
          # class, which reads the lifecycle fields the outcome groups carry.
          bucket =
            case StatusMap.delivery_class(group) do
              :delivered -> :delivered
              class when class in [:failed, :delayed, :not_sent] -> :attention
              :sent -> :awaiting
            end

          Map.update(counts, bucket, group.count, &(&1 + group.count))
        end)

      [
        {:delivered, "Delivered", Map.get(counts, :delivered, 0),
         "Emails with a delivery report from the receiving server. Counts include all results for the applied provider, time window, and search."},
        {:attention, "Needs attention", Map.get(counts, :attention, 0),
         "Emails that failed, were delayed, or were not sent because the address is suppressed. Open a delivery to see what was recorded. Counts include all matching results."},
        {:awaiting, "Awaiting confirmation", Map.get(counts, :awaiting, 0),
         "Emails are queued or have been sent to the provider, but no delivery result has been recorded. A missing result does not mean delivery failed. Counts include all matching results."}
      ]
    end
  end

  attr(:page_meta, :map, required: true)

  # The summary takes screen space only when something needs action. Counts that cannot
  # be determined say so, because an empty space would read as "nothing is wrong".
  defp attention_summary(assigns) do
    assigns = assign(assigns, :summary, delivery_summary(assigns.page_meta))

    ~H"""
    <%= case @summary do %>
      <% {:undetermined, sentence} -> %>
        <section data-testid="operator-delivery-summary" class="mt-md">
          <p data-testid="operator-delivery-summary-undetermined" class="text-body text-secondary">
            {sentence}
          </p>
        </section>
      <% buckets -> %>
        <% {:attention, label, count, help} = List.keyfind(buckets, :attention, 0) %>
        <section :if={count > 0} data-testid="operator-delivery-summary" class="mt-md">
          <div id="delivery-summary-attention" class="flex items-center gap-xs">
            <Components.icon name="hero-exclamation-triangle" class="h-5 w-5 shrink-0 text-warning" />
            <p class="text-body font-bold text-base-content">
              {MailglassAdmin.Copy.attention_sentence(count)}
            </p>
            <Components.field_help id="delivery-summary-attention-help" label={label} text={help} />
          </div>
        </section>
    <% end %>
    """
  end

  defp page_subtitle(:overview),
    do: "Find email issues and inspect the records behind them."

  # The gloss under the Activity h1: the old word stays findable, and the screen says what
  # one row is (D-11). Activity is the screen's name; a row is still a delivery.
  defp page_subtitle(:deliveries),
    do: "Every email your app sent, one row per delivery."

  defp health_metric_count(nil, _metric), do: nil

  defp health_metric_count(summary, metric) do
    summary |> get_in([metric, :count]) |> normalize_stat_count()
  end

  defp normalize_stat_count(count) when is_integer(count), do: count
  defp normalize_stat_count(_count), do: nil

  defp health_window_copy(%{
         started_at: %DateTime{} = started_at,
         ended_at: %DateTime{} = ended_at
       }) do
    hours = div(DateTime.diff(ended_at, started_at, :second), 3_600)

    if rem(hours, 24) == 0 do
      days = div(hours, 24)
      "Last #{days} #{if days == 1, do: "day", else: "days"}"
    else
      "Last #{hours} hours"
    end
  end

  defp health_window_copy(_window), do: "Observation period unavailable"

  defp health_window_description(%{
         started_at: %DateTime{},
         ended_at: %DateTime{}
       }) do
    "Activity and recorded issues for this account during this period."
  end

  defp health_window_description(_window), do: "The observation period could not be loaded."

  defp health_filters(params) do
    default_filter_params()
    |> Map.merge(Map.take(params, ["tenant_id", "window_hours"]))
  end

  # Drill-in links for the delivery-absence card. The path carries only the
  # server-held Account, the finding's own window and a closed filter kind; the
  # card decides whether a link is eligible to show.
  defp absence_links(absence, queued, base_path, filter_params, dark_chrome) do
    [
      {:awaiting_report, absence_unconfirmed(absence), absence_stall_window(absence)},
      {:not_handed_off, queued_count(queued), queued_window(queued)}
    ]
    |> Enum.map(fn {kind, count, window} ->
      filters =
        health_filters(filter_params)
        |> Map.put("absence", absence_kind_string(kind))
        |> put_absence_window(window)

      %{kind: kind, path: build_path_with_view(base_path, filters, dark_chrome), count: count}
    end)
  end

  defp absence_kind_string(:awaiting_report), do: "awaiting_report"
  defp absence_kind_string(:not_handed_off), do: "not_handed_off"

  defp put_absence_window(filters, hours) when is_integer(hours) and hours > 0,
    do: Map.put(filters, "window_hours", Integer.to_string(hours))

  defp put_absence_window(filters, _hours), do: filters

  defp absence_unconfirmed(%{evidence: %{unconfirmed: n}}) when is_integer(n), do: n
  defp absence_unconfirmed(_absence), do: nil

  defp absence_stall_window(%{window: %{stall_lookback_hours: hours}}), do: hours
  defp absence_stall_window(_absence), do: nil

  defp queued_count(%{count: n}) when is_integer(n), do: n
  defp queued_count(_queued), do: nil

  defp queued_window(%{lookback_hours: hours}), do: hours
  defp queued_window(_queued), do: nil

  defp health_inbound_path(path, params, outcome \\ nil) do
    uri = URI.parse(path)
    query = URI.decode_query(uri.query || "") |> Map.put("window_hours", params["window_hours"])
    query = if outcome, do: Map.put(query, "outcome", Atom.to_string(outcome)), else: query
    URI.to_string(%{uri | query: URI.encode_query(query)})
  end

  defp health_issues(summary, activity, states, base_path, params, dark?, inbound_path) do
    params = health_filters(params)

    webhook_issues =
      [
        {:failed_ingest, "Failed webhook attempts",
         "Webhook events that failed processing or exhausted their retries. These failures affect delivery tracking; they are not failed emails.",
         "operator-overview-health-failures"},
        {:orphan_backlog, "Provider reports that match no email",
         "Webhook events that could not be linked to a delivery. Investigate them to fill gaps in delivery tracking.",
         "operator-overview-health-orphans"}
      ]
      |> Enum.map(fn {key, label, help, testid} ->
        %{
          count: health_metric_count(summary, key),
          label: label,
          help: help,
          testid: testid,
          surface: :deliveries,
          path: support_evidence_path(base_path, params, dark?, key, summary),
          stale?: states[key].status == :stale
        }
      end)

    groups = get_in(activity, [:deliveries, :outcome_groups]) || []

    delivery_issues =
      [
        {:failed, "Failed emails",
         "These emails did not get through: sending failed, or the provider reported a failure."},
        {:bounced, "Bounced emails",
         "The provider reported that these emails could not be delivered."},
        {:rejected, "Rejected emails", "The provider rejected these emails."},
        {:deferred, "Delayed emails",
         "The provider reported a temporary delivery delay. Delivery has not been confirmed."}
      ]
      |> Enum.map(fn {event, label, help} ->
        matching = Enum.filter(groups, &(health_delivery_card(&1) == event))
        count = Enum.reduce(matching, 0, &(&1.count + &2))

        # The Activity event filter matches the latest recorded event alone, so it is used
        # only when it opens exactly the emails this card counts. Two things make it not so.
        # Older records can have a failure status without a matching latest event: keep the
        # problem visible, and don't send that subset to an empty event filter. And an
        # email with the same latest event can be counted by another card or by none: a
        # confirmed delivery followed by a later deferral reads Delivered, so an event
        # filter on "deferred" would open it under the Delayed card.
        exact_filter? =
          Enum.all?(matching, &(&1.last_event_type == event)) and
            not Enum.any?(
              groups,
              &(&1.last_event_type == event and health_delivery_card(&1) != event)
            )

        destination =
          if exact_filter?,
            do: Map.put(params, "event", Atom.to_string(event)),
            else: params

        %{
          count: count,
          label: label,
          help: help,
          testid: "operator-health-deliveries-#{event}",
          surface: :deliveries,
          path: build_path_with_view(base_path, destination, dark?),
          stale?: states.delivery_activity.status == :stale
        }
      end)

    inbound_issues =
      if Map.has_key?(states, :inbound_activity) do
        [
          {:failed, "Failed inbound processing",
           "Mailbox processing ended in failure when these inbound emails were received. Open an email to inspect its error and any later recovery attempts."},
          {:no_match, "Unrouted inbound messages",
           "No mailbox routing rule matched these inbound emails when they were received."}
        ]
        |> Enum.map(fn {outcome, label, help} ->
          %{
            count: get_in(activity, [:inbound, :outcomes, outcome]),
            label: label,
            help: help,
            testid: "operator-health-inbound-#{outcome}",
            surface: :inbound,
            path: health_inbound_path(inbound_path, params, outcome),
            stale?: states.inbound_activity.status == :stale
          }
        end)
      else
        []
      end

    (delivery_issues ++ inbound_issues ++ webhook_issues)
    |> Enum.filter(&(is_integer(&1.count) and &1.count > 0))
  end

  # The Health delivery card an outcome group counts under, or nil when it is not a
  # problem. The delivery class decides whether it is one, the same rule the Activity
  # summary and the row marks use, so a bounce followed by an open still counts and a
  # confirmed delivery followed by a deferral does not. The card only names how it
  # failed: the latest failure event, else the durable bounce, else a plain failure.
  defp health_delivery_card(group) do
    case StatusMap.delivery_class(group) do
      :failed -> health_failure_card(group)
      :delayed -> :deferred
      _other -> nil
    end
  end

  defp health_failure_card(group) do
    case Map.get(group, :last_event_type) do
      event when event in [:bounced, :rejected, :failed] -> event
      _other -> if Map.get(group, :bounced_at), do: :bounced, else: :failed
    end
  end

  defp support_evidence_path(base_path, filter_params, dark_chrome, :orphan_backlog, summary) do
    unmatched_events_path(base_path, filter_params, dark_chrome, summary)
  end

  defp support_evidence_path(base_path, filter_params, dark_chrome, :failed_ingest, summary) do
    state = %{
      focus: :failed_ingest,
      event_id: nil,
      webhook_event_id: get_in(summary || %{}, [:failed_ingest, :latest, :webhook_event_id])
    }

    build_path(base_path, Map.put(filter_params, "view", "deliveries"), nil, dark_chrome, state)
  end

  defp support_evidence_path(base_path, filter_params, dark_chrome, focus, summary) do
    event_id =
      case focus do
        :replay_outcomes ->
          get_in(summary || %{}, [:replay_outcomes, :latest, :event_id])

        :reconcile_facts ->
          get_in(summary || %{}, [:reconcile_facts, :latest_reconciled, :event_id])

        _ ->
          nil
      end

    state = %{focus: focus, event_id: event_id, webhook_event_id: nil}
    build_path(base_path, Map.put(filter_params, "view", "deliveries"), nil, dark_chrome, state)
  end

  defp support_focus?(%{focus: focus}), do: not is_nil(focus)
  defp support_focus?(_support_state), do: false

  defp support_focus_title(%{focus: :orphan_backlog, event_id: id}) when is_binary(id),
    do: "Exact Account Event"

  defp support_focus_title(%{focus: :failed_ingest, webhook_event_id: id}) when is_binary(id),
    do: "Exact Account webhook"

  defp support_focus_title(%{focus: :orphan_backlog}), do: "Provider reports that match no email"
  defp support_focus_title(%{focus: :failed_ingest}), do: "Failure evidence"
  defp support_focus_title(%{focus: :replay_outcomes}), do: "Replay evidence"
  defp support_focus_title(%{focus: :reconcile_facts}), do: "Reconcile evidence"
  defp support_focus_title(_support_state), do: "Support evidence"

  defp support_focus_body(%{focus: :orphan_backlog, event_id: id}) when is_binary(id),
    do:
      "The requested Account Event is retained below. Its current Delivery relationship may mean it is no longer one of the provider reports that match no email."

  defp support_focus_body(%{focus: :failed_ingest, webhook_event_id: id}) when is_binary(id),
    do:
      "The selected webhook event is shown below with its current status. It may have changed since the failure was recorded."

  defp support_focus_body(%{focus: :orphan_backlog}),
    do:
      "Review provider webhooks mailglass received but has not linked to a delivery. These can arrive before the send record is visible, or with provider identifiers that need reconciliation."

  defp support_focus_body(%{focus: :failed_ingest}),
    do: "Review provider events mailglass could not process in the current support window."

  defp support_focus_body(%{focus: :replay_outcomes}),
    do: "Review the latest replay outcome and its recorded audit trail."

  defp support_focus_body(%{focus: :reconcile_facts}),
    do:
      "Review reconciliation facts that explain how provider reports that matched no email were linked."

  defp support_focus_body(_support_state),
    do: "Review account-scoped support facts from the current support window."

  defp blank_to_nil(value) when value in [nil, ""], do: nil
  defp blank_to_nil(value), do: value
end
