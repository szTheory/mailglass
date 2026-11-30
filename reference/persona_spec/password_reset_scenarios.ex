defmodule MailglassDemo.PasswordResetScenarios do
  @moduledoc """
  Pure synthetic fixtures and the one screen composition for "a customer says the
  password reset never arrived", shared by the demo Storybook Flow story and the
  admin test build.

  Histories mirror `MailglassDemo.JourneySeed`, so the story and the running demo
  tell the same events, reasons and timings; the addresses and ids here read like a
  real customer's. `screen/1` renders the production operator screen itself,
  navigation and layout included, with these fixtures as its state. Nothing here
  re-composes the screen, so a flow cannot drift from the app.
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

  alias MailglassAdmin.Operator.ResultsStatus
  alias MailglassAdmin.OperatorLive

  @now ~U[2026-11-25 12:00:00Z]
  @tenant "northstar"
  @mailable "MailglassDemoWeb.Mailers.AccountMailer.password_reset"
  @subject "Reset your password"
  @base_path "/ops/mail"
  # What `Mailglass.Operator.ReplayTargets` answers for these histories: provider
  # events with no stored webhook row to replay.
  @replay_targets %{status: :unavailable, reason: :missing_replay_linkage, candidates: []}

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
      page_meta: page_meta(delivery),
      account_labels: MailglassDemo.Personas.account_labels()
    }
  end

  # The Quick view reads the same record facts Full detail does.
  def flow(:quick_view_failed), do: detail(:quick_view_failed, typo_bounce())

  def flow(:detail_typo_bounce), do: detail(:detail_typo_bounce, typo_bounce())
  def flow(:detail_sent_no_report), do: detail(:detail_sent_no_report, sent_no_report())
  def flow(:detail_nil_reason_bounce), do: detail(:detail_nil_reason_bounce, nil_reason_bounce())

  def flow(id) when is_atom(id),
    do: raise(ArgumentError, "unknown password reset flow variation #{id}")

  @doc "Renders one flow variation as the whole production operator screen."
  def screen(assigns) do
    assigns = Phoenix.Component.assign(assigns, :operator, operator_assigns(Map.new(assigns)))

    ~H"""
    <div data-testid="password-reset-flow" data-variation={@variation}>
      {OperatorLive.render(@operator)}
    </div>
    """
  end

  # The screen's own mount defaults, so a new assign never has to be repeated here,
  # with this flow's state laid over them.
  defp operator_assigns(%{variation: variation, delivery: delivery} = flow) do
    {:ok, socket} = OperatorLive.mount(%{}, %{}, %Phoenix.LiveView.Socket{})
    defaults = socket.assigns

    filter_params =
      Map.merge(defaults.filter_params, %{
        "tenant_id" => @tenant,
        "search" => delivery.recipient
      })

    accounts =
      for {id, label} <- Enum.sort(flow.account_labels), do: %{id: id, label: label}

    defaults
    |> Map.merge(%{
      __changed__: nil,
      flash: %{},
      view: :deliveries,
      base_path: @base_path,
      page_uri: @base_path <> "?tenant_id=#{@tenant}&view=deliveries",
      preview_path: "/dev/mail",
      selected_tenant_id: @tenant,
      tenant_state: :selected,
      tenant_options: accounts,
      account_labels: flow.account_labels,
      provider_options: [delivery.provider],
      filter_params: filter_params,
      filter_form: Phoenix.Component.to_form(filter_params, as: :filters),
      deliveries: [delivery],
      deliveries_page_meta: page_meta(delivery),
      deliveries_loaded_at: @now,
      # What the screen announces to a screen reader once this one result settles.
      results_status_text:
        ResultsStatus.text(%{
          collection: :deliveries,
          state: :ready,
          count: 1,
          filters_active?: true
        })
    })
    |> Map.merge(record_state(variation, flow))
  end

  # The list alone, with no record open.
  defp record_state(:search_results, _flow), do: %{}

  # The Quick view over the list, from the selected record's reads.
  defp record_state(:quick_view_failed, flow), do: selected_record(flow)

  # Full detail.
  defp record_state(_variation, flow) do
    Map.merge(selected_record(flow), %{
      full_detail?: true,
      support_summary: quiet_support_summary()
    })
  end

  # What the screen loads for a selected record, in either view.
  defp selected_record(flow) do
    %{
      selected_delivery: flow.delivery,
      timeline_events: flow.timeline_events,
      suppression_state: flow.suppression_state,
      suppression_read_state: flow.suppression_read_state,
      replay_targets: @replay_targets
    }
  end

  # The page shape `Mailglass.Operator.Deliveries.list_recent_deliveries_page/2`
  # returns for a search that matches this one row.
  defp page_meta(delivery) do
    %{
      entries: [delivery],
      total_count: 1,
      page: 1,
      per_page: 20,
      total_pages: 1,
      has_previous?: false,
      has_next?: false,
      outcome_groups: [
        %{
          status: delivery.status,
          last_event_type: delivery.last_event_type,
          delivery_confirmed: delivery.delivery_confirmed,
          bounced_at: if(delivery.bounced_at, do: true),
          terminal: if(delivery.terminal, do: true),
          complained_at: nil,
          suppressed_at: nil,
          count: 1
        }
      ]
    }
  end

  # An Account with no failed ingest, unmatched report or replay in the window.
  defp quiet_support_summary do
    %{
      failed_ingest: %{count: 0, latest: nil},
      orphan_backlog: %{count: 0, oldest: nil, oldest_age_seconds: nil},
      replay_outcomes: %{counts: %{failed: 0, noop: 0, replayed: 0}, latest: nil},
      reconcile_facts: %{reconciled_count: 0, still_unmatched_count: 0, latest_reconciled: nil}
    }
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

    delivery =
      bounced_delivery(
        %{
          id: "01a21272-c080-79e8-9a7f-770d9106fd28",
          recipient: "priya.raman@northstar.example",
          provider_message_id: "96a2c877-3e13-4f7e-9197-31662b5e803b"
        },
        sent_at,
        bounced_at
      )

    {delivery,
     [
       event(delivery, "01a21272-c080-715c-9ea3-25a65e19cbae", :sent, sent_at, nil, "api"),
       event(
         delivery,
         "01a21273-aae0-7302-b82b-d36cb9d21f6b",
         :bounced,
         bounced_at,
         :invalid,
         "webhook"
       )
     ]}
  end

  # Handed to the provider, with no later provider report.
  defp sent_no_report do
    sent_at = minutes_ago(42)

    identity = %{
      id: "01a2126d-4240-7db7-9f1a-dbc60926f696",
      recipient: "daniel.okafor@northstar.example",
      provider_message_id: "1ba41681-60ad-4592-b1ff-2d3c425c8d99"
    }

    delivery = delivery(identity, :sent, sent_at, sent_at)

    {delivery,
     [event(delivery, "01a2126d-4240-76ab-af0d-7c1c1e21862a", :sent, sent_at, nil, "api")]}
  end

  # A bounce the provider gave no reason for.
  defp nil_reason_bounce do
    sent_at = minutes_ago(25)
    bounced_at = minutes_ago(24)

    delivery =
      bounced_delivery(
        %{
          id: "01a2127c-d2a0-7e78-893f-57fd14c1604d",
          recipient: "lena.hoffmann@northstar.example",
          provider_message_id: "19bdd0b6-cc60-45d3-9cbe-54014c2b54b9"
        },
        sent_at,
        bounced_at
      )

    {delivery,
     [
       event(delivery, "01a2127c-d2a0-78a1-98a8-902073fec8df", :sent, sent_at, nil, "api"),
       event(delivery, "01a2127d-bd00-7f50-b947-aaeb26c57d21", :bounced, bounced_at, nil, "webhook")
     ]}
  end

  defp bounced_delivery(identity, sent_at, bounced_at) do
    %{
      delivery(identity, :bounced, sent_at, bounced_at)
      | bounced_at: bounced_at,
        terminal: true
    }
  end

  # The row shape the operator projection returns, with no lifecycle fact recorded.
  defp delivery(identity, last_event_type, inserted_at, last_event_at) do
    %{
      id: identity.id,
      tenant_id: @tenant,
      mailable: @mailable,
      stream: :transactional,
      recipient: identity.recipient,
      subject: @subject,
      provider: "postmark",
      provider_message_id: identity.provider_message_id,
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
