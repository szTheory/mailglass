defmodule MailglassDemo.PasswordResetScenarios do
  @moduledoc """
  Pure synthetic fixtures and the one screen composition for "a customer says the
  password reset never arrived", shared by the demo Storybook Flow story and the
  admin test build.

  Histories mirror `MailglassDemo.JourneySeed`, so the story and the running demo
  tell the same facts. `screen/1` composes the production search, summary, list,
  Quick view and Full detail components in the order the operator screen renders
  them; every verdict, status and next-step word comes from those components.
  """

  # The admin test build compiles this shared fixture source with the boundary
  # compiler enabled. Classify it as test support there, while keeping the demo
  # build independent of the boundary compiler.
  if Code.ensure_loaded?(Boundary) do
    use Boundary, top_level?: true, check: [in: false, out: false]
  end

  # Only the sigil: `use Phoenix.Component` would export a component registry, and
  # this module is a story composition, not an admin screen.
  import Phoenix.Component, only: [sigil_H: 2]

  alias MailglassAdmin.Components
  alias MailglassAdmin.Operator.DeliveriesList
  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.FiltersForm
  alias MailglassAdmin.Operator.QuickView
  alias MailglassAdmin.Operator.SuppressionCard
  alias MailglassAdmin.Operator.Timeline
  alias MailglassAdmin.OperatorLive

  @now ~U[2026-11-25 12:00:00Z]
  @tenant "northstar"
  @mailable "MailglassDemoWeb.Mailers.AccountMailer.password_reset"
  @subject "Reset your password"
  @list_path "/ops/mail?tenant_id=northstar&view=deliveries&window_hours=168"

  @variation_ids [
    :search_results,
    :quick_view_failed,
    :detail_typo_bounce,
    :detail_sent_no_report,
    :detail_nil_reason_bounce
  ]

  @doc "The flow's variation ids, in the order the story shows them."
  def variation_ids, do: @variation_ids

  @doc "Builds the `screen/1` assigns for one variation id."
  def flow(:search_results) do
    {delivery, _events} = typo_bounce()

    %{
      variation: :search_results,
      delivery: delivery,
      search: delivery.recipient,
      # The page shape `Mailglass.Operator.Deliveries.list_recent_deliveries_page/2`
      # returns for a search that matches this one row.
      page_meta: %{
        entries: [delivery],
        total_count: 1,
        page: 1,
        per_page: 20,
        total_pages: 1,
        has_previous?: false,
        has_next?: false,
        outcome_groups: [
          %{
            status: :sent,
            last_event_type: :bounced,
            delivery_confirmed: false,
            bounced_at: true,
            terminal: true,
            complained_at: nil,
            suppressed_at: nil,
            count: 1
          }
        ]
      },
      account_labels: MailglassDemo.Personas.account_labels()
    }
  end

  def flow(:quick_view_failed) do
    {delivery, _events} = typo_bounce()

    %{
      variation: :quick_view_failed,
      delivery: delivery,
      full_path: @list_path <> "&delivery_id=#{delivery.id}&full=1",
      close_path: @list_path,
      position: %{index: 1, total: 1},
      # What `Mailglass.Operator.ReplayTargets` answers for this history: provider
      # events with no stored webhook row to replay.
      replay_targets: %{status: :unavailable, reason: :missing_replay_linkage, candidates: []},
      account_labels: MailglassDemo.Personas.account_labels()
    }
  end

  def flow(:detail_typo_bounce), do: detail(:detail_typo_bounce, typo_bounce())
  def flow(:detail_sent_no_report), do: detail(:detail_sent_no_report, sent_no_report())
  def flow(:detail_nil_reason_bounce), do: detail(:detail_nil_reason_bounce, nil_reason_bounce())

  def flow(id) when is_atom(id),
    do: raise(ArgumentError, "unknown password reset flow variation #{id}")

  @doc "Renders one flow variation through the production operator components."
  def screen(%{variation: :search_results} = assigns) do
    assigns =
      Phoenix.Component.assign(
        assigns,
        :filter_form,
        Phoenix.Component.to_form(%{"search" => assigns.search}, as: :filters)
      )

    ~H"""
    <div data-testid="password-reset-flow" data-variation={@variation}>
      <main class="min-w-0 px-md py-lg md:px-lg md:py-xl">
        <div class="mx-auto min-w-0 max-w-7xl">
          <section data-testid="operator-filters" class="border-b border-base-300 pb-md">
            <Phoenix.Component.form for={@filter_form} id="operator-filters" class="grid gap-md">
              <FiltersForm.search_field form={@filter_form} committed_search={@search} />
            </Phoenix.Component.form>
          </section>

          <section
            data-testid="operator-delivery-summary"
            class="mt-md border-b border-base-300 pb-md"
          >
            <%= case OperatorLive.delivery_summary(@page_meta) do %>
              <% {:undetermined, sentence} -> %>
                <p
                  data-testid="operator-delivery-summary-undetermined"
                  class="text-body text-secondary"
                >
                  {sentence}
                </p>
              <% cards -> %>
                <div class="mg-delivery-summary-counts">
                  <Components.stat_card
                    :for={{key, label, count, help} <- cards}
                    id={"delivery-summary-#{key}"}
                    label={label}
                    value={count}
                    severity={if key == :attention and count > 0, do: :warning, else: :neutral}
                    severity_label={
                      if key == :attention and count > 0, do: "Needs attention", else: "Tracked"
                    }
                    compact
                  >
                    <:label_help>
                      <Components.field_help
                        id={"delivery-summary-#{key}-help"}
                        label={label}
                        text={help}
                      />
                    </:label_help>
                  </Components.stat_card>
                </div>
            <% end %>
          </section>

          <section data-testid="operator-master-detail" class="mt-6">
            <aside data-testid="operator-deliveries-list-card" class="min-w-0">
              <DeliveriesList.deliveries_list
                deliveries={@page_meta.entries}
                page_meta={@page_meta}
                account_labels={@account_labels}
                show_account?={false}
                data_state={:ready}
                filters_active?={true}
              />
            </aside>
          </section>
        </div>
      </main>
    </div>
    """
  end

  def screen(%{variation: :quick_view_failed} = assigns) do
    ~H"""
    <div data-testid="password-reset-flow" data-variation={@variation}>
      <QuickView.quick_view
        delivery={@delivery}
        account_labels={@account_labels}
        full_path={@full_path}
        close_path={@close_path}
        position={@position}
        replay_targets={@replay_targets}
        keyboard?={false}
      />
    </div>
    """
  end

  def screen(assigns) do
    ~H"""
    <div data-testid="password-reset-flow" data-variation={@variation}>
      <main class="min-w-0 px-md py-lg md:px-lg md:py-xl">
        <div class="mx-auto min-w-0 max-w-7xl">
          <div id={"delivery-detail-#{@delivery.id}"} data-region class="motion-reveal space-y-4">
            <DetailHeader.detail_header
              delivery={@delivery}
              account_labels={@account_labels}
              timeline_events={@timeline_events}
              timeline_state={:ready}
              suppression_state={@suppression_state}
              suppression_read_state={@suppression_read_state}
            />
            <Timeline.timeline timeline_events={@timeline_events} />
            <SuppressionCard.suppression_card
              suppression_state={@suppression_state}
              read_state={@suppression_read_state}
            />
          </div>
        </div>
      </main>
    </div>
    """
  end

  # The read succeeded and no suppression entry matches the address.
  defp detail(variation, {delivery, events}) do
    %{
      variation: variation,
      delivery: delivery,
      timeline_events: events,
      suppression_state: nil,
      suppression_read_state: :ready,
      account_labels: MailglassDemo.Personas.account_labels()
    }
  end

  # A bounce the provider classified as an invalid address.
  defp typo_bounce do
    sent_at = minutes_ago(36)
    bounced_at = minutes_ago(35)
    delivery = bounced_delivery(1, "pw-typo-bounce", sent_at, bounced_at)

    {delivery,
     [
       event(delivery, 11, :sent, sent_at, nil, "api"),
       event(delivery, 12, :bounced, bounced_at, :invalid, "webhook")
     ]}
  end

  # Handed to the provider, with no later provider report.
  defp sent_no_report do
    sent_at = minutes_ago(42)
    delivery = delivery(2, "pw-sent-no-report", :sent, sent_at, sent_at)

    {delivery, [event(delivery, 21, :sent, sent_at, nil, "api")]}
  end

  # A bounce the provider gave no reason for.
  defp nil_reason_bounce do
    sent_at = minutes_ago(25)
    bounced_at = minutes_ago(24)
    delivery = bounced_delivery(3, "pw-nil-reason-bounce", sent_at, bounced_at)

    {delivery,
     [
       event(delivery, 31, :sent, sent_at, nil, "api"),
       event(delivery, 32, :bounced, bounced_at, nil, "webhook")
     ]}
  end

  defp bounced_delivery(number, slug, sent_at, bounced_at) do
    %{
      delivery(number, slug, :bounced, sent_at, bounced_at)
      | bounced_at: bounced_at,
        terminal: true
    }
  end

  # The row shape the operator projection returns, with no lifecycle fact recorded.
  defp delivery(number, slug, last_event_type, inserted_at, last_event_at) do
    %{
      id: uuid(number),
      tenant_id: @tenant,
      mailable: @mailable,
      stream: :transactional,
      recipient: "#{slug}@northstar.example",
      subject: @subject,
      provider: "postmark",
      provider_message_id: "pm-jrn-#{slug}-001",
      status: :sent,
      last_event_type: last_event_type,
      delivery_confirmed: false,
      bounced_at: nil,
      terminal: false,
      delivered_at: nil,
      complained_at: nil,
      suppressed_at: nil,
      last_event_at: last_event_at,
      inserted_at: inserted_at
    }
  end

  # The row shape `Mailglass.Operator.Timeline.list_delivery_events/2` returns.
  defp event(delivery, number, type, occurred_at, reject_reason, source) do
    %{
      id: uuid(number),
      tenant_id: delivery.tenant_id,
      delivery_id: delivery.id,
      type: type,
      occurred_at: occurred_at,
      reject_reason: reject_reason,
      metadata: %{"provider" => delivery.provider, "source" => source},
      normalized_payload: %{"recipient" => delivery.recipient},
      inserted_at: occurred_at
    }
  end

  defp uuid(number) do
    suffix = number |> Integer.to_string() |> String.pad_leading(12, "0")
    "00000000-0000-4000-8000-" <> suffix
  end

  defp minutes_ago(minutes), do: DateTime.add(@now, -minutes, :minute)
end
