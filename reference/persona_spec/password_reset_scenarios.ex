defmodule MailglassDemo.PasswordResetScenarios do
  @moduledoc """
  Pure synthetic fixtures and the one screen composition for "a customer says the
  password reset never arrived", shared by the demo Storybook Flow story and the
  admin test build.

  Histories mirror `MailglassDemo.JourneySeed`, so the story and the running demo
  tell the same facts. `screen/1` composes the production Full detail components in
  the order the operator screen renders them; every verdict, status and next-step
  word comes from those components.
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

  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.SuppressionCard
  alias MailglassAdmin.Operator.Timeline

  @now ~U[2026-11-25 12:00:00Z]
  @tenant "northstar"
  @mailable "MailglassDemoWeb.Mailers.AccountMailer.password_reset"
  @subject "Reset your password"

  @variation_ids [:detail_typo_bounce]

  @doc "The flow's variation ids, in the order the story shows them."
  def variation_ids, do: @variation_ids

  @doc "Builds the `screen/1` assigns for one variation id."
  def flow(:detail_typo_bounce) do
    sent_at = minutes_ago(36)
    bounced_at = minutes_ago(35)

    delivery = %{
      id: "00000000-0000-4000-8000-000000000001",
      tenant_id: @tenant,
      mailable: @mailable,
      stream: :transactional,
      recipient: "pw-typo-bounce@northstar.example",
      subject: @subject,
      provider: "postmark",
      provider_message_id: "pm-jrn-pw-typo-bounce-001",
      status: :sent,
      last_event_type: :bounced,
      delivery_confirmed: false,
      bounced_at: bounced_at,
      terminal: true,
      delivered_at: nil,
      complained_at: nil,
      suppressed_at: nil,
      last_event_at: bounced_at,
      inserted_at: sent_at
    }

    detail(:detail_typo_bounce, delivery, [
      event(delivery, "00000000-0000-4000-8000-000000000011", :sent, sent_at, nil, "api"),
      event(
        delivery,
        "00000000-0000-4000-8000-000000000012",
        :bounced,
        bounced_at,
        :invalid,
        "webhook"
      )
    ])
  end

  def flow(id) when is_atom(id),
    do: raise(ArgumentError, "unknown password reset flow variation #{id}")

  @doc "Renders one flow variation through the production Full detail components."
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
  defp detail(variation, delivery, events) do
    %{
      variation: variation,
      delivery: delivery,
      timeline_events: events,
      suppression_state: nil,
      suppression_read_state: :ready,
      account_labels: MailglassDemo.Personas.account_labels()
    }
  end

  # The row shape `Mailglass.Operator.Timeline.list_delivery_events/2` returns.
  defp event(delivery, id, type, occurred_at, reject_reason, source) do
    %{
      id: id,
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

  defp minutes_ago(minutes), do: DateTime.add(@now, -minutes, :minute)
end
