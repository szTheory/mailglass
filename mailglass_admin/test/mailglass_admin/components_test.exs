defmodule MailglassAdmin.ComponentsTest do
  @moduledoc """
  Regression tests for the unified Components.status_badge/1 atom and
  Components.normalize_inbound_outcome/1 adapter.

  Covers all 24 atoms across the four frozen taxonomy tables from
  74-UI-SPEC.md: 14 outbound delivery statuses, 7 inbound message outcomes,
  4 timeline event markers, plus the normalize_inbound_outcome/1 adapter
  (Wave 0 Nyquist requirement per 76-VALIDATION.md DS-01).

  Each atom gets its own named test with three independent assertions
  (CSS class, hero-* icon, text label). No Enum.each or comprehensions over
  atom lists — per-atom named tests prevent the Pitfall-5 failure mode where
  a loop masks divergent atoms by stopping at the first failure.
  """

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias MailglassAdmin.Components
  alias MailglassAdmin.Inbound.ReplayModal, as: InboundReplayModal
  alias MailglassAdmin.Inbound.FiltersForm, as: InboundFiltersForm
  alias MailglassAdmin.Operator.DeliveriesList
  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.QuickView
  alias MailglassAdmin.Operator.ReplayAction
  alias MailglassAdmin.Operator.ReplayModal, as: OperatorReplayModal
  alias MailglassAdmin.Operator.FiltersForm, as: OperatorFiltersForm

  test "outcome help distinguishes provider delivery from mailbox processing" do
    delivered =
      render_component(&Components.outcome_badge/1,
        id: "delivery-outcome-test",
        status: :delivered,
        context: :delivery
      )

    assert delivered =~ "recipient&#39;s mail server accepted"
    assert delivered =~ ~s(aria-describedby="delivery-outcome-test")
    assert delivered =~ ~s(role="tooltip")

    failed =
      render_component(&Components.outcome_badge/1,
        id: "inbound-outcome-test",
        status: :failed,
        context: :inbound
      )

    assert failed =~ "Inbound email processing failed"
    assert failed =~ "Open the email to inspect the error"
    refute failed =~ "message"
  end

  describe "status_badge/1 — outbound delivery statuses (14 atoms)" do
    test "dispatched renders badge-primary + paper-airplane icon" do
      html = render_component(&Components.status_badge/1, status: :dispatched, size: :sm)
      assert html =~ "badge-primary"
      assert html =~ "hero-paper-airplane"
      assert html =~ "Dispatched"
    end

    # Phase 182 (D-10): in a delivery context the four atoms whose label is a class word
    # draw the pane mark instead of the Heroicon. Without the context the badge is
    # unchanged, which is what keeps an inbound :failed on hero-x-circle.
    test "queued in a delivery context renders the pane mark and the word" do
      html =
        render_component(&Components.status_badge/1,
          status: :queued,
          size: :sm,
          context: :delivery
        )

      assert_class_badge(html, "sent", "Queued")
      refute html =~ "hero-arrow-path"
    end

    test "queued without a delivery context keeps badge-primary + arrow-path icon" do
      html = render_component(&Components.status_badge/1, status: :queued, size: :sm)
      assert html =~ "badge-primary"
      assert html =~ "hero-arrow-path"
      assert html =~ "Queued"
      refute html =~ "data-mg-status"
    end

    test "sent in a delivery context renders the pane mark and the word" do
      html =
        render_component(&Components.status_badge/1, status: :sent, size: :sm, context: :delivery)

      assert_class_badge(html, "sent", "Sent")
      refute html =~ "hero-paper-airplane"
    end

    test "class badges honor compact and detail sizes for both badge and mark" do
      compact =
        render_component(&Components.status_badge/1,
          status: :sent,
          size: :sm,
          context: :delivery
        )

      detail =
        render_component(&Components.status_badge/1,
          status: :sent,
          size: :md,
          context: :delivery
        )

      assert [compact_badge] = Floki.parse_fragment!(compact) |> Floki.find("[data-mg-status]")
      assert [detail_badge] = Floki.parse_fragment!(detail) |> Floki.find("[data-mg-status]")
      assert "badge-sm" in (compact_badge |> Floki.attribute("class") |> hd() |> String.split())
      assert "badge-md" in (detail_badge |> Floki.attribute("class") |> hd() |> String.split())

      assert [compact_mark] = Floki.find(compact_badge, "svg")
      assert Floki.attribute(compact_mark, "width") == ["17"]
      assert Floki.attribute(compact_mark, "height") == ["20"]

      assert [detail_mark] = Floki.find(detail_badge, "svg")
      assert Floki.attribute(detail_mark, "width") == ["37"]
      assert Floki.attribute(detail_mark, "height") == ["44"]
    end

    test "sent without a delivery context keeps badge-primary + paper-airplane icon" do
      html = render_component(&Components.status_badge/1, status: :sent, size: :sm)
      assert html =~ "badge-primary"
      assert html =~ "hero-paper-airplane"
      assert html =~ "Sent"
      refute html =~ "data-mg-status"
    end

    test "delivered in a delivery context renders the pane mark and the word" do
      html =
        render_component(&Components.status_badge/1,
          status: :delivered,
          size: :sm,
          context: :delivery
        )

      assert_class_badge(html, "delivered", "Delivered")
      refute html =~ "hero-check-circle"
    end

    test "delivered without a delivery context keeps badge-success + check-circle icon" do
      html = render_component(&Components.status_badge/1, status: :delivered, size: :sm)
      assert html =~ "badge-success"
      assert html =~ "hero-check-circle"
      assert html =~ "Delivered"
      refute html =~ "data-mg-status"
    end

    test "deferred renders badge-warning + exclamation-triangle icon" do
      html = render_component(&Components.status_badge/1, status: :deferred, size: :sm)
      assert html =~ "badge-warning"
      assert html =~ "hero-exclamation-triangle"
      assert html =~ "Deferred"
    end

    test "bounced renders badge-error + x-circle icon" do
      html = render_component(&Components.status_badge/1, status: :bounced, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-x-circle"
      assert html =~ "Bounced"
    end

    test "failed in a delivery context renders the pane mark and the word" do
      html =
        render_component(&Components.status_badge/1,
          status: :failed,
          size: :sm,
          context: :delivery
        )

      assert_class_badge(html, "failed", "Failed")
      refute html =~ "hero-x-circle"
    end

    test "failed without a delivery context keeps badge-error + x-circle icon" do
      html = render_component(&Components.status_badge/1, status: :failed, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-x-circle"
      assert html =~ "Failed"
      refute html =~ "data-mg-status"
    end

    test "an inbound failed outcome keeps its Heroicon and is marked inbound" do
      html =
        render_component(&Components.status_badge/1,
          status: :failed,
          size: :sm,
          context: :inbound
        )

      assert html =~ "hero-x-circle"
      assert html =~ ~s(data-mg-context="inbound")
      refute html =~ "data-mg-status"
      refute html =~ "<svg"
    end

    test "outcome_badge forwards its context to the status badge" do
      inbound =
        render_component(&Components.outcome_badge/1,
          id: "ob-inbound",
          status: :failed,
          context: :inbound
        )

      assert inbound =~ "hero-x-circle"
      assert inbound =~ ~s(data-mg-context="inbound")
      refute inbound =~ "data-mg-status"

      delivery =
        render_component(&Components.outcome_badge/1,
          id: "ob-delivery",
          status: :delivered,
          context: :delivery
        )

      assert_class_badge(delivery, "delivered", "Delivered")
    end

    test "rejected renders badge-error + x-circle icon" do
      html = render_component(&Components.status_badge/1, status: :rejected, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-x-circle"
      assert html =~ "Rejected"
    end

    test "complained renders badge-error + exclamation-circle icon" do
      html = render_component(&Components.status_badge/1, status: :complained, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-exclamation-circle"
      assert html =~ "Complained"
    end

    test "unsubscribed renders badge-warning + bell-slash icon" do
      html = render_component(&Components.status_badge/1, status: :unsubscribed, size: :sm)
      assert html =~ "badge-warning"
      assert html =~ "hero-bell-slash"
      assert html =~ "Unsubscribed"
    end

    test "opened renders badge-success + envelope-open icon" do
      html = render_component(&Components.status_badge/1, status: :opened, size: :sm)
      assert html =~ "badge-success"
      assert html =~ "hero-envelope-open"
      assert html =~ "Opened"
    end

    test "clicked renders badge-success + hand-thumb-up icon" do
      html = render_component(&Components.status_badge/1, status: :clicked, size: :sm)
      assert html =~ "badge-success"
      assert html =~ "hero-hand-thumb-up"
      assert html =~ "Clicked"
    end

    test "autoresponded renders badge-outline + arrow-uturn-left icon" do
      html = render_component(&Components.status_badge/1, status: :autoresponded, size: :sm)
      assert html =~ "badge-outline"
      assert html =~ "hero-arrow-uturn-left"
      assert html =~ "Auto-replied"
    end

    test "unknown renders badge-outline + question-mark-circle icon" do
      html = render_component(&Components.status_badge/1, status: :unknown, size: :sm)
      assert html =~ "badge-outline"
      assert html =~ "hero-question-mark-circle"
      assert html =~ "Unknown"
    end
  end

  describe "status_badge/1 — inbound message outcomes" do
    test "accepted renders badge-success + check-circle icon" do
      html = render_component(&Components.status_badge/1, status: :accepted, size: :sm)
      assert html =~ "badge-success"
      assert html =~ "hero-check-circle"
      assert html =~ "Accepted"
    end

    test "no_match renders badge-warning + exclamation-triangle icon" do
      html = render_component(&Components.status_badge/1, status: :no_match, size: :sm)
      assert html =~ "badge-warning"
      assert html =~ "hero-exclamation-triangle"
      assert html =~ "Unrouted"
    end

    test "rejected (inbound) renders badge-error + x-circle icon" do
      html = render_component(&Components.status_badge/1, status: :rejected, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-x-circle"
      assert html =~ "Rejected"
    end

    test "bounced (inbound) renders badge-error + x-circle icon" do
      html = render_component(&Components.status_badge/1, status: :bounced, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-x-circle"
      assert html =~ "Bounced"
    end

    test "ignore renders badge-outline + minus-circle icon" do
      html = render_component(&Components.status_badge/1, status: :ignore, size: :sm)
      assert html =~ "badge-outline"
      assert html =~ "hero-minus-circle"
      assert html =~ "Ignored"
    end

    test "no_change renders a separate neutral badge" do
      html = render_component(&Components.status_badge/1, status: :no_change, size: :sm)
      assert html =~ "badge-outline"
      assert html =~ "No change"
      refute html =~ "Ignored"
    end

    test "failed_ingest renders badge-error + exclamation-circle icon" do
      html = render_component(&Components.status_badge/1, status: :failed_ingest, size: :sm)
      assert html =~ "badge-error"
      assert html =~ "hero-exclamation-circle"
      assert html =~ "Ingest failed"
    end
  end

  describe "status_badge/1 — timeline event markers (4 atoms)" do
    test "webhook_replay_requested renders badge-outline + arrow-path icon" do
      html =
        render_component(&Components.status_badge/1, status: :webhook_replay_requested, size: :sm)

      assert html =~ "badge-outline"
      assert html =~ "hero-arrow-path"
      assert html =~ "Replay requested"
    end

    test "webhook_replay_succeeded renders badge-success + check-circle icon (conflict resolution 4)" do
      html =
        render_component(&Components.status_badge/1, status: :webhook_replay_succeeded, size: :sm)

      assert html =~ "badge-success"
      assert html =~ "hero-check-circle"
      assert html =~ "Replay succeeded"
    end

    test "webhook_replay_failed renders badge-error + x-circle icon" do
      html =
        render_component(&Components.status_badge/1, status: :webhook_replay_failed, size: :sm)

      assert html =~ "badge-error"
      assert html =~ "hero-x-circle"
      assert html =~ "Replay failed"
    end

    test "reconciled renders badge-warning + exclamation-triangle icon" do
      html = render_component(&Components.status_badge/1, status: :reconciled, size: :sm)
      assert html =~ "badge-warning"
      assert html =~ "hero-exclamation-triangle"
      assert html =~ "Reconciled"
    end
  end

  describe "normalize_inbound_outcome/1" do
    test "maps :accept to :accepted" do
      assert Components.normalize_inbound_outcome(:accept) == :accepted
    end

    test "maps :reject to :rejected" do
      assert Components.normalize_inbound_outcome(:reject) == :rejected
    end

    test "maps :bounce to :bounced" do
      assert Components.normalize_inbound_outcome(:bounce) == :bounced
    end

    test "passes :no_match through unchanged" do
      assert Components.normalize_inbound_outcome(:no_match) == :no_match
    end

    test "passes :ignore through unchanged" do
      assert Components.normalize_inbound_outcome(:ignore) == :ignore
    end

    test "maps nil to the missing-history display state" do
      assert Components.normalize_inbound_outcome(nil) == :missing_history
    end
  end

  describe "delivery_display_status/1" do
    test "a downstream outcome event supersedes the :sent snapshot" do
      for event <- [
            :delivered,
            :opened,
            :clicked,
            :bounced,
            :complained,
            :rejected,
            :deferred,
            :unsubscribed
          ] do
        assert Components.delivery_display_status(%{status: :sent, last_event_type: event}) ==
                 event
      end
    end

    test "in-flight (handed off, no downstream outcome) reads as :dispatched" do
      assert Components.delivery_display_status(%{status: :sent, last_event_type: :dispatched}) ==
               :dispatched

      assert Components.delivery_display_status(%{status: :sent, last_event_type: :sent}) ==
               :dispatched

      assert Components.delivery_display_status(%{status: :sent, last_event_type: nil}) ==
               :dispatched

      # A non-outcome event (autoresponded/subscribed/unknown) is not a delivery state → still in-flight.
      assert Components.delivery_display_status(%{status: :sent, last_event_type: :unknown}) ==
               :dispatched
    end

    test "subscription feedback preserves confirmed delivery and automatic replies are explicit" do
      assert Components.delivery_display_status(%{
               status: :sent,
               last_event_type: :subscribed,
               delivery_confirmed: true
             }) == :delivered

      assert Components.delivery_display_status(%{status: :sent, last_event_type: :autoresponded}) ==
               :autoresponded
    end

    test "queued before dispatch reads as :queued" do
      assert Components.delivery_display_status(%{status: :queued, last_event_type: :queued}) ==
               :queued

      assert Components.delivery_display_status(%{status: :queued, last_event_type: nil}) ==
               :queued
    end

    test "failed and suppressed statuses are preserved" do
      assert Components.delivery_display_status(%{status: :failed, last_event_type: :failed}) ==
               :failed

      assert Components.delivery_display_status(%{
               status: :suppressed,
               last_event_type: :suppressed
             }) == :suppressed
    end
  end

  # One class badge: a single `[data-mg-status]` element whose only visible text is the
  # word, holding exactly one aria-hidden mark, with no label or title on the mark.
  defp assert_class_badge(html, class, word) do
    assert [badge] = html |> Floki.parse_fragment!() |> Floki.find("[data-mg-status]")
    assert Floki.attribute(badge, "data-mg-status") == [class]
    assert badge |> Floki.text() |> String.trim() == word
    assert [svg] = Floki.find(badge, "svg")
    assert Floki.attribute(svg, "aria-hidden") == ["true"]
    assert Floki.attribute(svg, "aria-label") == []
    assert Floki.attribute(svg, "title") == []
  end

  describe "G-168-6 rendered downstream Delivery status" do
    @tag :g_168_6
    test "a :delivered event is shown in both list layouts, detail, and Quick view" do
      assert_rendered_delivery_status(:delivered, "Delivered")
    end

    # The badge shows the delivery class (Phase 182, D-01). A bounce reads Failed; an
    # open with no failure behind it leaves the class at Sent, and the open itself is the
    # latest event beside it.
    @tag :g_168_6
    test "a :bounced event reads Failed in both list layouts, detail, and Quick view" do
      assert_rendered_delivery_status(:bounced, "Failed")
    end

    @tag :g_168_6
    test "an :opened event reads Sent in both list layouts, detail, and Quick view" do
      assert_rendered_delivery_status(:opened, "Sent")
    end
  end

  defp assert_rendered_delivery_status(event, expected_label) do
    delivery = %Mailglass.Outbound.Delivery{
      id: "g1686-#{event}",
      tenant_id: "g1686-account",
      status: :sent,
      last_event_type: event,
      last_event_at: ~U[2026-10-08 12:00:00Z],
      recipient: "operator@example.test",
      provider: "postmark",
      stream: :transactional,
      mailable: "G1686.Mailer"
    }

    list_html =
      render_component(&DeliveriesList.deliveries_list/1,
        deliveries: [delivery],
        show_account?: false
      )

    detail_html = render_component(&DetailHeader.detail_header/1, delivery: delivery)

    quick_view_html =
      render_component(&QuickView.quick_view/1,
        delivery: delivery,
        full_path: "/ops/mail?delivery_id=#{delivery.id}&full=1",
        close_path: "/ops/mail"
      )

    assert badge_text(list_html, "[data-testid='operator-deliveries-table'] .badge") ==
             [expected_label]

    assert badge_text(list_html, "[data-testid='operator-deliveries-cards'] .badge") ==
             [expected_label]

    assert badge_text(detail_html, "[data-testid='operator-detail-header'] .badge") ==
             [expected_label]

    assert badge_text(quick_view_html, "[data-testid='operator-quick-view'] .badge") ==
             [expected_label]
  end

  defp badge_text(html, selector) do
    html
    |> Floki.parse_document!()
    |> Floki.find(selector)
    |> Enum.map(&(Floki.text(&1) |> String.trim()))
  end

  test "inspection identity wraps long content and provides outcome help" do
    html =
      render_component(&Components.message_identity/1,
        subject: "Payment action needed",
        recipient: "billing@northstar.example",
        status: :bounced,
        context: :delivery,
        id: "inspection-outcome"
      )

    assert html =~ "Payment action needed"
    assert html =~ "billing@northstar.example"
    assert html =~ "overflow-wrap:anywhere"
    assert html =~ "could not be delivered"
    assert html =~ ~s(id="inspection-outcome-trigger")
  end

  describe "Phase 176 message_identity recipient label" do
    @describetag :phase176

    defp identity_line(context, recipient) do
      html =
        render_component(&Components.message_identity/1,
          subject: "Hello",
          recipient: recipient,
          status: :accept,
          context: context,
          id: "identity-#{context}"
        )

      [line] =
        html
        |> Floki.parse_document!()
        |> Floki.find("p.text-body.text-secondary")

      {line |> Floki.text() |> String.replace(~r/\s+/, " ") |> String.trim(),
       line |> Floki.find("span.text-base-content") |> Floki.text()}
    end

    test "context :inbound labels the recipient 'Delivered to'" do
      {text, value} = identity_line(:inbound, "support@example.com")
      assert String.starts_with?(text, "Delivered to")
      assert value == "support@example.com"
      refute String.starts_with?(text, "To ")
    end

    test "context :delivery keeps 'To'" do
      {text, value} = identity_line(:delivery, "billing@northstar.example")
      assert String.starts_with?(text, "To ")
      assert value == "billing@northstar.example"
      refute text =~ "Delivered to"
    end

    test "a missing Inbound recipient reads 'Delivered to' then 'Not recorded by provider'" do
      {text, value} = identity_line(:inbound, nil)
      assert String.starts_with?(text, "Delivered to")
      assert value == "Not recorded by provider"
      refute text =~ "Recipient not recorded"
    end

    test "a missing Delivery recipient keeps 'Recipient not recorded'" do
      {text, value} = identity_line(:delivery, nil)
      assert String.starts_with?(text, "To ")
      assert value == "Recipient not recorded"
      refute text =~ "Not recorded by provider"
    end
  end

  test "technical details disclose exact IDs without opening by default" do
    html =
      render_component(&Components.technical_details/1,
        id: "inspection-technical",
        inner_block: [%{inner_block: fn _, _ -> "exact-record-id" end}]
      )

    [details] = Floki.find(Floki.parse_document!(html), "details")
    refute Floki.attribute(details, "open") != []
    assert html =~ "exact-record-id"
    assert html =~ "Technical details"
  end

  test "a lone technical value is visible without a disclosure" do
    html =
      render_component(&Components.technical_details/1,
        id: "single-id",
        collapsible: false,
        inner_block: [%{inner_block: fn _, _ -> "exact-record-id" end}]
      )

    assert Floki.find(Floki.parse_document!(html), "details, summary") == []
    assert html =~ "exact-record-id"
    refute html =~ "Technical details"
  end

  @tag :phase175
  test "Phase 175 Delivery entry component carries quick-view origin with exact identity" do
    candidate = %{
      webhook_event_id: "f2bf8e9e-6be2-4d68-a391-dc90e737c340",
      provider_event_id: "same visible label",
      provider: "postmark",
      webhook_timestamp: ~U[2026-10-27 10:00:00Z],
      delivery_provider_message_id: "pm-component"
    }

    html =
      render_component(&ReplayAction.replay_action/1,
        replay_targets: %{status: :exact, candidate: candidate},
        origin: "quick_view",
        button_id: "operator-quick-view-replay-open-btn"
      )

    assert html =~ ~s(id="operator-quick-view-replay-open-btn")
    assert html =~ ~s(phx-value-origin="quick_view")
    assert html =~ "Replay is ready."
    refute html =~ ~s(phx-value-webhook_event_id="#{candidate.webhook_event_id}")
  end

  @tag :phase175
  test "Phase 175 Delivery entry component leaves unavailable replay explanatory and non-actionable" do
    html =
      render_component(&ReplayAction.replay_action/1,
        replay_targets: %{status: :unavailable, reason: :missing_replay_linkage},
        origin: "quick_view",
        button_id: "operator-quick-view-replay-open-btn"
      )

    assert html =~ "Replay is unavailable."
    assert html =~ "Historical rows without exact webhook linkage"
    refute html =~ ~s(id="operator-quick-view-replay-open-btn")
    refute html =~ ~s(data-testid="operator-replay-open")
  end

  describe "Phase 175 shared replay dialog shell" do
    @describetag :phase175

    test "Inbound wrapper keeps recorded Mailbox identity inside the accessible shell" do
      html =
        render_component(&InboundReplayModal.replay_modal/1,
          open?: true,
          record: %{id: "inbound-東京", tenant_id: "tenant-東京"},
          review: %{
            review_id: "review-inbound-東京",
            record_id: "inbound-東京",
            tenant_id: "tenant-東京",
            eligibility: %{status: :eligible, mailbox: "MyApp.Mailboxes.箱"}
          }
        )

      assert_shared_replay_shell(html,
        dialog_id: "inbound-replay-modal",
        close_id: "inbound-replay-close",
        confirm_id: "inbound-replay-confirm"
      )

      assert html =~ "inbound-東京"
      assert html =~ "Recorded Mailbox: MyApp.Mailboxes.箱"
      refute html =~ "provider receipt"
      [confirm] = Floki.find(Floki.parse_document!(html), "#inbound-replay-confirm")

      classes = confirm |> Floki.attribute("class") |> hd() |> String.split()
      assert "btn-primary" in classes
      refute "btn-error" in classes
    end

    test "Delivery wrapper uses the shell and retains stored webhook consequences" do
      candidate = %{
        webhook_event_id: "webhook-event-東京",
        provider_event_id: "provider-event-東京",
        provider: "postmark",
        webhook_timestamp: ~U[2026-10-27 10:00:00Z],
        delivery_provider_message_id: "provider-message-東京"
      }

      html =
        render_component(&OperatorReplayModal.replay_modal/1,
          open?: true,
          delivery: %{id: "delivery-東京"},
          replay_targets: %{status: :exact, candidate: candidate},
          selected_target_id: candidate.webhook_event_id,
          review_id: "review-東京",
          account_label: "Account 東京"
        )

      assert_shared_replay_shell(html,
        dialog_id: "operator-replay-modal",
        close_id: "operator-replay-close",
        confirm_id: "operator-replay-confirm"
      )

      assert html =~ "Account 東京"
      assert html =~ "webhook-event-東京"
      assert html =~ "POSTMARK"

      assert html =~
               "may add Events or update delivery records and suppressions across this Account"

      refute html =~ "Recorded Mailbox"
      refute html =~ "redeliver through the provider"
      [confirm] = Floki.find(Floki.parse_document!(html), "#operator-replay-confirm")

      assert Floki.attribute(confirm, "class")
             |> hd()
             |> String.split()
             |> Enum.member?("btn-primary")
    end
  end

  test "clickable identifiers expose the exact value and shared copy feedback" do
    html =
      render_component(&Components.copy_value/1, value: "exact-record-id", label: "Delivery ID")

    [button] = Floki.find(Floki.parse_document!(html), "button")
    assert Floki.attribute(button, "data-copy-value") == ["exact-record-id"]
    assert Floki.attribute(button, "data-copy-toast") == ["Delivery ID copied."]
    assert Floki.attribute(button, "aria-label") == ["Copy Delivery ID: exact-record-id"]
    assert Floki.text(button) =~ "exact-record-id"
  end

  test "a copy control's accessible name carries a hostile value as one escaped attribute" do
    value = ~s(a"b<c>d' onclick="x">)

    html = render_component(&Components.copy_value/1, value: value, label: "To address")

    assert [button] = Floki.find(Floki.parse_document!(html), "button")
    assert Floki.attribute(button, "aria-label") == ["Copy To address: " <> value]
    assert Floki.attribute(button, "data-copy-value") == [value]

    {"button", attrs, _children} = button
    names = attrs |> Enum.map(&elem(&1, 0)) |> Enum.sort()
    # No `title`: the accessible name is the aria-label, which contains the visible text
    # (WCAG 2.5.3), and no hover string carries meaning (D-09).
    assert names == ["aria-label", "class", "data-copy-toast", "data-copy-value", "type"]
  end

  describe "timestamp/1" do
    # The text a reader sees: tooltip removed, whitespace collapsed.
    defp time_text(html) do
      html
      |> Floki.parse_fragment!()
      |> Floki.find("time")
      |> Floki.text()
      |> String.replace(~r/\s+/, " ")
      |> String.trim()
    end

    test "a UTC datetime shows a compact zoned time and keeps the exact value for copying" do
      at = ~U[2026-06-14 14:32:05.000000Z]
      html = render_component(&Components.timestamp/1, at: at, class: "whitespace-nowrap")

      # The visible form is compact and ends in its zone; seconds and microseconds are not shown.
      assert time_text(html) == "Jun 14, 2026, 2:32 PM UTC"
      refute time_text(html) =~ "14:32:05"
      # Machine-readable ISO8601 (Z) for the client script to parse.
      assert html =~ ~s(datetime="2026-06-14T14:32:05.000000Z")
      assert html =~ "data-local-time"
      # The exact value stays in the data attributes, the copy value and the tooltip.
      assert html =~ ~s(data-utc="2026-06-14 14:32:05.000000 UTC")
      assert html =~ ~s(data-copy-value="2026-06-14 14:32:05.000000 UTC")
      assert html =~ "2026-06-14 14:32:05.000000 UTC • Click to copy"
      assert html =~ "mg-field-help-tooltip"
      # The control's name contains its visible text (WCAG 2.5.3) and names the exact copy.
      assert html =~
               ~s|aria-label="Copy Jun 14, 2026, 2:32 PM UTC (copies the exact UTC value 2026-06-14 14:32:05.000000 UTC)"|

      # No title attribute carries the time (D-09).
      refute html =~ "title="
      assert html =~ "<time"
      assert html =~ "data-timestamp-copy"
      assert html =~ "whitespace-nowrap"
      refute html =~ "data-local-time-supplement"
      assert html =~ "tabular-nums"
      refute html =~ "mono"
    end

    test "the zone is its own span: a line of its own below sm, inline from sm (D-08)" do
      html =
        render_component(&Components.timestamp/1, at: ~U[2026-06-14 14:32:05Z], copyable: false)

      [time] = Floki.find(Floki.parse_fragment!(html), "time")

      assert [text] = Floki.find(time, "[data-time-text]")
      # The trailing space is real text, so a whitespace-dropping reader never sees "PMUTC".
      assert Floki.text(text) == "Jun 14, 2026, 2:32 PM "
      assert [zone] = Floki.find(time, "[data-time-zone]")
      assert Floki.text(zone) == "UTC"
      assert Floki.attribute(zone, "class") == ["block sm:inline"]
    end

    test "a non-copyable timestamp stays a semantic time value without a nested control" do
      at = ~U[2026-06-14 14:32:05Z]
      html = render_component(&Components.timestamp/1, at: at, copyable: false, class: "block")

      assert html =~ "<time"
      assert html =~ "block"
      refute html =~ "data-timestamp-copy"
      refute html =~ "<button"
      # Its visible text is its name: no title and no aria-label replace it (D-09).
      refute html =~ "title="
      refute html =~ "aria-label"
      assert time_text(html) == "Jun 14, 2026, 2:32 PM UTC"
    end

    test "display_time/1 is compact, 12-hour, unpadded and ends in UTC" do
      assert Components.display_time(~U[2026-11-15 14:05:09.123456Z]) ==
               "Nov 15, 2026, 2:05 PM UTC"

      assert Components.display_time(~U[2026-01-02 00:05:00Z]) == "Jan 2, 2026, 12:05 AM UTC"
      assert Components.display_time(~U[2026-01-02 12:00:00Z]) == "Jan 2, 2026, 12:00 PM UTC"
      assert Components.display_time(~U[2026-12-31 23:59:59Z]) == "Dec 31, 2026, 11:59 PM UTC"
    end

    test "a precise UTC datetime shows a compact time but copies its fractional seconds" do
      at = ~U[2026-06-14 14:32:05.123400Z]
      html = render_component(&Components.timestamp/1, at: at)

      assert time_text(html) == "Jun 14, 2026, 2:32 PM UTC"
      assert html =~ ~s(data-copy-value="2026-06-14 14:32:05.123400 UTC")
      assert html =~ ~s(data-utc="2026-06-14 14:32:05.123400 UTC")
      assert Components.timestamp_value(at) == "2026-06-14 14:32:05.123400 UTC"
    end

    test "copy buttons expose exact values and an accessible status region" do
      html =
        render_component(&Components.copy_button/1, value: "evt-東京-Å", label: "Copy event ID")

      assert html =~ ~s(data-copy-value="evt-東京-Å")
      assert html =~ ~s(aria-label="Copy event ID")
      assert html =~ ~s(role="status")
      assert html =~ ~s(aria-live="polite")
      assert html =~ ~s(type="button")
    end

    test "nil renders the unavailable sentinel and no <time>" do
      html = render_component(&Components.timestamp/1, at: nil)

      assert html =~ "Unavailable"
      refute html =~ "<time"
    end
  end

  describe "flash/1" do
    test "errors are assertive, readable and have a keyboard-sized dismissal control" do
      html =
        render_component(&Components.flash/1,
          kind: :error,
          message: "Delivery failed. Retry the request."
        )

      assert html =~ ~s(role="alert")
      assert html =~ ~s(aria-live="assertive")
      assert html =~ "Delivery failed. Retry the request."
      assert html =~ ~s(phx-click="lv:clear-flash")
      assert html =~ ~s(phx-value-key="error")
      assert html =~ ~s(aria-label="Dismiss error message")
      assert html =~ "min-h-11 min-w-11"
      assert html =~ "[overflow-wrap:anywhere]"
    end
  end

  describe "nav_link/1 primitive contract" do
    test "active/current nav_link renders aria-current page, icon, visible label, and structural non-color cue" do
      html =
        render_component(&Components.nav_link/1,
          label: "Deliveries",
          icon: "hero-paper-airplane",
          href: "/ops/mail",
          active: true
        )

      assert_all(html, [
        ~s(aria-current="page"),
        "hero-paper-airplane",
        ">Deliveries</span>",
        "mg-nav-current",
        "font-bold"
      ])
    end

    test "inactive nav_link omits aria-current and keeps hover-ready class contract" do
      html =
        render_component(&Components.nav_link/1,
          label: "Inbound",
          icon: "hero-inbox-arrow-down",
          href: "/ops/mail/inbound"
        )

      refute html =~ ~s(aria-current="page")
      assert_all(html, ["hover:bg-base-100/60", "hover:text-base-content", "text-secondary"])
      refute html =~ "border-primary"
      refute html =~ "font-bold"
    end

    test "disabled nav_link has aria-disabled true and no LiveView navigation attribute" do
      html =
        render_component(&Components.nav_link/1,
          label: "Inbound unavailable",
          icon: "hero-inbox-arrow-down",
          href: "/ops/mail/inbound",
          disabled: true
        )

      assert html =~ ~s(aria-disabled="true")
      refute html =~ "data-phx-link"
      refute html =~ ~s(href=)
    end

    test "nav_link exposes focus-visible token contract" do
      html =
        render_component(&Components.nav_link/1,
          label: "Deliveries",
          icon: "hero-paper-airplane",
          href: "/ops/mail"
        )

      assert html =~ "mg-focus-ring"
    end

    test "nav_link loading not applicable in Phase 110" do
      html =
        render_component(&Components.nav_link/1,
          label: "Deliveries",
          icon: "hero-paper-airplane",
          href: "/ops/mail"
        )

      refute html =~ "aria-busy"
      refute html =~ "Resolving"
    end
  end

  describe "nav_pill/1 primitive contract" do
    test "active/current nav_pill renders aria-current page and structural non-color cue" do
      html =
        render_component(&Components.nav_pill/1,
          label: "Deliveries",
          href: "/ops/mail",
          active: true
        )

      assert_all(html, [
        ~s(aria-current="page"),
        "mg-nav-current",
        "font-bold",
        ">Deliveries</span>"
      ])
    end

    test "inactive nav_pill omits aria-current and keeps hover-ready class contract" do
      html = render_component(&Components.nav_pill/1, label: "Inbound", href: "/ops/mail/inbound")

      refute html =~ ~s(aria-current="page")
      assert_all(html, ["text-secondary", "hover:text-base-content"])
      refute html =~ "border-primary"
      refute html =~ "font-bold"
    end

    test "disabled nav_pill has aria-disabled true and no LiveView navigation attribute" do
      html =
        render_component(&Components.nav_pill/1,
          label: "Inbound unavailable",
          href: "/ops/mail/inbound",
          disabled: true
        )

      assert html =~ ~s(aria-disabled="true")
      refute html =~ "data-phx-link"
      refute html =~ ~s(href=)
    end

    test "nav_pill exposes focus-visible token contract" do
      html = render_component(&Components.nav_pill/1, label: "Deliveries", href: "/ops/mail")

      assert html =~ "mg-focus-ring"
    end

    test "nav_pill long-content state truncates with a title" do
      label = "Inbound records with an intentionally long label"
      html = render_component(&Components.nav_pill/1, label: label, href: "/ops/mail/inbound")

      assert html =~ ~s(title="#{label}")
      assert html =~ "truncate"
    end

    test "nav_pill loading not applicable in Phase 110" do
      html = render_component(&Components.nav_pill/1, label: "Inbound", href: "/ops/mail/inbound")

      refute html =~ "aria-busy"
      refute html =~ "Resolving"
    end
  end

  describe "tenant_chip/1 primitive contract" do
    test "tenant_chip with tenant renders icon and read-only tenant text" do
      html = render_component(&Components.tenant_chip/1, tenant: "tenant-alpha")

      assert_all(html, [
        "hero-building-office-2",
        "tenant-alpha",
        "Account currently in view: tenant-alpha"
      ])

      refute html =~ "phx-click"
    end

    test "tenant_chip no tenant renders explicit empty state copy" do
      html = render_component(&Components.tenant_chip/1, tenant: nil)

      assert html =~ "No account selected"
      assert html =~ ~s(title="Account currently in view")
    end

    test "tenant_chip long tenant ID truncates with title" do
      tenant = "tenant-00000000-1111-2222-3333-444444444444"
      html = render_component(&Components.tenant_chip/1, tenant: tenant)

      assert html =~ ~s(title="Account currently in view: #{tenant}")
      assert html =~ "truncate"
    end

    test "tenant_chip supports non-ASCII tenant text" do
      html = render_component(&Components.tenant_chip/1, tenant: "Muenchen-Tokyo-テナント")

      assert html =~ "Muenchen-Tokyo-テナント"
    end

    test "tenant_chip read-only non-loading applicability is explicit" do
      html = render_component(&Components.tenant_chip/1, tenant: "tenant-alpha")

      refute html =~ "aria-busy"
      refute html =~ "Resolving"
      refute html =~ "tabindex"
      refute html =~ ~s(role="button")
    end
  end

  describe "theme_picker/1 primitive contract" do
    test "theme_picker system selected renders a named group and exactly three radio inputs" do
      html = render_component(&Components.theme_picker/1, selected: :system)

      assert_all(html, ["<fieldset", ~s(aria-label="Appearance"), "System", "Light", "Dark"])
      refute html =~ "<legend"
      assert html =~ ~r/<span class="pointer-events-none">System<\/span>/
      assert html =~ ~r/<span class="pointer-events-none">Light<\/span>/
      assert html =~ ~r/<span class="pointer-events-none">Dark<\/span>/
      assert_all(html, ["hero-window", "hero-sun", "hero-moon"])

      assert_all(html, [
        ~s(aria-label="System"),
        ~s(aria-label="Light"),
        ~s(aria-label="Dark")
      ])

      assert radio_count(html) == 3
      assert html =~ ~r/value="system"[^>]*checked/
      assert Regex.scan(~r/\bchecked\b/, html) |> length() == 1
    end

    test "theme_picker light selected checks the light radio" do
      html = render_component(&Components.theme_picker/1, selected: :light)

      assert html =~ ~r/value="light"[^>]*checked/
    end

    test "theme_picker dark selected checks the dark radio" do
      html = render_component(&Components.theme_picker/1, selected: :dark)

      assert html =~ ~r/value="dark"[^>]*checked/
    end

    test "theme_picker disabled state disables the fieldset and option radios" do
      html = render_component(&Components.theme_picker/1, selected: :system, disabled: true)

      assert html =~ "<fieldset"
      assert html =~ "disabled"
      assert radio_count(html) == 3
    end

    test "theme_picker hover-ready and focus-visible option contracts are present" do
      html = render_component(&Components.theme_picker/1, selected: :system)

      assert_all(html, [
        "rounded-box",
        "mg-state-layer",
        "pointer-events-none",
        "hover:bg-base-100/70",
        "hover:text-base-content",
        "mg-focus-ring",
        "min-h-11",
        "min-w-11"
      ])
    end

    test "theme_picker event passthrough renders set_theme phx-click and per-option values" do
      html = render_component(&Components.theme_picker/1, selected: :system, event: "set_theme")

      assert html =~ ~s(phx-click="set_theme")

      assert_all(html, [
        ~s(phx-value-theme="system"),
        ~s(phx-value-theme="light"),
        ~s(phx-value-theme="dark")
      ])
    end

    test "theme_picker uses native radios and no aria-pressed toggle buttons" do
      html = render_component(&Components.theme_picker/1, selected: :system)

      assert radio_count(html) == 3
      refute html =~ "aria-pressed"
      refute html =~ ~s(data-theme="system")
      refute html =~ "localStorage"
      refute html =~ "matchMedia"
    end

    test "theme_picker loading not applicable in Phase 110" do
      html = render_component(&Components.theme_picker/1, selected: :system)

      refute html =~ "aria-busy"
      refute html =~ "Resolving"
    end
  end

  describe "stat_card/1 primitive contract" do
    test "stat_card neutral severity renders icon plus visible label plus semantic color" do
      html =
        render_component(&Components.stat_card/1,
          label: "All clear",
          value: 0,
          severity: :neutral
        )

      assert_stat_markers(html, "hero-minus-circle", "All clear", "text-secondary")
    end

    test "stat_card info severity renders icon plus visible label plus semantic color" do
      html =
        render_component(&Components.stat_card/1, label: "Queued", value: 12, severity: :info)

      assert_stat_markers(html, "hero-information-circle", "Info", "text-primary")
    end

    test "stat_card success severity renders icon plus visible label plus semantic color" do
      html =
        render_component(&Components.stat_card/1,
          label: "Delivered",
          value: 144,
          severity: :success
        )

      assert_stat_markers(html, "hero-check-circle", "Healthy", "text-success")
    end

    test "stat_card warning severity renders icon plus visible label plus semantic color" do
      html =
        render_component(&Components.stat_card/1, label: "Deferred", value: 3, severity: :warning)

      assert_stat_markers(html, "hero-exclamation-triangle", "Needs attention", "text-warning")
    end

    test "stat_card error severity renders icon plus visible label plus semantic color" do
      html =
        render_component(&Components.stat_card/1, label: "Failed", value: 2, severity: :error)

      assert_stat_markers(html, "hero-x-circle", "Problem", "text-error")
    end

    test "stat_card empty/no-data state renders meaningful copy" do
      html = render_component(&Components.stat_card/1, label: "Events", value: nil, state: :empty)

      assert html =~ "No data yet"
      refute html =~ ">—<"
    end

    test "stat_card loading/resolving state is applicable and exposes aria-busy" do
      html =
        render_component(&Components.stat_card/1,
          label: "Delivery health",
          state: :loading,
          severity: :info
        )

      assert html =~ ~s(aria-busy="true")
      assert html =~ "Resolving"
    end

    test "stat_card unavailable state renders explicit unavailable copy" do
      html =
        render_component(&Components.stat_card/1,
          label: "Provider status",
          state: :unavailable,
          severity: :error
        )

      assert html =~ "Unavailable"
      assert html =~ "Problem"
    end

    test "stat_card long-label state remains visible without hover" do
      label = "Delivery health metric with an intentionally long descriptive label"

      html =
        render_component(&Components.stat_card/1, label: label, value: 42, severity: :success)

      assert html =~ label
      assert html =~ "break-words"
      assert html =~ "overflow-wrap:anywhere"
      refute html =~ "title=\"#{label}\""
      refute html =~ "truncate"
    end

    test "stat_card hint uses shared hover focus and tap help" do
      hint = "Open Deliveries to find the affected message and retry from evidence."

      html =
        render_component(&Components.stat_card/1,
          label: "Recent failures",
          value: 2,
          severity: :error,
          hint: hint
        )

      assert html =~ "mg-field-help"
      assert html =~ "mg-field-help-tooltip"
      assert html =~ ~s(role="tooltip")
      assert html =~ ~s(aria-expanded="false")
      assert html =~ "hero-information-circle"
      assert html =~ ~s(class="sr-only")
      assert html =~ hint
    end

    test "stat_card hint does not render an unexplained action cue" do
      hint = "Review these facts in the delivery timeline."

      html =
        render_component(&Components.stat_card/1,
          label: "Recent failures",
          value: 2,
          severity: :error,
          hint: hint
        )

      assert html =~ hint
      refute html =~ "Open"
      refute html =~ "hero-arrow-up-right"
      assert html =~ "Help for Recent failures"
      refute html =~ ~s(role="button")
    end

    test "stat_card long-value state is tabular and wraps without hover" do
      value = "123456789012345678901234567890"

      html =
        render_component(&Components.stat_card/1,
          label: "Volume",
          value: value,
          severity: :neutral
        )

      assert_all(html, [
        "tabular-nums",
        "break-all",
        "whitespace-normal",
        "overflow-wrap:anywhere",
        value
      ])

      refute html =~ "title=\"#{value}\""
    end

    test "stat_card is non-interactive unless a future attr makes it actionable" do
      html =
        render_component(&Components.stat_card/1, label: "Volume", value: 1, severity: :neutral)

      refute html =~ "phx-click"
      refute html =~ "tabindex"
      refute html =~ ~s(role="button")
    end
  end

  describe "data_state/1 — four distinct data-state kinds (DATA-03 contract)" do
    test "empty kind renders data-state-empty testid, hero-inbox, text-secondary, title, and body" do
      html =
        render_component(&Components.data_state/1,
          kind: :empty,
          title: "No deliveries",
          body: "No Deliveries have been recorded yet."
        )

      assert html =~ ~s(data-testid="data-state-empty")
      assert html =~ "hero-inbox"
      assert html =~ "text-secondary"
      assert html =~ "No deliveries"
      assert html =~ "No Deliveries have been recorded yet."
    end

    test "error kind renders data-state-error testid, hero-exclamation-circle, text-error" do
      html =
        render_component(&Components.data_state/1,
          kind: :error,
          title: "Delivery data unavailable",
          body: "There was a problem loading Deliveries. Try refreshing the page."
        )

      assert html =~ ~s(data-testid="data-state-error")
      assert html =~ "hero-exclamation-circle"
      assert html =~ "text-error"
    end

    test "permission_denied kind renders data-state-permission-denied testid, hero-lock-closed, text-warning" do
      html =
        render_component(&Components.data_state/1,
          kind: :permission_denied,
          title: "Access restricted",
          body: "You don't have permission to view Deliveries for this account."
        )

      assert html =~ ~s(data-testid="data-state-permission-denied")
      assert html =~ "hero-lock-closed"
      assert html =~ "text-warning"
    end

    test "stale kind renders data-state-stale testid, hero-clock, text-secondary" do
      html =
        render_component(&Components.data_state/1,
          kind: :stale,
          title: "Data may be out of date",
          body: "The Deliveries shown here may not reflect recent activity."
        )

      assert html =~ ~s(data-testid="data-state-stale")
      assert html =~ "hero-clock"
      assert html =~ "text-secondary"
    end

    test "distinctness — empty and error have different testids, permission_denied differs from empty in icon and testid" do
      empty_html =
        render_component(&Components.data_state/1,
          kind: :empty,
          title: "No deliveries",
          body: "No deliveries have been recorded yet."
        )

      error_html =
        render_component(&Components.data_state/1,
          kind: :error,
          title: "Data unavailable",
          body: "There was a problem loading data."
        )

      permission_html =
        render_component(&Components.data_state/1,
          kind: :permission_denied,
          title: "Access restricted",
          body: "You don't have permission."
        )

      # empty testid differs from error testid
      assert empty_html =~ ~s(data-testid="data-state-empty")
      refute empty_html =~ ~s(data-testid="data-state-error")
      assert error_html =~ ~s(data-testid="data-state-error")
      refute error_html =~ ~s(data-testid="data-state-empty")

      # permission_denied uses a different icon than empty (security: must not look like no-data)
      assert permission_html =~ "hero-lock-closed"
      refute permission_html =~ "hero-inbox"
      assert permission_html =~ ~s(data-testid="data-state-permission-denied")
      refute permission_html =~ ~s(data-testid="data-state-empty")
    end

    test "icon is aria-hidden and title renders in a visible h3 (a11y: decorative icon, visible text)" do
      html =
        render_component(&Components.data_state/1,
          kind: :empty,
          title: "No deliveries",
          body: "No deliveries have been recorded yet."
        )

      assert html =~ ~s(aria-hidden="true")
      assert html =~ "<h3"
      assert html =~ "No deliveries"
    end
  end

  describe "stat_card/1 — DATA-02 meaningful-text contract lock" do
    test "state :empty renders empty_text, never a bare dash placeholder" do
      html =
        render_component(&Components.stat_card/1,
          label: "Deliveries",
          state: :empty,
          severity: :neutral
        )

      assert html =~ "No data yet"
      refute html =~ ">—<"
      refute html =~ ">___<"
    end

    test "state :unavailable renders unavailable_text, never a bare dash placeholder" do
      html =
        render_component(&Components.stat_card/1,
          label: "Provider status",
          state: :unavailable,
          severity: :error
        )

      assert html =~ "Unavailable"
      refute html =~ ">—<"
    end

    test "state :loading renders loading_text, never a bare dash placeholder" do
      html =
        render_component(&Components.stat_card/1,
          label: "Delivery health",
          state: :loading,
          severity: :info
        )

      assert html =~ "Resolving"
      refute html =~ ">—<"
    end

    test "severity :neutral renders visible 'All clear' label plus hero-minus-circle icon and text-secondary class (all-clear reads as real state)" do
      html =
        render_component(&Components.stat_card/1,
          label: "All-clear status",
          value: "All clear",
          severity: :neutral
        )

      assert html =~ "All clear"
      assert html =~ "hero-minus-circle"
      assert html =~ "text-secondary"
    end

    test "value: nil with default state falls back to empty_text, not a dash" do
      html =
        render_component(&Components.stat_card/1,
          label: "Bounces",
          value: nil,
          severity: :neutral
        )

      assert html =~ "No data yet"
      refute html =~ ">—<"
    end
  end

  describe "filter_field/1 and filter_section/1 primitive contract" do
    test "filter_section renders semantic fieldset without fieldset-grid layout collapse" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Components.filter_section
          title="Filters"
          description="Show email activity for one account, then narrow by provider, status, event, or time."
        >
          <p data-testid="slotted-filter-field">Status field</p>
        </Components.filter_section>
        """)

      assert_all(html, [
        "<fieldset",
        "<legend",
        "Filters",
        "Show email activity for one account",
        "max-w-prose",
        "text-pretty",
        "grid min-w-0 gap-md",
        ~s(data-testid="slotted-filter-field")
      ])

      fieldset_class =
        html
        |> Floki.parse_document!()
        |> Floki.find("fieldset")
        |> List.first()
        |> Floki.attribute("class")
        |> List.first()

      assert fieldset_class =~ "w-full"
      refute fieldset_class =~ ~r/(^|\s)grid(\s|$)/
    end

    test "filter_field text input connects label, help, error, invalid state, and form metadata" do
      form = filters_form(%{"status" => "deferred"})

      html =
        render_component(&Components.filter_field/1,
          field: form[:status],
          type: :text,
          label: "Status",
          help: "Filter deliveries by delivery status.",
          error: "Status was not applied. Choose a listed status."
        )

      assert_all(html, [
        ~s(<label for="filters_status"),
        ~s(id="filters_status"),
        ~s(name="filters[status]"),
        ~s(value="deferred"),
        ~s(id="filters_status-help"),
        ~s(id="filters_status-error"),
        ~s(aria-describedby="filters_status-help filters_status-error"),
        ~s(aria-invalid="true"),
        "Filter deliveries by delivery status.",
        "Action needed",
        "Status was not applied. Choose a listed status."
      ])
    end

    test "filter_field select renders prompt, options, stable id, and selected value" do
      form = filters_form(%{"status" => "delivered"})

      html =
        render_component(&Components.filter_field/1,
          field: form[:status],
          type: :select,
          label: "Status",
          prompt: "Any status",
          options: [{"Delivered", "delivered"}, {"Bounced", "bounced"}]
        )

      assert_all(html, [
        ~s(<label for="filters_status"),
        ~s(<select),
        ~s(id="filters_status"),
        ~s(name="filters[status]"),
        ~s(<option value="">Any status</option>),
        ~s(value="delivered" selected>),
        "Delivered",
        "Bounced"
      ])
    end

    test "filter_field invalid select renders recovery copy and non-color cue" do
      form = filters_form(%{"status" => "unknown"})

      html =
        render_component(&Components.filter_field/1,
          field: form[:status],
          type: :select,
          label: "Status",
          options: [{"Delivered", "delivered"}, {"Bounced", "bounced"}],
          error: "Status was not applied. Choose a listed status."
        )

      assert_all(html, [
        ~s(aria-invalid="true"),
        ~s(id="filters_status-error"),
        "select-error",
        "hero-exclamation-circle",
        "Action needed",
        "Status was not applied. Choose a listed status."
      ])
    end

    test "filter_field disabled text control uses real disabled state" do
      form = filters_form(%{"provider" => "postmark"})

      html =
        render_component(&Components.filter_field/1,
          field: form[:provider],
          type: :text,
          label: "Provider",
          disabled: true
        )

      assert_all(html, [
        ~s(id="filters_provider"),
        ~s(name="filters[provider]"),
        ~s(value="postmark"),
        "disabled",
        "bg-base-200",
        "text-secondary"
      ])

      refute html =~ "readonly"
    end

    test "filter_field read-only text control uses native readonly without disabled" do
      form = filters_form(%{"provider" => "postmark"})

      html =
        render_component(&Components.filter_field/1,
          field: form[:provider],
          type: :text,
          label: "Provider",
          readonly: true
        )

      assert_all(html, [
        ~s(id="filters_provider"),
        ~s(name="filters[provider]"),
        ~s(value="postmark"),
        "readonly",
        "bg-base-200",
        "text-base-content"
      ])

      refute html =~ "disabled"
    end

    test "filter_field read-only select renders display text and hidden submitted value" do
      form = filters_form(%{"status" => "delivered"})

      html =
        render_component(&Components.filter_field/1,
          field: form[:status],
          type: :select,
          label: "Status",
          readonly: true,
          options: [{"Delivered", "delivered"}, {"Bounced", "bounced"}]
        )

      assert_all(html, [
        ~s(<label for="filters_status"),
        ~s(id="filters_status"),
        ~s(aria-readonly="true"),
        "Read-only value",
        "Delivered",
        ~s(type="hidden"),
        ~s(name="filters[status]"),
        ~s(value="delivered")
      ])

      refute html =~ "<select"
      refute html =~ "disabled"
    end
  end

  describe "operator and inbound filter wrappers consume shared primitives" do
    test "operator wrapper renders stable primitive-backed controls in delivery filter order" do
      form =
        filters_form(%{
          "provider" => "postmark",
          "event" => "delivered",
          "window_hours" => "168"
        })

      # The email search leads the form and lives outside the collapsible panel, so it is
      # its own wrapper; the other filters follow in the panel.
      search_html = render_component(&OperatorFiltersForm.search_field/1, form: form)

      window_html =
        render_component(&OperatorFiltersForm.window_field/1,
          form: form,
          window_options: [{"Last 24 hours", "24"}, {"Last 7 days", "168"}]
        )

      other_html =
        window_html <>
          render_component(&OperatorFiltersForm.more_fields/1,
            form: form,
            event_values: [:dispatched, :delivered],
            provider_options: [{"Postmark", "postmark"}, {"SendGrid", "sendgrid"}],
            errors: %{"event" => "Status was not applied. Choose a listed status."}
          )

      html = search_html <> other_html

      assert_all(search_html, [
        ~s(<label for="filters_search"),
        "Email address",
        ~s(id="filters_search"),
        ~s(name="filters[search]"),
        ~s(type="search"),
        ~s(phx-hook="FilterSearchSync"),
        "Also matches subjects."
      ])

      refute search_html =~ "<fieldset"

      assert_all(html, [
        "<fieldset",
        "<legend",
        "More filters",
        ~s(<select),
        ~s(<label for="filters_provider"),
        ~s(<select),
        ~s(id="filters_provider"),
        ~s(name="filters[provider]"),
        ~s(<option value="">Any provider</option>),
        ~s(<option value="postmark" selected>),
        "Postmark",
        "Provider",
        # The latest recorded event filter is backed by the :event field.
        ~s(<label for="filters_event"),
        ~s(<select),
        ~s(id="filters_event"),
        ~s(name="filters[event]"),
        ~s(<option value="">Any status</option>),
        ~s(<option value="delivered" selected>),
        "Status was not applied. Choose a listed status.",
        ~s(aria-describedby="filters_event-help filters_event-error"),
        ~s(aria-invalid="true"),
        ~s(<label for="filters_window_hours"),
        "Time window",
        ~s(id="filters_window_hours"),
        ~s(name="filters[window_hours]"),
        ~s(<option value="168" selected>),
        "Last 7 days"
      ])

      assert field_order(html, [
               "Email address",
               "Time window",
               "Latest recorded event",
               "Provider"
             ])

      refute other_html =~ ~s(name="filters[search]")
      refute html =~ ~s(name="filters[tenant_id]")
      refute html =~ ~s(name="filters[status]")
    end

    test "inbound wrapper renders stable primitive-backed controls in inbound filter order" do
      form =
        filters_form(%{
          "provider" => "mailgun",
          "outcome" => "accept",
          "window_hours" => "168",
          "search" => "invoice"
        })

      html =
        render_component(&InboundFiltersForm.fields/1,
          form: form,
          outcome_values: [:no_match, :accept],
          window_options: [{"Last 24 hours", "24"}, {"Last 7 days", "168"}],
          errors: %{"outcome" => "Mailbox outcome was not applied. Choose a listed outcome."}
        )

      assert_all(html, [
        "<fieldset",
        "<legend",
        "Filters",
        ~s(<select),
        ~s(<label for="filters_provider"),
        ~s(id="filters_provider"),
        ~s(name="filters[provider]"),
        "Provider",
        ~s(<label for="filters_outcome"),
        ~s(<select),
        ~s(id="filters_outcome"),
        ~s(name="filters[outcome]"),
        ~s(<option value="">Any outcome</option>),
        ~s(<option value="accept" selected>),
        "Mailbox outcome",
        "Mailbox outcome was not applied. Choose a listed outcome.",
        ~s(aria-describedby="filters_outcome-help filters_outcome-error"),
        ~s(aria-invalid="true"),
        ~s(<label for="filters_window_hours"),
        "Time window",
        ~s(<label for="filters_search"),
        ~s(id="filters_search"),
        ~s(name="filters[search]"),
        "Search"
      ])

      assert field_order(html, ["Search", "Time window", "Mailbox outcome", "Provider"])
      refute html =~ ~s(name="filters[tenant_id]")
    end
  end

  describe "card/1 — thin group-surface shell (D-01/D-02)" do
    test "padding={:md} renders the rounded-box surface with p-md and inner_block" do
      html = render_component(&Components.card/1, %{padding: :md, inner_block: card_body()})

      assert html =~ "rounded-box"
      assert html =~ "border border-base-300"
      assert html =~ "bg-base-200"
      assert html =~ "p-md"
      refute html =~ "p-lg"
      assert html =~ "card body"
    end

    test "padding={:lg} renders p-lg instead of p-md" do
      html = render_component(&Components.card/1, %{padding: :lg, inner_block: card_body()})

      assert html =~ "p-lg"
      refute html =~ "p-md"
    end

    test "padding defaults to :md when the attr is omitted" do
      html = render_component(&Components.card/1, %{inner_block: card_body()})

      assert html =~ "p-md"
      refute html =~ "p-lg"
    end

    test "forwards arbitrary data-* attributes and class overrides through :global @rest" do
      html =
        render_component(&Components.card/1, %{
          "data-testid" => "group-shell",
          "data-group-card" => "true",
          class: "extra-class",
          inner_block: card_body()
        })

      assert html =~ ~s(data-testid="group-shell")
      assert html =~ ~s(data-group-card="true")
      assert html =~ "extra-class"
    end
  end

  defp card_body, do: [%{inner_block: fn _, _ -> "card body" end}]

  defp assert_shared_replay_shell(html, ids) do
    document = Floki.parse_document!(html)
    [dialog] = Floki.find(document, "##{Keyword.fetch!(ids, :dialog_id)}")
    [shell] = Floki.find(document, ".motion-tab-swap")
    [close] = Floki.find(document, "##{Keyword.fetch!(ids, :close_id)}")
    [confirm] = Floki.find(document, "##{Keyword.fetch!(ids, :confirm_id)}")

    assert Floki.attribute(dialog, "role") == ["dialog"]
    assert Floki.attribute(dialog, "aria-modal") == ["true"]
    assert Floki.attribute(dialog, "aria-labelledby") != []
    assert Floki.attribute(dialog, "aria-describedby") != []
    assert Floki.attribute(dialog, "phx-hook") == ["ModalFocusTrap"]
    assert Floki.attribute(shell, "class") |> hd() |> String.split() |> Enum.member?("p-md")
    assert Floki.find(document, ~s([data-focus-trap="start"])) != []
    assert Floki.find(document, ~s([data-focus-trap="end"])) != []
    assert Floki.attribute(close, "aria-label") == ["Close"]
    assert Floki.attribute(close, "phx-click") == ["close_replay"]

    assert Floki.text(confirm) =~ "Confirm replay"
  end

  defp assert_all(html, markers) do
    Enum.each(markers, fn marker -> assert html =~ marker end)
  end

  defp assert_stat_markers(html, icon, label, color_class) do
    assert_all(html, [icon, label, color_class, "tabular-nums", "text-display"])
  end

  defp radio_count(html), do: length(Regex.scan(~r/type="radio"/, html))

  defp filters_form(params) do
    Phoenix.HTML.FormData.to_form(params, as: :filters)
  end

  defp field_order(html, labels) do
    labels
    |> Enum.reduce_while(-1, fn label, previous_index ->
      case :binary.match(html, label) do
        {index, _length} when index > previous_index -> {:cont, index}
        _missing_or_out_of_order -> {:halt, :out_of_order}
      end
    end)
    |> is_integer()
  end
end
