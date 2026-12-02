defmodule MailglassAdmin.Operator.QuickView do
  @moduledoc """
  In-context "Quick view" of one delivery — the peek layer of the operator
  inspection flow ("what happened, at a glance").

  A URL-driven overlay (`?delivery_id=` with no `full`): a right slide-over pane on
  desktop, a bottom sheet on mobile (positioning in the shared app stylesheet
  via `.mg-detail-panel`). It answers why: the verdict, the recorded cause and the
  next step, from the same verdict and the same record reads (event timeline and
  suppression match) that Full detail uses. The evidence itself — the timeline, the
  suppression card and replay history — lives one step deeper in Full detail
  (`&full=1`), reached via "Open full detail".

  Cloned from `MailglassAdmin.Operator.ReplayModal`'s zero-hook overlay skeleton
  (scrim + `role="dialog"` panel, `phx-window-keydown` Escape, `JS.hide` exit,
  focus-trap sentinels), differing in that it is URL-driven and edge-anchored.
  """

  use Phoenix.Component

  alias MailglassAdmin.Components
  alias MailglassAdmin.Copy
  alias MailglassAdmin.Operator.Accounts
  alias MailglassAdmin.Operator.ReplayAction
  alias MailglassAdmin.Operator.VerdictEvidence
  alias Phoenix.LiveView.JS

  attr(:delivery, :map, default: nil)
  attr(:detail_error, :atom, default: nil)
  attr(:account_labels, :map, default: %{})
  attr(:replay_targets, :map, default: nil)
  attr(:replay_command_feedback, :string, default: nil)
  attr(:full_path, :string, required: true)
  attr(:close_path, :string, required: true)
  attr(:previous_path, :string, default: nil)
  attr(:next_path, :string, default: nil)
  attr(:position, :map, default: nil)
  attr(:keyboard?, :boolean, default: true)
  attr(:focus_return_id, :string, default: nil)
  # The record reads the verdict takes its cause from. The :not_loaded defaults mean a
  # caller that made no read gets no cause and no no-reason sentence.
  attr(:timeline_events, :list, default: [])
  attr(:timeline_state, :atom, default: :not_loaded)
  attr(:suppression_state, :map, default: nil)
  attr(:suppression_read_state, :atom, default: :not_loaded)

  def quick_view(assigns) do
    assigns = assign(assigns, :verdict, verdict(assigns))

    ~H"""
    <div id="operator-quick-view-overlay" class="mg-detail-overlay">
      <.link
        patch={@close_path}
        aria-hidden="true"
        tabindex="-1"
        data-testid="operator-quick-view-scrim"
        class="motion-tab-swap mg-layer-overlay-scrim mg-overlay-scrim mg-overscroll-contain fixed inset-0 block"
      ></.link>
      <div
        id="operator-quick-view"
        data-testid="operator-quick-view"
        role="dialog"
        aria-modal="true"
        aria-labelledby="operator-quick-view-title"
        tabindex="0"
        phx-hook="ModalFocusTrap"
        phx-window-keydown={if @keyboard?, do: "detail_key", else: nil}
        class="mg-detail-panel motion-overlay mg-layer-overlay-panel border-l border-base-300 bg-base-100 p-lg shadow-overlay"
        phx-remove={
          JS.hide(
            time: 150,
            transition: {"ease-out duration-150", "opacity-100", "opacity-0 translate-y-1"}
          )
        }
      >
        <span tabindex="0" aria-hidden="true" data-focus-trap="start"></span>

        <div class="flex flex-wrap items-center justify-between gap-sm border-b border-base-300 pb-sm">
          <h2 id="operator-quick-view-title" class="text-body font-bold text-base-content">
            Quick view
          </h2>
          <div class="flex items-center gap-xs">
            <.nav_button dir="prev" path={@previous_path} label="Previous delivery">
              <Components.icon name="hero-chevron-down" class="h-4 w-4 rotate-90" />
            </.nav_button>
            <span
              :if={@position}
              aria-live="polite"
              class="px-xs text-label tabular-nums text-secondary"
            >
              {@position.index} of {@position.total}
            </span>
            <.nav_button dir="next" path={@next_path} label="Next delivery">
              <Components.icon name="hero-chevron-down" class="h-4 w-4 -rotate-90" />
            </.nav_button>
            <.link
              id="operator-quick-view-close"
              patch={@close_path}
              data-testid="operator-detail-back"
              aria-label="Close quick view"
              class="mg-focus-ring btn btn-ghost min-h-11 min-w-11 ml-xs"
            >
              <Components.icon name="hero-x-circle" class="h-5 w-5" />
            </.link>
          </div>
        </div>

        <%= cond do %>
          <% @detail_error -> %>
            <div data-testid="operator-quick-view-error" class="mt-md flex items-start gap-sm">
              <Components.icon
                name="hero-exclamation-circle"
                class="mt-xs h-5 w-5 shrink-0 text-error"
              />
              <p class="text-body text-base-content">
                {detail_error_copy(@detail_error)}
              </p>
              <button
                :if={@detail_error == :unavailable}
                type="button"
                phx-click="retry_details"
                class="btn btn-ghost min-h-11"
              >
                Retry details
              </button>
            </div>
          <% @delivery -> %>
            <div class="mt-md space-y-md">
              <Components.message_identity
                heading_tag="h3"
                subject={Map.get(@delivery, :subject)}
                recipient={@delivery.recipient}
                status={Components.delivery_display_status(@delivery)}
                delivery_row={@delivery}
                context={:delivery}
                id="delivery-quick-outcome"
              />
              <Components.delivery_verdict
                form={:line}
                id="delivery-quick-verdict"
                verdict={@verdict}
              />
              <button
                :if={@verdict.unread?}
                type="button"
                phx-click="retry_details"
                data-testid="operator-quick-view-retry"
                class="btn btn-ghost min-h-11"
              >
                Retry details
              </button>
              <p class="text-label text-secondary">
                Updated <Components.timestamp at={@delivery.last_event_at} />
              </p>
              <p :if={Components.latest_event_differs?(@delivery)} class="text-label text-secondary">
                Latest event: {event_label(@delivery.last_event_type)}
              </p>

              <dl class="grid min-w-0 gap-md text-body text-secondary sm:grid-cols-2 [&>div]:min-w-0 [&_dd]:[overflow-wrap:anywhere]">
                <div>
                  <dt class="text-label font-bold">Account</dt>
                  <dd
                    class="mt-xs text-base-content"
                    title={Accounts.title(@delivery.tenant_id, @account_labels)}
                  >
                    {Accounts.label(@delivery.tenant_id, @account_labels)}
                  </dd>
                </div>
                <div>
                  <dt class="text-label font-bold">Provider</dt>
                  <dd class="mt-xs text-base-content">
                    {provider_label(@delivery.provider)}
                  </dd>
                </div>
              </dl>
              <Components.technical_details collapsible={false} id="operator-quick-technical">
                <div>
                  <dt class="text-label font-bold text-secondary">Delivery ID</dt>
                  <dd class="mt-xs">
                    <Components.copy_value value={@delivery.id} label="Delivery ID" />
                  </dd>
                </div>
              </Components.technical_details>
              <ReplayAction.replay_action
                replay_targets={@replay_targets}
                origin="quick_view"
                button_id="operator-quick-view-replay-open-btn"
                replay_command_feedback={@replay_command_feedback}
              />
            </div>
        <% end %>

        <div :if={@delivery} class="mt-lg border-t border-base-300 pt-md">
          <.link
            patch={@full_path}
            data-testid="operator-quick-view-full"
            class="mg-focus-ring btn btn-primary min-h-11 px-md"
          >
            Open full detail <Components.icon name="hero-arrow-right" class="ml-xs h-4 w-4" />
          </.link>
        </div>

        <span tabindex="0" aria-hidden="true" data-focus-trap="end"></span>
      </div>
    </div>
    """
  end

  defp verdict(%{delivery: nil}), do: nil

  defp verdict(assigns) do
    evidence =
      VerdictEvidence.from_reads(
        assigns.timeline_state,
        assigns.timeline_events,
        assigns.suppression_read_state,
        assigns.suppression_state
      )

    Copy.delivery_verdict(assigns.delivery, evidence)
  end

  attr(:dir, :string, required: true)
  attr(:path, :string, default: nil)
  attr(:label, :string, required: true)
  slot(:inner_block, required: true)

  defp nav_button(%{path: nil} = assigns) do
    ~H"""
    <span
      tabindex="-1"
      title={@label}
      data-testid={"operator-quick-view-#{@dir}"}
      class="btn btn-ghost min-h-11 min-w-11 cursor-not-allowed opacity-40"
    >
      <span class="sr-only">{@label} unavailable</span>
      {render_slot(@inner_block)}
    </span>
    """
  end

  defp nav_button(assigns) do
    ~H"""
    <.link
      patch={@path}
      data-testid={"operator-quick-view-#{@dir}"}
      aria-label={@label}
      title={@label}
      class="mg-focus-ring btn btn-ghost min-h-11 min-w-11"
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  defp event_label(nil), do: "Unavailable"

  defp event_label(value) do
    value
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp provider_label(nil), do: "Unavailable"
  defp provider_label(value), do: String.upcase(value)

  defp detail_error_copy(:invalid_id),
    do: "This delivery link is invalid. Return to Activity and open a listed record."

  defp detail_error_copy(:not_found),
    do: "This delivery is not available in the selected Account. Return to Activity to continue."

  defp detail_error_copy(:unavailable),
    do: "Delivery details are temporarily unavailable. Try again or return to Activity."

  defp detail_error_copy(_),
    do: "Delivery details are unavailable. Return to Activity to continue."
end
