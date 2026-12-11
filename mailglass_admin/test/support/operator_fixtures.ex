defmodule MailglassAdmin.TestSupport.OperatorFixtures do
  @moduledoc false

  import Ecto.Query

  alias Mailglass.Events.Event
  alias Mailglass.IdempotencyKey
  alias MailglassInbound.InboundRecords.InboundEvidence
  alias Mailglass.Outbound.Delivery
  alias MailglassAdmin.TestRepo
  alias Mailglass.Webhook.WebhookEvent

  @tenant_id "browser-tenant"
  @reader_faults_key {__MODULE__, :reader_faults}
  @absence_reader_key {__MODULE__, :absence_reader}

  def seed_browser_scenario!(opts \\ []) do
    reset!()

    selected_delivery =
      insert_delivery!(%{
        recipient: "browser-selected@example.com",
        provider: "postmark",
        provider_message_id: "pm_browser_selected",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(1),
        mailable: "Mailglass.Example.BrowserMailer"
      })

    insert_event!(selected_delivery, %{
      type: :sent,
      occurred_at: hours_ago(3),
      metadata: %{provider: "postmark", source: "api"}
    })

    insert_event!(selected_delivery, %{
      type: :delivered,
      occurred_at: hours_ago(2),
      metadata: %{provider: "postmark", source: "webhook"}
    })

    insert_suppression!(%{
      tenant_id: @tenant_id,
      address: selected_delivery.recipient,
      scope: :address,
      reason: :manual,
      source: "ops:review"
    })

    exact_delivery =
      insert_delivery!(%{
        recipient: "browser-exact@example.com",
        provider: "postmark",
        provider_message_id: "pm_browser_exact",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(2),
        mailable: "Mailglass.Example.BrowserMailer"
      })

    exact_webhook =
      insert_webhook_event!(%{
        provider_event_id: "browser-exact-delivery",
        raw_payload: raw_postmark_payload("pm_browser_exact", 901)
      })

    insert_linked_event!(exact_delivery, exact_webhook, "browser-exact-child")

    ambiguous_delivery =
      insert_delivery!(%{
        recipient: "browser-ambiguous@example.com",
        provider: "postmark",
        provider_message_id: "pm_browser_ambiguous",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(2),
        mailable: "Mailglass.Example.BrowserMailer"
      })

    ambiguous_first =
      insert_webhook_event!(%{
        provider_event_id: "browser-ambiguous-delivery-1",
        raw_payload: raw_postmark_payload("pm_browser_ambiguous", 902)
      })

    ambiguous_second =
      insert_webhook_event!(%{
        provider_event_id: "browser-ambiguous-delivery-2",
        raw_payload: raw_postmark_payload("pm_browser_ambiguous", 903)
      })

    insert_linked_event!(ambiguous_delivery, ambiguous_first, "browser-ambiguous-child-1")
    insert_linked_event!(ambiguous_delivery, ambiguous_second, "browser-ambiguous-child-2")

    noop_delivery =
      insert_delivery!(%{
        recipient: "browser-noop@example.com",
        provider: "postmark",
        provider_message_id: "pm_browser_noop",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(2),
        mailable: "Mailglass.Example.BrowserMailer"
      })

    noop_webhook =
      insert_webhook_event!(%{
        provider_event_id: "browser-noop-delivery",
        raw_payload: raw_postmark_payload("pm_browser_noop", 904)
      })

    insert_linked_event!(noop_delivery, noop_webhook, "browser-noop-child")

    insert_event!(noop_delivery, %{
      type: :delivered,
      idempotency_key:
        IdempotencyKey.for_webhook_event(:postmark, "Delivery:904:2026-05-01T00:00:00Z", 0),
      metadata:
        linked_replay_metadata(
          noop_webhook,
          "Delivery:904:2026-05-01T00:00:00Z",
          noop_delivery.provider_message_id
        )
    })

    insert_delivery!(%{
      recipient: "browser-other@example.com",
      provider: "sendgrid",
      provider_message_id: "sg_browser_other",
      status: :failed,
      last_event_type: :failed,
      last_event_at: hours_ago(6),
      mailable: "Mailglass.Example.BrowserMailer"
    })

    insert_delivery!(%{
      recipient: "browser-suppressed@example.com",
      provider: "postmark",
      provider_message_id: "pm_browser_suppressed",
      status: :suppressed,
      last_event_type: :suppressed,
      last_event_at: hours_ago(8),
      mailable: "Mailglass.Example.BrowserMailer"
    })

    seed_inbound_matrix!()

    if Keyword.get(opts, :deny_reveal?, true) do
      seed_deny_reveal_inbound!()
    end

    %{
      tenant_id: @tenant_id,
      selected_recipient: selected_delivery.recipient
    }
  end

  # Narrow test-only mutation used by the connected Phase 170 stale-confirm
  # case: make the reviewed durable route binding differ before confirmation.
  def mutate_phase170_stale_replay!(record_id) when is_binary(record_id) do
    with {:ok, record_id} <- Ecto.UUID.cast(record_id),
         %InboundEvidence{} = evidence <-
           TestRepo.one(
             from(evidence in InboundEvidence,
               where:
                 evidence.tenant_id == ^@tenant_id and
                   evidence.inbound_record_id == ^record_id,
               limit: 1
             )
           ) do
      verification_facts =
        Map.put(evidence.verification_facts, "mailglass_execution_route", %{
          "status" => "no_match"
        })

      updated =
        TestRepo.update!(Ecto.Changeset.change(evidence, verification_facts: verification_facts))

      %{record_id: record_id, evidence_id: updated.id}
    else
      _ -> raise ArgumentError, "unsupported Phase 170 replay mutation"
    end
  end

  def seed_phase169_scenario! do
    reset!()

    recent =
      for index <- 1..21 do
        insert_delivery!(%{
          recipient: "phase169-#{index}@example.com",
          provider: "postmark",
          provider_message_id: "pm_phase169_#{index}",
          status: :sent,
          last_event_type: :delivered,
          last_event_at: hours_ago(index),
          inserted_at: hours_ago(index + 1),
          mailable: "Mailglass.Example.BrowserMailer"
        })
      end

    target =
      insert_delivery!(%{
        recipient: "phase169-exact@example.com",
        provider: "postmark",
        provider_message_id: "pm_phase169_exact",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(200),
        inserted_at: hours_ago(201),
        mailable: "Mailglass.Example.BrowserMailer"
      })

    webhook =
      insert_webhook_event!(%{
        provider_event_id: "phase169-exact-delivery",
        status: :dead,
        raw_payload: raw_postmark_payload("pm_phase169_exact", 16901),
        received_at: hours_ago(1)
      })

    insert_linked_event!(target, webhook, "phase169-exact-child")

    %{
      tenant_id: @tenant_id,
      delivery_id: target.id,
      webhook_event_id: webhook.id,
      listed_delivery_ids: Enum.map(recent, & &1.id)
    }
  end

  @doc """
  Seeds the Phase 182 "password reset never arrived" journey on `"browser-tenant"`.

  Nine password-reset deliveries, one per history an operator has to read, each with
  its own reserved `pw-<case>@example.com` recipient so a search isolates it. Rows
  are written the way production writes them: module-only `mailable`, lifecycle
  columns set the way the projector sets them. One row carries `Module.function`
  (the seeded plain-name case). Returns `%{tenant_id:, ids: %{case => delivery_id}}`.
  """
  def seed_phase182_journey! do
    reset!()

    account = "MailglassAdmin.Fixtures.AccountMailer"

    sent_no_report =
      journey_delivery!(:sent_no_report, 5, %{
        mailable: account <> ".password_reset",
        status: :sent,
        last_event_type: :sent
      })

    insert_event!(sent_no_report, %{type: :sent, occurred_at: hours_ago(5)})

    bounce =
      journey_delivery!(:bounce, 6, %{
        last_event_type: :bounced,
        bounced_at: hours_ago(6),
        terminal: true
      })

    insert_event!(bounce, %{type: :sent, occurred_at: hours_ago(7)})
    insert_event!(bounce, %{type: :bounced, occurred_at: hours_ago(6), reject_reason: :invalid})

    bounce_then_open =
      journey_delivery!(:bounce_then_open, 3, %{
        last_event_type: :opened,
        bounced_at: hours_ago(5),
        terminal: true
      })

    insert_event!(bounce_then_open, %{type: :sent, occurred_at: hours_ago(6)})

    insert_event!(bounce_then_open, %{
      type: :bounced,
      occurred_at: hours_ago(5),
      reject_reason: :invalid
    })

    insert_event!(bounce_then_open, %{type: :opened, occurred_at: hours_ago(3)})

    nil_reason_bounce =
      journey_delivery!(:nil_reason_bounce, 8, %{
        last_event_type: :bounced,
        bounced_at: hours_ago(8),
        terminal: true
      })

    insert_event!(nil_reason_bounce, %{type: :sent, occurred_at: hours_ago(9)})

    insert_event!(nil_reason_bounce, %{
      type: :bounced,
      occurred_at: hours_ago(8),
      reject_reason: nil
    })

    deferred = journey_delivery!(:deferred, 4, %{last_event_type: :deferred})
    insert_event!(deferred, %{type: :sent, occurred_at: hours_ago(5)})
    insert_event!(deferred, %{type: :deferred, occurred_at: hours_ago(4)})

    suppressed =
      journey_delivery!(:suppressed, 9, %{
        last_event_type: :suppressed,
        suppressed_at: hours_ago(9),
        terminal: true
      })

    insert_event!(suppressed, %{type: :suppressed, occurred_at: hours_ago(9)})

    insert_suppression!(%{
      tenant_id: @tenant_id,
      address: suppressed.recipient,
      scope: :address,
      reason: :hard_bounce,
      source: "webhook:postmark"
    })

    complained =
      journey_delivery!(:complained, 10, %{
        last_event_type: :complained,
        complained_at: hours_ago(10),
        terminal: true
      })

    insert_event!(complained, %{type: :sent, occurred_at: hours_ago(11)})
    insert_event!(complained, %{type: :complained, occurred_at: hours_ago(10)})

    delivered =
      journey_delivery!(:delivered, 2, %{
        last_event_type: :delivered,
        delivered_at: hours_ago(2),
        terminal: true
      })

    insert_event!(delivered, %{type: :sent, occurred_at: hours_ago(3)})
    insert_event!(delivered, %{type: :delivered, occurred_at: hours_ago(2)})

    queued =
      journey_delivery!(:queued, 1, %{
        status: :queued,
        last_event_type: :queued
      })

    ids =
      for {case_id, delivery} <- [
            sent_no_report: sent_no_report,
            bounce: bounce,
            bounce_then_open: bounce_then_open,
            nil_reason_bounce: nil_reason_bounce,
            deferred: deferred,
            suppressed: suppressed,
            complained: complained,
            delivered: delivered,
            queued: queued
          ],
          into: %{},
          do: {case_id, delivery.id}

    %{tenant_id: @tenant_id, ids: ids}
  end

  @doc """
  Seeds the Phase 182 status grid on `"browser-tenant"`: one delivery for every persistable
  `Delivery.status` x `Delivery.last_event_type` x confirmed cell, so a screen scan sees
  every combination an operator list can show.

  The cell universe is read from the schema, never written out: statuses from
  `Ecto.Enum.values(Delivery, :status)`, last event types from
  `Delivery.__event_types__/0`, confirmed from `[true, false]`. A `nil` last event type is
  not a persistable cell (`last_event_type` is `NOT NULL`), so it is not seeded here; the
  contract renders those rows in memory.

  Each row carries a unique reserved `grid-<status>-<last>-<confirmed>@example.com`
  recipient and a `last_event_at` one minute older than the row before it. Lifecycle
  timestamps follow the cell the way the projector would set them (`delivered_at` when
  confirmed, `bounced_at` after a bounce, `suppressed_at` when suppressed, `complained_at`
  after a complaint), and `terminal` latches with them. A combination that production
  could not reach still renders, which is the point of a grid.

  Returns `%{tenant_id:, count:, rows: [%{id:, status:, last_event_type:, confirmed:}]}`.
  """
  def seed_phase182_status_grid! do
    reset!()

    cells =
      for status <- Ecto.Enum.values(Delivery, :status),
          last <- Delivery.__event_types__(),
          confirmed <- [true, false],
          do: {status, last, confirmed}

    rows =
      for {{status, last, confirmed}, index} <- Enum.with_index(cells) do
        last_event_at = DateTime.add(DateTime.utc_now(), -(index + 1) * 60, :second)
        slug = "#{status}-#{last}-#{confirmed}"

        lifecycle =
          %{}
          |> put_if(confirmed, :delivered_at, last_event_at)
          |> put_if(last == :bounced, :bounced_at, last_event_at)
          |> put_if(last == :complained, :complained_at, last_event_at)
          |> put_if(status == :suppressed or last == :suppressed, :suppressed_at, last_event_at)

        delivery =
          insert_delivery!(
            Map.merge(lifecycle, %{
              recipient: "grid-#{slug}@example.com",
              provider_message_id: "pm_grid_#{index}",
              status: status,
              last_event_type: last,
              last_event_at: last_event_at,
              terminal: map_size(lifecycle) > 0 or last in [:rejected, :failed]
            })
          )

        %{id: delivery.id, status: status, last_event_type: last, confirmed: confirmed}
      end

    %{tenant_id: @tenant_id, count: length(rows), rows: rows}
  end

  defp put_if(map, true, key, value), do: Map.put(map, key, value)
  defp put_if(map, false, _key, _value), do: map

  def seed_phase169_replay!(variant) when variant in ["zero", "one", "many"] do
    reset!()

    delivery =
      insert_delivery!(%{
        recipient: "phase169-replay-#{variant}@example.com",
        provider: "postmark",
        provider_message_id: "pm_phase169_replay_#{variant}",
        status: :sent,
        last_event_type: :delivered
      })

    primary =
      insert_webhook_event!(%{
        provider_event_id: "phase169-replay-one",
        raw_payload: raw_postmark_payload(delivery.provider_message_id, 16911)
      })

    if variant != "zero" do
      insert_linked_event!(delivery, primary, "phase169-replay-child-one")
    end

    additional =
      if variant == "many" do
        second =
          insert_webhook_event!(%{
            provider_event_id: "phase169-replay-many-second",
            raw_payload: raw_postmark_payload(delivery.provider_message_id, 16912)
          })

        insert_linked_event!(delivery, second, "phase169-replay-child-many")
        [second.id]
      else
        []
      end

    %{
      tenant_id: @tenant_id,
      delivery_id: delivery.id,
      webhook_event_id: primary.id,
      candidate_ids: [primary.id | additional]
    }
  end

  def mutate_phase169_scenario!("replace-reviewed") do
    delivery = seeded_replay_delivery!()
    reviewed = seeded_replay_webhook!("phase169-replay-one")

    replacement =
      insert_webhook_event!(%{
        provider_event_id: "phase169-replay-replacement",
        raw_payload: raw_postmark_payload(delivery.provider_message_id, 16913)
      })

    TestRepo.delete!(reviewed)
    %{replacement_id: replacement.id}
  end

  def mutate_phase169_scenario!("remove-reviewed") do
    TestRepo.delete!(seeded_replay_webhook!("phase169-replay-one"))
    :ok
  end

  def mutate_phase169_scenario!("change-reviewed") do
    reviewed = seeded_replay_webhook!("phase169-replay-one")

    TestRepo.query!(
      "UPDATE mailglass_webhook_events SET provider_event_id = $1, received_at = $2 WHERE id = $3::uuid AND tenant_id = $4",
      [
        "phase169-replay-one-changed",
        DateTime.add(reviewed.received_at, 1, :second),
        Ecto.UUID.dump!(reviewed.id),
        @tenant_id
      ]
    )

    :ok
  end

  def mutate_phase169_scenario!(_operation),
    do: raise(ArgumentError, "unsupported replay mutation")

  def insert_replay_audit!(delivery, type, metadata)
      when type in [:webhook_replay_requested, :webhook_replay_succeeded, :webhook_replay_failed] and
             is_map(metadata) do
    insert_event!(delivery, %{type: type, metadata: metadata})
  end

  defp seeded_replay_delivery! do
    TestRepo.one!(
      from(delivery in Delivery,
        where:
          delivery.tenant_id == ^@tenant_id and
            delivery.provider_message_id == "pm_phase169_replay_one",
        limit: 1
      )
    )
  end

  defp seeded_replay_webhook!(provider_event_id) do
    # Keep fixture access on the same SQL path as insert_webhook_event!/1;
    # the Admin production boundary does not depend on the Webhook schema.
    %{columns: columns, rows: [row]} =
      TestRepo.query!(
        "SELECT * FROM mailglass_webhook_events WHERE tenant_id = $1 AND provider_event_id = $2 LIMIT 1",
        [@tenant_id, provider_event_id]
      )

    TestRepo.load(WebhookEvent, {columns, row})
  end

  def seed_phase169_timeline_101! do
    reset!()

    delivery =
      insert_delivery!(%{
        recipient: "phase169-timeline-101@example.com",
        provider_message_id: "pm_phase169_timeline_101",
        status: :sent,
        last_event_type: :failed
      })

    base = ~U[2026-10-07 12:00:00.000000Z]

    events =
      for index <- 1..101 do
        tied? = index in [99, 100]

        occurred_at =
          cond do
            index == 101 -> DateTime.add(base, 101, :second)
            tied? -> DateTime.add(base, 99, :second)
            true -> DateTime.add(base, index, :second)
          end

        inserted_at =
          if tied?,
            do: DateTime.add(base, 200, :second),
            else: DateTime.add(base, index + 200, :second)

        metadata =
          cond do
            index == 3 ->
              %{
                "provider" => "postmark",
                "source" => "provider webhook",
                "webhook_event_id" => "00000000-0000-0000-0000-000000000001"
              }

            index == 4 ->
              %{"provider" => "postmark"}

            index == 101 ->
              %{
                "provider" => "postmark",
                "source" => "provider webhook",
                "provider_event_id" => String.duplicate("evt-東京-Ångström-", 8),
                "provider_occurred_at" => "2026-10-07T12:34:56.123456Z"
              }

            true ->
              %{"provider" => "postmark", "source" => "api"}
          end

        type =
          case index do
            2 -> :unknown
            3 -> :delivered
            101 -> :failed
            _ -> :sent
          end

        id =
          case index do
            99 -> "00000000-0000-0000-0000-000000000099"
            100 -> "00000000-0000-0000-0000-000000000100"
            _ -> Ecto.UUID.generate()
          end

        TestRepo.insert!(
          Ecto.Changeset.change(%Event{}, %{
            id: id,
            tenant_id: @tenant_id,
            delivery_id: delivery.id,
            type: type,
            occurred_at: occurred_at,
            inserted_at: inserted_at,
            metadata: metadata,
            normalized_payload: %{"private_payload" => "never render"}
          })
        )
      end

    %{
      tenant_id: @tenant_id,
      delivery_id: delivery.id,
      selected_event_id: List.last(events).id,
      ordinary_linked_event_id: Enum.at(events, 2).id,
      unknown_event_id: Enum.at(events, 1).id
    }
  end

  def seed_phase169_suppression!(variant \\ "one") when variant in ["empty", "one", "many"] do
    reset!()
    recipient = "phase169-long-suppression-recipient-東京-ångström@example.test"
    now = DateTime.utc_now()

    delivery =
      insert_delivery!(%{
        recipient: recipient,
        provider_message_id: "pm_phase169_suppression",
        status: :suppressed,
        last_event_type: :suppressed
      })

    historical_event =
      TestRepo.insert!(
        Ecto.Changeset.change(%Event{}, %{
          tenant_id: @tenant_id,
          delivery_id: delivery.id,
          type: :suppressed,
          occurred_at: DateTime.add(now, -60, :second),
          inserted_at: DateTime.add(now, -60, :second),
          metadata: %{"source" => "historic delivery outcome"},
          normalized_payload: %{"private_payload" => "never render"}
        })
      )

    suppression_ids =
      case variant do
        "empty" ->
          []

        "one" ->
          [
            insert_suppression!(%{
              tenant_id: @tenant_id,
              address: recipient,
              scope: :address,
              reason: :policy,
              source: "operator review · Ångström",
              expires_at: DateTime.add(now, 3_600, :second)
            })
          ]

        "many" ->
          [
            insert_suppression!(%{
              tenant_id: @tenant_id,
              address: recipient,
              scope: :address_stream,
              stream: :transactional,
              reason: :complaint,
              source: "phase169-address-stream",
              expires_at: nil
            }),
            insert_suppression!(%{
              tenant_id: @tenant_id,
              address: recipient,
              scope: :address,
              reason: :manual,
              source: "address-level",
              expires_at: DateTime.add(now, 3_600, :second)
            }),
            insert_suppression!(%{
              tenant_id: @tenant_id,
              address: "example.test",
              scope: :domain,
              reason: :policy,
              source: "domain-level",
              expires_at: nil
            })
          ]
      end

    %{
      tenant_id: @tenant_id,
      delivery_id: delivery.id,
      recipient: recipient,
      historical_event_id: historical_event.id,
      current_suppression_count: length(suppression_ids)
    }
  end

  def seed_phase169_health_partial! do
    reset!()

    failed =
      insert_webhook_event!(%{
        provider_event_id: "phase169-health-failed",
        status: :dead,
        received_at: hours_ago(2)
      })

    {:ok, unmatched} =
      Mailglass.Events.append(%{
        tenant_id: @tenant_id,
        type: :delivered,
        delivery_id: nil,
        occurred_at: hours_ago(3),
        needs_reconciliation: true,
        metadata: %{"provider" => "postmark", "provider_event_id" => "phase169-unmatched"}
      })

    %{tenant_id: @tenant_id, failed_webhook_event_id: failed.id, unmatched_event_id: unmatched.id}
  end

  def seed_phase169_support_empty!(tenant_id \\ @tenant_id) do
    reset!()

    older_webhook =
      insert_webhook_event!(%{
        tenant_id: tenant_id,
        provider_event_id: "phase169-support-older",
        status: :dead,
        received_at: hours_ago(8)
      })

    newer_webhook =
      insert_webhook_event!(%{
        tenant_id: tenant_id,
        provider_event_id: "phase169-support-newer",
        status: :failed,
        received_at: hours_ago(1)
      })

    {:ok, unlinked_event} =
      Mailglass.Events.append(%{
        tenant_id: tenant_id,
        type: :delivered,
        delivery_id: nil,
        occurred_at: hours_ago(9),
        needs_reconciliation: true,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => "phase169-unlinked-event",
          "webhook_event_id" => older_webhook.id
        }
      })

    {:ok, newer_unlinked_event} =
      Mailglass.Events.append(%{
        tenant_id: tenant_id,
        type: :bounced,
        delivery_id: nil,
        occurred_at: hours_ago(2),
        needs_reconciliation: true,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => String.duplicate("phase169-long-safe-reference-", 8),
          "webhook_event_id" => newer_webhook.id
        }
      })

    other_delivery =
      insert_delivery!(%{
        tenant_id: tenant_id,
        recipient: "phase169-other-delivery@example.com",
        provider: "postmark",
        provider_message_id: "pm_phase169_other_delivery"
      })

    selected_delivery =
      insert_delivery!(%{
        tenant_id: tenant_id,
        recipient: "phase169-selected-delivery@example.com",
        provider: "sendgrid",
        provider_message_id: "sg_phase169_selected_delivery"
      })

    {:ok, linked_event} =
      Mailglass.Events.append(%{
        tenant_id: tenant_id,
        type: :delivered,
        delivery_id: other_delivery.id,
        occurred_at: hours_ago(7),
        needs_reconciliation: true,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => "phase169-other-delivery-event",
          "webhook_event_id" => newer_webhook.id
        }
      })

    %{
      tenant_id: tenant_id,
      older_webhook_event_id: older_webhook.id,
      newer_webhook_event_id: newer_webhook.id,
      unlinked_event_id: unlinked_event.id,
      newer_unlinked_event_id: newer_unlinked_event.id,
      linked_event_id: linked_event.id,
      other_delivery_id: other_delivery.id,
      selected_delivery_id: selected_delivery.id
    }
  end

  @doc """
  Phase 177 (G5): seeds every Health category for `tenant_id/0` inside the default
  168-hour window with distinct counts, so the Health population golden can prove
  both the rendered counts and the count-independent row order.

  `counts: :ascending` (default) gives deliveries failed 1, bounced 2, rejected 3,
  deferred 4, inbound failed 5, inbound no_match 6, failed webhooks 7 and unmatched
  events 8. `counts: :reversed` gives the same categories 8 down to 1.
  """
  def seed_phase177_health_all!(opts \\ []) do
    ascending = [
      deliveries_failed: 1,
      deliveries_bounced: 2,
      deliveries_rejected: 3,
      deliveries_deferred: 4,
      inbound_failed: 5,
      inbound_no_match: 6,
      webhook_failures: 7,
      orphans: 8
    ]

    counts =
      case Keyword.get(opts, :counts, :ascending) do
        :ascending ->
          Map.new(ascending)

        :reversed ->
          keys = Keyword.keys(ascending)
          keys |> Enum.zip(Enum.reverse(Keyword.values(ascending))) |> Map.new()
      end

    reset!()

    for {event, key} <- [
          {:failed, :deliveries_failed},
          {:bounced, :deliveries_bounced},
          {:rejected, :deliveries_rejected},
          {:deferred, :deliveries_deferred}
        ],
        index <- 1..counts[key] do
      insert_delivery!(%{
        recipient: "phase177-#{event}-#{index}@example.com",
        provider: "postmark",
        provider_message_id: "pm_phase177_#{event}_#{index}",
        status: if(event == :failed, do: :failed, else: :sent),
        last_event_type: event,
        last_event_at: hours_ago(index),
        inserted_at: hours_ago(index + 1)
      })
    end

    for {outcome, key} <- [{:failed, :inbound_failed}, {:no_match, :inbound_no_match}],
        index <- 1..counts[key] do
      seed_inbound_run_record!(
        %{
          provider_message_id: "pm_phase177_inbound_#{outcome}_#{index}",
          envelope_recipient: "support@phase177.example",
          subject: "Phase 177 inbound #{outcome} #{index}",
          from: [%{"address" => "sender@phase177.example"}],
          to: [%{"address" => "support@phase177.example"}],
          received_at: hours_ago(index)
        },
        outcome: outcome,
        mailbox: nil
      )
    end

    webhooks =
      for index <- 1..counts.webhook_failures do
        insert_webhook_event!(%{
          provider_event_id: "phase177-webhook-failed-#{index}",
          status: if(rem(index, 2) == 0, do: :failed, else: :dead),
          received_at: hours_ago(index)
        })
      end

    orphans =
      for index <- 1..counts.orphans do
        {:ok, event} =
          Mailglass.Events.append(%{
            tenant_id: @tenant_id,
            type: :delivered,
            delivery_id: nil,
            occurred_at: hours_ago(index),
            needs_reconciliation: true,
            metadata: %{
              "provider" => "postmark",
              "provider_event_id" => "phase177-unmatched-#{index}"
            }
          })

        event
      end

    # Health deep-links the newest failed webhook and the oldest unmatched event.
    %{
      tenant_id: @tenant_id,
      counts: counts,
      newest_webhook_event_id: hd(webhooks).id,
      oldest_unmatched_event_id: List.last(orphans).id
    }
  end

  @doc """
  Phase 177 (G5): one tenant with recent, successfully delivered mail and no
  recorded problem, so Health renders zero issue rows while the Recent activity
  links still render.
  """
  def seed_phase177_health_quiet! do
    reset!()

    insert_delivery!(%{
      recipient: "phase177-quiet@example.com",
      provider: "postmark",
      provider_message_id: "pm_phase177_quiet",
      status: :sent,
      last_event_type: :delivered,
      last_event_at: hours_ago(1),
      inserted_at: hours_ago(2)
    })

    %{tenant_id: @tenant_id}
  end

  def arm_reader_fault!(session_key, operation, kind)
      when is_binary(session_key) and is_binary(operation) and kind in [:known, :unexpected] do
    unless operation in ~w(deliveries failed_ingest orphan_backlog replay_outcomes reconcile_facts active_suppressions exact_failed_ingest exact_unmatched_event delivery_timeline selected_delivery selected_delivery_event delivery_suppression replay_history replay_targets) do
      raise ArgumentError, "unsupported test reader operation"
    end

    with_reader_faults(fn faults ->
      Map.put(faults, {session_key, operation}, kind)
    end)
  end

  def take_reader_fault(session_key, operation)
      when is_binary(session_key) and is_atom(operation) do
    key = {session_key, Atom.to_string(operation)}

    {kind, _faults} =
      with_reader_faults(fn faults -> {Map.get(faults, key), Map.delete(faults, key)} end)

    kind
  end

  @doc """
  Arms the delivery-absence readers for every LiveView that mounts afterwards.

  `reader` is a two-arity function or a verdict map returned for any call.
  Options: `:queue_reader` (a one-arity function or a `read_tenant`-shaped map)
  and `:timeout_ms`. Only what is armed replaces the production default. The
  registry is global because the readers run in async tasks, not in the
  LiveView or test process; callers are `async: false` and clear it on exit.
  """
  def arm_absence_reader!(reader, opts \\ []) do
    armed =
      %{reader: wrap_absence_reader(reader, 2)}
      |> put_unless_nil(:queue_reader, wrap_absence_reader(opts[:queue_reader], 1))
      |> put_unless_nil(:timeout_ms, opts[:timeout_ms])

    :persistent_term.put(@absence_reader_key, armed)
    :ok
  end

  def clear_absence_reader!, do: :persistent_term.erase(@absence_reader_key)

  @doc false
  def armed_absence_readers, do: :persistent_term.get(@absence_reader_key, %{})

  defp wrap_absence_reader(nil, _arity), do: nil
  defp wrap_absence_reader(fun, arity) when is_function(fun, arity), do: fun
  defp wrap_absence_reader(result, 2) when is_map(result), do: fn _filters, _opts -> result end
  defp wrap_absence_reader(result, 1) when is_map(result), do: fn _filters -> result end

  defp put_unless_nil(map, _key, nil), do: map
  defp put_unless_nil(map, key, value), do: Map.put(map, key, value)

  def clear_reader_faults! do
    with_reader_faults(fn _faults -> %{} end)
  end

  # The browser mutation endpoint runs in short-lived request processes. A
  # request-owned ETS table disappears before the LiveView can consume it, so
  # keep this tiny test-only registry in VM state and serialize its one-shot
  # writes/reads with a global lock.
  defp with_reader_faults(update) do
    :global.trans({{__MODULE__, :reader_faults}, self()}, fn ->
      faults = :persistent_term.get(@reader_faults_key, %{})
      result = update.(faults)

      case result do
        {value, next_faults} ->
          :persistent_term.put(@reader_faults_key, next_faults)
          {value, next_faults}

        next_faults when is_map(next_faults) ->
          :persistent_term.put(@reader_faults_key, next_faults)
          :ok
      end
    end)
  end

  def reset! do
    clear_reader_faults!()
    clear_absence_reader!()

    TestRepo.query!(
      "TRUNCATE TABLE mailglass_inbound_replay_runs, mailglass_inbound_evidence, mailglass_inbound_records, mailglass_webhook_events, mailglass_events, mailglass_suppressions, mailglass_deliveries RESTART IDENTITY CASCADE"
    )

    :ok
  end

  def tenant_id, do: @tenant_id

  @doc """
  Materializes the RATCHET-01 persona stress cohort into `TestRepo` from the
  single declarative spec (`MailglassDemo.Personas.spec/0`, CONTEXT D-06
  mechanism 2). This is the admin-side materializer — it produces the SAME three
  personas as the demo seed:

    * `northstar` — deliveries-bearing (seeded with the lifecycle marker
      delivery so it is selectable in `list_tenants/2`).
    * `fjordline-aps` — a single Delivery carrying the canonical stress literals
      (non-ASCII `from` names, ULID-class long delivery id, `>= 60`-char Mailable
      module name) plus one `:delivered` Event with `reject_reason: nil`.
    * `helios-void` — zero Delivery rows (realized by absence — the no-data
      edge), so it is correctly omitted from `list_tenants/2`.

  Reads literals from `MailglassDemo.Personas.spec/0` so this materializer
  cannot drift from the demo seed or the gallery (the drift-guard, D-07,
  enforces this fail-closed).
  """
  def seed_persona_cohort! do
    reset!()
    Enum.each(MailglassDemo.Personas.spec(), &materialize_persona!/1)
    :ok
  end

  defp materialize_persona!(%{name: name, payload: %{kind: :no_deliveries}}) do
    # helios-void: zero deliveries (no-data edge, realized by absence).
    _ = name
    :ok
  end

  defp materialize_persona!(%{name: name, payload: %{kind: :lifecycle}}) do
    # northstar: a minimal deliveries-bearing seed so it is selectable. The
    # admin cohort does not need the full demo lifecycle; one delivery makes the
    # tenant appear in list_tenants/2 (the cohort's "many" edge is exercised by
    # the demo seed, not required for the admin selectability assertion).
    delivery =
      insert_delivery!(%{
        tenant_id: name,
        recipient: "ops@#{name}.example",
        provider: "postmark",
        provider_message_id: "a5d32826-3dfe-474d-9739-988b886e7577",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(1),
        mailable: "MailglassDemoWeb.Mailers.BillingMailer.receipt_paid",
        metadata: %{"subject" => "Receipt INV-2026-1042 for Northstar Logistics"}
      })

    insert_event!(delivery, %{type: :delivered, occurred_at: hours_ago(1)})
    :ok
  end

  defp materialize_persona!(%{name: name, payload: %{kind: :single_delivery} = payload}) do
    # fjordline-aps: a single Delivery carrying the canonical stress literals.
    # WR-05: match the payload kind EXPLICITLY (no bare catch-all). A future
    # persona with a new/typo'd payload.kind now raises FunctionClauseError
    # (fail-closed) instead of being silently mis-materialized as a fjordline
    # single-delivery and crashing mid-insert on a missing payload field.
    delivery =
      insert_delivery!(%{
        tenant_id: name,
        recipient: payload.recipient,
        provider: "postmark",
        provider_message_id: payload.long_delivery_id,
        status: :sent,
        last_event_type: payload.event_type,
        last_event_at: hours_ago(1),
        mailable: payload.long_mailable,
        metadata: %{
          "persona" => name,
          "subject" => "Welcome to Fjordline A/S",
          "from" => payload.from
        }
      })

    # One :delivered event with reject_reason: nil (the legitimate null branch).
    insert_event!(delivery, %{
      type: payload.event_type,
      occurred_at: hours_ago(1),
      reject_reason: payload.reject_reason,
      metadata: %{"provider" => "postmark", "source" => "webhook"}
    })

    :ok
  end

  def exact_recipient, do: "browser-exact@example.com"
  def ambiguous_recipient, do: "browser-ambiguous@example.com"
  def noop_recipient, do: "browser-noop@example.com"

  # A password-reset delivery for the Phase 182 journey. Distinct recipient and
  # provider message id per case; `age_hours` is the last event's age.
  defp journey_delivery!(case_id, age_hours, attrs) do
    slug = case_id |> Atom.to_string() |> String.replace("_", "-")

    insert_delivery!(
      Map.merge(
        %{
          recipient: "pw-#{slug}@example.com",
          provider: "postmark",
          provider_message_id: "pm_pw_#{slug}",
          mailable: "MailglassAdmin.Fixtures.AccountMailer",
          status: :sent,
          last_event_type: :sent,
          last_event_at: hours_ago(age_hours),
          metadata: %{"subject" => "Reset your password"}
        },
        attrs
      )
    )
  end

  defp insert_delivery!(attrs) do
    defaults = %{
      tenant_id: @tenant_id,
      mailable: "Mailglass.Example.BrowserMailer",
      stream: :transactional,
      recipient: "operator@example.com",
      provider: "postmark",
      provider_message_id: "pm_default",
      status: :sent,
      last_event_type: :sent,
      last_event_at: hours_ago(1),
      metadata: %{}
    }

    attrs
    |> Enum.into(defaults)
    |> Delivery.changeset()
    |> TestRepo.insert!()
  end

  defp insert_event!(delivery, attrs) do
    defaults = %{
      tenant_id: delivery.tenant_id,
      delivery_id: delivery.id,
      type: :sent,
      occurred_at: hours_ago(1),
      metadata: %{},
      normalized_payload: %{}
    }

    attrs
    |> Enum.into(defaults)
    |> Event.changeset()
    |> TestRepo.insert!()
  end

  defp insert_webhook_event!(attrs) do
    defaults = %{
      id: Ecto.UUID.generate(),
      tenant_id: @tenant_id,
      provider: "postmark",
      provider_event_id: "webhook-#{System.unique_integer([:positive])}",
      event_type_raw: "Delivery",
      event_type_normalized: "delivered",
      status: "succeeded",
      raw_payload: %{"RecordType" => "Delivery"},
      received_at: DateTime.utc_now(),
      processed_at: DateTime.utc_now(),
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    row =
      attrs
      |> Enum.into(defaults)
      |> Map.update!(:status, fn
        status when is_atom(status) -> Atom.to_string(status)
        status -> status
      end)
      |> Map.put_new(:updated_at, DateTime.utc_now())
      |> Map.put_new(:inserted_at, DateTime.utc_now())

    _ =
      Ecto.Adapters.SQL.query!(
        TestRepo,
        """
        INSERT INTO mailglass_webhook_events
          (id, tenant_id, provider, provider_event_id, event_type_raw, event_type_normalized,
           status, raw_payload, received_at, processed_at, inserted_at, updated_at)
        VALUES
          ($1::uuid, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
        """,
        [
          Ecto.UUID.dump!(row.id),
          row.tenant_id,
          row.provider,
          row.provider_event_id,
          row.event_type_raw,
          row.event_type_normalized,
          row.status,
          row.raw_payload,
          row.received_at,
          row.processed_at,
          row.inserted_at,
          row.updated_at
        ]
      )

    struct!(WebhookEvent, Map.put(row, :status, String.to_atom(row.status)))
  end

  defp insert_linked_event!(delivery, webhook_event, child_provider_event_id) do
    insert_event!(delivery, %{
      type: :sent,
      metadata:
        linked_replay_metadata(
          webhook_event,
          child_provider_event_id,
          delivery.provider_message_id
        )
    })
  end

  defp insert_suppression!(attrs) do
    defaults = %{
      tenant_id: @tenant_id,
      address: "suppressed@example.com",
      scope: :address,
      reason: :manual,
      source: "ops:review",
      stream: nil
    }

    [row] =
      attrs
      |> Enum.into(defaults)
      |> Map.put(:id, Ecto.UUID.generate())
      |> Map.put(:metadata, %{})
      |> Map.put(:inserted_at, DateTime.utc_now())
      |> normalize_suppression_row()
      |> List.wrap()

    _ =
      TestRepo.query!(
        """
        INSERT INTO mailglass_suppressions
          (id, tenant_id, address, scope, stream, reason, source, expires_at, metadata, inserted_at)
        VALUES
          ($1::uuid, $2, $3, $4, $5, $6, $7, $8, $9, $10)
        """,
        [
          row.id,
          row.tenant_id,
          row.address,
          row.scope,
          row.stream,
          row.reason,
          row.source,
          row[:expires_at],
          row.metadata,
          row.inserted_at
        ]
      )

    row.id
  end

  defp seed_inbound_matrix! do
    accept =
      seed_inbound_run_record!(%{
        provider_message_id: "pm_browser_inbound_accept",
        envelope_recipient: "support@browser-scenario.example",
        subject: "Browser support — résumé routing diagnostics across multiple accounts",
        from: [%{"address" => "user@browser-test.example"}],
        to: [%{"address" => "support@browser-scenario.example"}],
        received_at: hours_ago(10)
      })

    no_match =
      seed_inbound_run_record!(
        %{
          provider_message_id: "pm_browser_inbound_no_match",
          envelope_recipient: "nomatch@browser-scenario.example",
          subject: "general route question",
          from: [%{"address" => "nomatch-sender@browser-test.example"}],
          to: [%{"address" => "nomatch@browser-scenario.example"}],
          headers: %{},
          received_at: hours_ago(11)
        },
        outcome: :no_match,
        mailbox: nil
      )

    seed_inbound_run_record!(
      %{
        provider_message_id: "pm_browser_inbound_reject",
        envelope_recipient: "reject@browser-scenario.example",
        subject: "Reject this inbound message",
        from: [%{"address" => "reject-sender@browser-test.example"}],
        to: [%{"address" => "reject@browser-scenario.example"}],
        received_at: hours_ago(12)
      },
      outcome: :reject,
      outcome_reason: "mailbox rejected the message"
    )

    seed_inbound_run_record!(
      %{
        provider_message_id: "pm_browser_inbound_bounce",
        envelope_recipient: "bounce@browser-scenario.example",
        subject: "Bounce this inbound message",
        from: [%{"address" => "bounce-sender@browser-test.example"}],
        to: [%{"address" => "bounce@browser-scenario.example"}],
        received_at: hours_ago(13)
      },
      outcome: :bounce,
      outcome_reason: "mailbox requested a provider bounce"
    )

    seed_inbound_run_record!(
      %{
        provider_message_id: "pm_browser_inbound_failed",
        envelope_recipient: "failed@browser-scenario.example",
        subject: "Failed inbound execution",
        from: [%{"address" => "failed-sender@browser-test.example"}],
        to: [%{"address" => "failed@browser-scenario.example"}],
        received_at: hours_ago(14)
      },
      outcome: :failed,
      mailbox: nil,
      failure: %{"kind" => "raise", "reason" => "fixture execution failure"}
    )

    insert_inbound_record!(%{
      provider_message_id: "pm_browser_inbound_no_run",
      envelope_recipient: "norun@browser-scenario.example",
      subject: "Inbound with no execution run",
      from: [%{"address" => "norun-sender@browser-test.example"}],
      to: [%{"address" => "norun@browser-scenario.example"}],
      received_at: hours_ago(15)
    })

    insert_inbound_record!(%{
      provider_message_id: "pm_browser_inbound_missing_evidence",
      envelope_recipient: "missing-evidence@browser-scenario.example",
      subject: "Inbound with no stored evidence",
      from: [%{"address" => "missing-evidence-sender@browser-test.example"}],
      to: [%{"address" => "missing-evidence@browser-scenario.example"}],
      received_at: hours_ago(16)
    })

    seed_inbound_run_record!(%{
      provider_message_id: "pm_browser_inbound_suppression_flagged",
      envelope_recipient: "suppressed-inbound@browser-scenario.example",
      subject: "Suppression flagged inbound",
      from: [%{"address" => "suppressed-inbound@browser-test.example"}],
      to: [%{"address" => "suppressed-inbound@browser-scenario.example"}],
      suppression_flagged: true,
      received_at: hours_ago(17)
    })

    seed_inbound_run_record!(%{
      provider_message_id: "pm_browser_inbound_long_content",
      envelope_recipient: "long-content@browser-scenario.example",
      subject:
        "Browser scenario extended context message with a deliberately long subject for wrapping checks",
      text_body:
        "This inbound message carries enough body copy to exercise the detail panel's long-content branch without adding a second browser seed path.",
      from: [%{"address" => "long-content-sender@browser-test.example"}],
      to: [%{"address" => "long-content@browser-scenario.example"}],
      received_at: hours_ago(18)
    })

    %{accept: accept, no_match: no_match}
  end

  defp seed_deny_reveal_inbound! do
    seed_inbound_run_record!(
      %{
        tenant_id: "deny-reveal",
        provider_message_id: "pm_deny_reveal_inbound_no_match",
        envelope_recipient: "nomatch@deny-reveal.example",
        subject: "denied reveal route question",
        from: [%{"address" => "nomatch-sender@deny-reveal.example"}],
        to: [%{"address" => "nomatch@deny-reveal.example"}],
        headers: %{},
        received_at: hours_ago(11)
      },
      outcome: :no_match,
      mailbox: nil
    )
  end

  defp seed_inbound_run_record!(record_attrs, run_opts) do
    record = insert_inbound_record!(record_attrs)

    route_binding =
      if Keyword.get(run_opts, :outcome, :accept) == :no_match do
        %{"status" => "no_match"}
      else
        %{
          "status" => "matched",
          "mailbox" => browser_inbound_mailbox()
        }
      end

    evidence = insert_inbound_evidence!(record.tenant_id, record.id, route_binding)
    insert_inbound_run!(record.tenant_id, record.id, evidence.id, run_opts)
    record
  end

  defp seed_inbound_run_record!(record_attrs) do
    record = insert_inbound_record!(record_attrs)

    evidence =
      insert_inbound_evidence!(record.tenant_id, record.id, %{
        "status" => "matched",
        "mailbox" => browser_inbound_mailbox()
      })

    insert_inbound_run!(record.tenant_id, record.id, evidence.id)
    record
  end

  defp insert_inbound_record!(attrs) do
    defaults = %{
      id: Ecto.UUID.generate(),
      tenant_id: @tenant_id,
      provider: "postmark",
      provider_message_id: nil,
      message_id: nil,
      envelope_recipient: nil,
      subject: nil,
      from: [],
      to: [],
      cc: [],
      bcc: [],
      reply_to: [],
      headers: %{},
      sent_at: nil,
      text_body: nil,
      html_body: nil,
      attachments: [],
      suppression_flagged: false,
      received_at: DateTime.utc_now(),
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    row = Enum.into(attrs, defaults)

    _ =
      Ecto.Adapters.SQL.query!(
        TestRepo,
        """
        INSERT INTO mailglass_inbound_records
          (id, tenant_id, provider, provider_message_id, message_id, envelope_recipient,
           subject, "from", "to", cc, bcc, reply_to, headers, sent_at, received_at,
           text_body, html_body, attachments, suppression_flagged, inserted_at, updated_at)
        VALUES
          ($1::uuid, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11,
           $12, $13, $14, $15, $16, $17, $18, $19, $20, $21)
        """,
        [
          Ecto.UUID.dump!(row.id),
          row.tenant_id,
          row.provider,
          row.provider_message_id,
          row.message_id,
          row.envelope_recipient,
          row.subject,
          row.from,
          row.to,
          row.cc,
          row.bcc,
          row.reply_to,
          row.headers,
          row.sent_at,
          row.received_at,
          row.text_body,
          row.html_body,
          row.attachments,
          row.suppression_flagged,
          row.inserted_at,
          row.updated_at
        ]
      )

    %{id: row.id, tenant_id: row.tenant_id, subject: row.subject}
  end

  defp insert_inbound_evidence!(tenant_id, inbound_record_id, route_binding) do
    id = Ecto.UUID.generate()
    now = DateTime.utc_now()

    _ =
      Ecto.Adapters.SQL.query!(
        TestRepo,
        """
        INSERT INTO mailglass_inbound_evidence
          (id, tenant_id, provider, inbound_record_id, raw_payload, raw_headers,
           raw_mime, verification_facts, parse_warnings, attachment_blobs,
           inserted_at, updated_at)
        VALUES
          ($1::uuid, $2, $3, $4::uuid, $5, $6, $7, $8, $9, $10, $11, $12)
        """,
        [
          Ecto.UUID.dump!(id),
          tenant_id,
          "postmark",
          Ecto.UUID.dump!(inbound_record_id),
          %{},
          %{},
          nil,
          %{"mailglass_execution_route" => route_binding},
          %{},
          %{},
          now,
          now
        ]
      )

    %{id: id}
  end

  defp insert_inbound_run!(tenant_id, inbound_record_id, inbound_evidence_id),
    do: insert_inbound_run!(tenant_id, inbound_record_id, inbound_evidence_id, [])

  defp insert_inbound_run!(tenant_id, inbound_record_id, inbound_evidence_id, opts) do
    id = Ecto.UUID.generate()
    now = DateTime.utc_now()
    outcome = opts |> Keyword.get(:outcome, :accept) |> Atom.to_string()
    source = opts |> Keyword.get(:source, :fresh) |> Atom.to_string()
    mailbox = Keyword.get(opts, :mailbox, default_inbound_mailbox(outcome))

    _ =
      Ecto.Adapters.SQL.query!(
        TestRepo,
        """
        INSERT INTO mailglass_inbound_replay_runs
          (id, tenant_id, replay_id, mailbox, outcome, outcome_reason, failure,
           executed_at, metadata, inbound_record_id, inbound_evidence_id, source,
           inserted_at, updated_at)
        VALUES
          ($1::uuid, $2, $3, $4, $5, $6, $7, $8, $9, $10::uuid, $11::uuid, $12, $13, $14)
        """,
        [
          Ecto.UUID.dump!(id),
          tenant_id,
          nil,
          mailbox,
          outcome,
          Keyword.get(opts, :outcome_reason),
          Keyword.get(opts, :failure, %{}),
          now,
          %{},
          Ecto.UUID.dump!(inbound_record_id),
          Ecto.UUID.dump!(inbound_evidence_id),
          source,
          now,
          now
        ]
      )

    %{id: id}
  end

  defp default_inbound_mailbox("no_match"), do: nil
  defp default_inbound_mailbox("failed"), do: nil
  defp default_inbound_mailbox(_outcome), do: browser_inbound_mailbox()

  defp browser_inbound_mailbox do
    mailbox = MailglassAdmin.TestSupport.InboundTestMailbox
    Code.ensure_loaded!(mailbox)
    Atom.to_string(mailbox)
  end

  defp hours_ago(hours), do: DateTime.add(DateTime.utc_now(), -hours, :hour)

  defp raw_postmark_payload(provider_message_id, message_id_suffix) do
    %{
      "RecordType" => "Delivery",
      "MessageID" => provider_message_id,
      "ID" => message_id_suffix,
      "DeliveredAt" => "2026-05-01T00:00:00Z"
    }
  end

  defp linked_replay_metadata(webhook_event, child_provider_event_id, provider_message_id) do
    %{
      "provider" => "postmark",
      "provider_event_id" => child_provider_event_id,
      "webhook_event_id" => webhook_event.id,
      "webhook_provider_event_id" => webhook_event.provider_event_id,
      "message_id" => provider_message_id
    }
  end

  defp normalize_suppression_row(row) do
    row
    |> Map.update!(:id, &Ecto.UUID.dump!/1)
    |> Map.update!(:scope, &Atom.to_string/1)
    |> Map.update!(:reason, &Atom.to_string/1)
    |> Map.update!(:stream, fn
      nil -> nil
      stream -> Atom.to_string(stream)
    end)
  end
end
