defmodule MailglassAdmin.OperatorLiveTest do
  use MailglassAdmin.LiveViewCase, async: false

  import Ecto.Query

  alias Mailglass.Events.Event
  alias Mailglass.IdempotencyKey
  alias MailglassInbound.InboundRecords.InboundEvidence
  alias MailglassInbound.InboundRecords.ExecutionRun
  alias MailglassInbound.InboundRecords.InboundRecord
  alias Mailglass.Outbound.Delivery
  alias MailglassAdmin.Components
  alias MailglassAdmin.Operator.DeliveriesList
  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.SuppressionCard
  alias MailglassAdmin.TestSupport.AbsenceLive
  alias MailglassAdmin.TestSupport.OperatorFixtures
  alias MailglassAdmin.TestRepo
  alias Mailglass.Webhook.WebhookEvent

  @tenant_id "test-tenant"
  @base_path "/ops/mail"
  @theme_cookie MailglassAdmin.Theme.cookie_name()

  # Arms a flowing verdict and a zero stuck-queued count for the mount that follows.
  defp arm_earned_all_clear! do
    on_exit(&OperatorFixtures.clear_absence_reader!/0)

    OperatorFixtures.arm_absence_reader!(AbsenceLive.flowing_verdict(),
      queue_reader: AbsenceLive.queue_result(0)
    )
  end

  describe "operator surface" do
    test "refreshes the current tenant delivery list from PubSub without a page reload", %{
      conn: conn
    } do
      delivery = insert_delivery!(last_event_type: :sent, status: :sent)
      conn = operator_conn(conn)

      {:ok, view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ "Sent"
      assert has_element?(view, "[data-testid='operator-delivery-row']", "Sent")
      refute has_element?(view, "[data-testid='operator-delivery-row']", "Latest event")

      updated =
        delivery
        |> Ecto.Changeset.change(
          last_event_type: :delivered,
          last_event_at: DateTime.utc_now()
        )
        |> TestRepo.update!()

      Phoenix.PubSub.broadcast(
        Mailglass.PubSub,
        Mailglass.PubSub.Topics.events(@tenant_id),
        {:delivery_updated, updated.id, :delivered, %{tenant_id: "foreign-tenant"}}
      )

      _html = render(view)
      assert has_element?(view, "[data-testid='operator-delivery-row']", "Sent")

      Phoenix.PubSub.broadcast(
        Mailglass.PubSub,
        Mailglass.PubSub.Topics.events(@tenant_id),
        {:delivery_updated, updated.id, :delivered, %{tenant_id: @tenant_id}}
      )

      _html = render(view)
      refute has_element?(view, "[data-testid='operator-delivery-row']", "Sent")
      assert has_element?(view, "[data-testid='operator-delivery-row']", "Delivered")
    end

    test "refreshes selected full-detail evidence while preserving URL-backed filters", %{
      conn: conn
    } do
      delivery = insert_delivery!(last_event_type: :sent, status: :sent, provider: "postmark")
      _sent = insert_event!(delivery, type: :sent)
      conn = operator_conn(conn)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "provider" => "postmark",
            "delivery_id" => delivery.id,
            "full" => "1"
          })
        )

      refute has_element?(view, "[data-testid='operator-timeline-event']", "Delivered")

      occurred_at = DateTime.utc_now()
      _delivered = insert_event!(delivery, type: :delivered, occurred_at: occurred_at)

      updated =
        delivery
        |> Ecto.Changeset.change(last_event_type: :delivered, last_event_at: occurred_at)
        |> TestRepo.update!()

      Phoenix.PubSub.broadcast(
        Mailglass.PubSub,
        Mailglass.PubSub.Topics.events(@tenant_id),
        {:delivery_updated, updated.id, :delivered, %{tenant_id: @tenant_id}}
      )

      _html = render(view)
      assert has_element?(view, "[data-testid='operator-timeline-event']", "Delivered")
      assert has_element?(view, "[data-testid='operator-detail-header']")

      assert has_element?(
               view,
               "[data-testid='operator-detail-back'][href*='provider=postmark']"
             )
    end

    test "renders the full-width list and no overlay when no delivery is selected", %{conn: conn} do
      delivery = insert_delivery!(recipient: "selected@example.com")
      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ "Activity"
      assert html =~ ~s(data-testid="operator-master-detail")
      assert html =~ delivery.recipient
      refute html =~ "s*******@e******.com"
      # No selection → the list stands alone; the Quick view overlay and the full
      # detail are both absent until a record is focused.
      refute html =~ ~s(data-testid="operator-quick-view")
      refute html =~ ~s(data-testid="operator-detail-header")
      refute html =~ "Event timeline"
      # Orientation strip is empty-pane-only: absent on a populated view,
      # present only in genuine no-data.
      refute html =~ ~s(data-testid="deliveries-orientation")
    end

    test "renders a single calm pane (empty-truly + orientation strip) in genuine no-data (no rows, no active filters)",
         %{conn: conn} do
      conn = operator_conn(conn)

      # No delivery inserted + default filter params → filters_active?/1 is false.
      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ "No activity in this time window"

      assert html =~
               "No emails have been recorded for this Account during the selected time window."

      # Single calm pane: the empty-truly state + the orientation strip (its only location).
      assert html =~ ~s(data-testid="operator-empty-truly")
      assert html =~ ~s(data-testid="deliveries-orientation")

      # The filters toolbar (the only scope-widening vector) and the entire master-detail
      # grid are withheld — so the nested "Select a delivery…" helper does not render here.
      refute html =~ ~s(data-testid="operator-filters")
      refute html =~ ~s(data-testid="operator-master-detail")
      refute html =~ "Select a delivery to inspect its event timeline and suppression state."
    end

    test "applies filters through URL-backed state", %{conn: conn} do
      conn = operator_conn(conn)

      matching =
        insert_delivery!(
          recipient: "match@example.com",
          provider: "postmark",
          status: :sent,
          last_event_type: :delivered
        )

      _other =
        insert_delivery!(
          recipient: "skip@example.com",
          provider: "sendgrid",
          status: :failed,
          last_event_type: :failed
        )

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      html = render(view)
      assert html =~ ~s(<option value="">Any provider</option>)
      assert html =~ ~s(<option value="postmark")
      assert html =~ "Postmark"
      assert html =~ ~s(<option value="sendgrid")
      assert html =~ "SendGrid"
      refute html =~ "Apply filters"
      refute html =~ "phx-disable-with"
      assert html =~ "Open delivery"

      view
      |> form("#operator-filters",
        filters: %{
          "provider" => "postmark",
          "event" => "delivered",
          "window_hours" => "168"
        }
      )
      |> render_submit()

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "provider" => "postmark",
          "event" => "delivered",
          "window_hours" => "168",
          "view" => "deliveries"
        })
      )

      html = render(view)

      assert html =~ "match@example.com"
      assert html =~ matching.recipient
      refute html =~ "skip@example.com"
      assert selected_filter_value(html, "#filters_provider") == "postmark"
      assert html =~ ~s(<option value="delivered" selected)
    end

    test "no-match (active filters, zero rows) keeps the filters toolbar and withholds the orientation strip",
         %{conn: conn} do
      conn = operator_conn(conn)

      # A delivered delivery exists, but the active status filter (bounced) matches nothing →
      # @deliveries == [] AND filters_active?/1 is true (the no-match state, not no-data).
      insert_delivery!(
        recipient: "only-sent@example.com",
        provider: "postmark",
        status: :sent,
        last_event_type: :delivered
      )

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "bounced"
          })
        )

      # Toolbar kept so the operator retains the Clear-filters escape; in-pane no-match copy present.
      assert html =~ ~s(data-testid="operator-filters")
      assert html =~ ~s(data-testid="operator-empty-filtered")
      # Orientation strip is genuine-no-data only → absent in no-match.
      refute html =~ ~s(data-testid="deliveries-orientation")
    end

    test "provider select preserves unknown deep-link provider values", %{conn: conn} do
      conn = operator_conn(conn)

      insert_delivery!(
        recipient: "known-provider@example.com",
        provider: "postmark",
        status: :sent,
        last_event_type: :delivered
      )

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "provider" => "resend"
          })
        )

      assert selected_filter_value(html, "#filters_provider") == "resend"
      assert html =~ "Resend"
    end

    test "invalid URL-backed filters render recovery copy without narrowing tenant reads", %{
      conn: conn
    } do
      conn = operator_conn(conn)

      insert_delivery!(
        recipient: "match@example.com",
        provider: "postmark",
        status: :sent,
        last_event_type: :delivered
      )

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "not-real",
            "window_hours" => "0"
          })
        )

      assert html =~ "Latest recorded event was not applied. Choose a listed event."
      assert html =~ "Time window was not applied. Choose a positive listed time window."
      assert html =~ "match@example.com"
      assert selected_filter_value(html, "#filters_window_hours") == "0"
      assert html =~ "Latest recorded event"
      refute html =~ "not-listed"
      # Inspect the filter's option selection directly: the full LiveView document
      # includes the Phoenix client bundle, which contains this test value as code.
      document = Floki.parse_document!(html)
      # The rejected value stays selected as a "Not applied" option (D-12): the select
      # never shows its prompt beside the "was not applied" error.
      assert selected_filter_value(html, "#filters_event") == "not-real"

      assert document
             |> Floki.find("#filters_event option[value='not-real']")
             |> Floki.text()
             |> String.trim() == "Not applied: not-real"
    end

    test "invalid submitted filters render recovery copy and do not push a patch", %{
      conn: conn
    } do
      conn = operator_conn(conn)

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      html =
        render_hook(view, "apply_filters", %{
          "filters" => %{
            "tenant_id" => @tenant_id,
            "provider" => "",
            "event" => "not-real",
            "window_hours" => "-5"
          }
        })

      assert html =~ "Latest recorded event was not applied. Choose a listed event."
      assert html =~ "Time window was not applied. Choose a positive listed time window."
      assert selected_filter_value(html, "#filters_window_hours") == "-5"

      assert_raise ArgumentError, fn ->
        assert_patch(view, 0)
      end
    end

    test "retains custom positive window links, rejects unsafe window drafts and normalizes a blank window quietly",
         %{conn: conn} do
      conn = operator_conn(conn)

      insert_delivery!(
        recipient: "custom-window@example.com",
        provider: "postmark",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: hours_ago(1)
      )

      {:ok, view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "9000"
          })
        )

      assert selected_filter_value(html, "#filters_window_hours") == "9000"
      assert html =~ "Custom period (9000 hours)"

      unsafe_html =
        render_hook(view, "validate_filters", %{
          "_target" => ["filters", "window_hours"],
          "filters" => %{
            "tenant_id" => @tenant_id,
            "provider" => "",
            "event" => "",
            "window_hours" => "999999999999999999999999999999999999999"
          }
        })

      assert unsafe_html =~ "Time window was not applied. Choose a positive listed time window."

      assert selected_filter_value(unsafe_html, "#filters_window_hours") ==
               "999999999999999999999999999999999999999"

      assert unsafe_html =~ ~s(data-testid="operator-deliveries-list-card")

      empty_html =
        render_hook(view, "validate_filters", %{
          "_target" => ["filters", "window_hours"],
          "filters" => %{
            "tenant_id" => @tenant_id,
            "provider" => "",
            "event" => "",
            "window_hours" => ""
          }
        })

      # A blank window means "no window chosen" (absent), not an invalid value (bounded D-13).
      refute empty_html =~ "Time window was not applied"
      refute empty_html =~ "Custom period"
      assert selected_filter_value(empty_html, "#filters_window_hours") == "168"
      assert empty_html =~ ~s(data-testid="operator-deliveries-list-card")
    end

    test "selects a delivery and renders summary, timeline, public suppression policy, and read-only boundaries",
         %{conn: conn} do
      conn = operator_conn(conn)

      delivery =
        insert_delivery!(
          recipient: "selected@example.com",
          provider: "postmark",
          provider_message_id: "pm_123",
          status: :sent,
          last_event_type: :delivered,
          mailable: "Mailglass.Example.WelcomeMailer"
        )

      insert_event!(delivery, %{
        type: :sent,
        occurred_at: hours_ago(3),
        metadata: %{provider: "postmark"}
      })

      insert_event!(delivery, %{
        type: :delivered,
        occurred_at: hours_ago(2),
        metadata: %{provider: "postmark", source: "webhook"}
      })

      insert_suppression!(%{
        tenant_id: @tenant_id,
        address: delivery.recipient,
        scope: :address,
        reason: :manual,
        source: "ops:review"
      })

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      # Clicking a row opens the Quick view (peek) over the still-mounted list —
      # the row is highlighted behind the overlay; the evidence is not shown yet.
      view
      |> element(".operator-deliveries-table button[phx-value-id='#{delivery.id}']")
      |> render_click()

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "delivery_id" => delivery.id,
          "window_hours" => "168"
        })
      )

      quick_html = render(view)
      assert quick_html =~ ~s(data-testid="operator-quick-view")
      assert quick_html =~ ~s(aria-selected="true")
      # Quick view is condensed: the event timeline itself is left to Full detail.
      refute quick_html =~ "Event timeline"

      # "Open full detail" drills into the complete record (full width, list hidden).
      view
      |> element(~s([data-testid="operator-quick-view-full"]))
      |> render_click()

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "delivery_id" => delivery.id,
          "window_hours" => "168",
          "full" => "1"
        })
      )

      html = render(view)

      assert html =~ delivery.recipient
      assert html =~ "Event timeline"
      assert html =~ "Chronological order"
      assert html =~ ~s(data-testid="operator-detail-header")
      assert html =~ ~s(data-testid="operator-timeline")
      assert html =~ ~s(data-testid="operator-suppression-card")
      assert html =~ "Mailglass.Example.WelcomeMailer"
      assert html =~ "pm_123"
      assert html =~ "Current suppression"
      assert html =~ "Address • Account-local"
      assert html =~ "mailglass allows removal of Manual suppressions."
      assert html =~ "Other configured stores and provider restrictions are not checked."

      assert html =~ "Sent"
      assert html =~ "Delivered"
      assert html =~ "Webhook replay"

      assert html =~
               "Replay is unavailable. Historical rows without exact webhook linkage cannot be replayed safely."

      refute html =~ ~s(data-testid="operator-replay-open")
      refute html =~ "Remove suppression"
      refute html =~ "recent-auth"
      refute html =~ "recent auth"
    end

    @tag :phase175
    test "Phase 175 suppression refresh marks retained evidence stale and recovers on retry", %{
      conn: conn
    } do
      conn = operator_conn(conn)

      delivery =
        insert_delivery!(
          recipient: "retain@example.com",
          status: :suppressed,
          last_event_type: :suppressed
        )

      insert_event!(delivery, %{
        type: :suppressed,
        occurred_at: hours_ago(1),
        metadata: %{source: "historical event"}
      })

      insert_suppression!(%{
        tenant_id: @tenant_id,
        address: delivery.recipient,
        scope: :address,
        reason: :policy,
        source: "ops:review",
        expires_at: DateTime.add(DateTime.utc_now(), 3_600, :second)
      })

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      OperatorFixtures.arm_reader_fault!("operator-1", "delivery_suppression", :known)

      view
      |> element(~s([data-testid="operator-suppression-refresh"]))
      |> render_click()

      html = render(view)
      assert html =~ "Couldn’t refresh suppression evidence. Try again."
      assert html =~ "Stale"
      assert html =~ "last retrieved record and may be out of date"
      assert html =~ "mailglass allows removal of Policy suppressions."
      assert html =~ "Suppressed"
      assert html =~ ~s(data-testid="operator-timeline")
      refute html =~ "No current matching suppression recorded in mailglass was found"

      view
      |> element(~s([data-testid="operator-suppression-refresh"]))
      |> render_click()

      html = render(view)
      assert html =~ "Current mailglass match"
      assert html =~ "ops:review"
      refute html =~ "Couldn’t refresh suppression evidence. Try again."
    end

    @tag :phase175
    test "Phase 175 suppression refresh keeps initial failure unavailable and successful empty distinct without writes",
         %{conn: conn} do
      delivery = insert_delivery!(recipient: "empty-refresh@example.com")
      conn = operator_conn(conn)
      OperatorFixtures.arm_reader_fault!("operator-1", "delivery_suppression", :known)

      {:ok, view, html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      assert html =~ "Unavailable"
      assert html =~ "Couldn’t refresh suppression evidence. Try again."
      refute html =~ "No current mailglass suppression matches this delivery."

      view
      |> element(~s([data-testid="operator-suppression-refresh"]))
      |> render_click()

      html = render(view)
      assert html =~ "No current mailglass match"
      assert html =~ "No current mailglass suppression matches this delivery."
      refute html =~ "Couldn’t refresh suppression evidence. Try again."

      before_refresh_counts = %{
        events: TestRepo.query!("SELECT COUNT(*) FROM mailglass_events").rows,
        suppressions: TestRepo.query!("SELECT COUNT(*) FROM mailglass_suppressions").rows,
        deliveries: TestRepo.query!("SELECT COUNT(*) FROM mailglass_deliveries").rows
      }

      for _ <- 1..2 do
        view
        |> element(~s([data-testid="operator-suppression-refresh"]))
        |> render_click()
      end

      after_refresh_counts = %{
        events: TestRepo.query!("SELECT COUNT(*) FROM mailglass_events").rows,
        suppressions: TestRepo.query!("SELECT COUNT(*) FROM mailglass_suppressions").rows,
        deliveries: TestRepo.query!("SELECT COUNT(*) FROM mailglass_deliveries").rows
      }

      assert after_refresh_counts == before_refresh_counts
    end

    @tag :phase175
    test "Phase 175 suppression policy states removal support, unknown expiry, and safe missing values" do
      future_expiry =
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(3_600, :second)

      supported_html =
        render_component(&SuppressionCard.suppression_card/1,
          suppression_state: %{
            address: "policy@example.com",
            scope: :address,
            reason: :manual,
            source: "operator review",
            expires_at: future_expiry,
            removal_policy: :supported
          }
        )

      assert supported_html =~ "Removal policy"
      assert supported_html =~ "mailglass allows removal of Manual suppressions."

      assert supported_html =~
               "data-utc=\"#{Calendar.strftime(future_expiry, "%Y-%m-%d %H:%M:%S")} UTC\""

      blocked_html =
        render_component(&SuppressionCard.suppression_card/1,
          suppression_state: %{
            address: "complaint@example.com",
            scope: :address,
            reason: :complaint,
            source: "provider complaint",
            expires_at: nil,
            removal_policy: :blocked
          }
        )

      assert blocked_html =~ "Expiry date not recorded"
      assert blocked_html =~ "mailglass does not allow removal of Complaint suppressions."
      refute blocked_html =~ "permanent"

      unknown_policy_html =
        render_component(&SuppressionCard.suppression_card/1,
          suppression_state: %{
            address: nil,
            scope: :unknown,
            reason: nil,
            source: "",
            expires_at: nil,
            removal_policy: nil
          }
        )

      assert unknown_policy_html =~ "Removal policy not recorded."
      assert unknown_policy_html =~ "Expiry date not recorded"
      assert unknown_policy_html =~ "Unavailable"

      assert length(
               Floki.find(
                 Floki.parse_fragment!(unknown_policy_html),
                 "[data-testid='operator-suppression-refresh']"
               )
             ) == 1

      refute unknown_policy_html =~ "Remove suppression"

      long_source = "東京·Ångström-" <> String.duplicate("配信·é·", 40) <> "<script>alert(1)</script>"

      long_unicode_html =
        render_component(&SuppressionCard.suppression_card/1,
          suppression_state: %{
            address: "māil+東京@example.com",
            scope: :address,
            reason: :manual,
            source: long_source,
            expires_at: future_expiry,
            removal_policy: :supported
          }
        )

      assert long_unicode_html =~ "māil+東京@example.com"
      assert long_unicode_html =~ "東京·Ångström-"
      assert long_unicode_html =~ "&lt;script&gt;alert(1)&lt;/script&gt;"
      refute long_unicode_html =~ "<script>alert(1)</script>"
    end

    @tag :phase175
    test "Phase 175 suppression policy refresh observes external changes, expiry, and Account/stream scope",
         %{conn: conn} do
      recipient = "scoped-refresh@example.com"
      future_expiry = DateTime.add(DateTime.utc_now(), 3_600, :second)
      expired_at = DateTime.add(DateTime.utc_now(), -3_600, :second)

      delivery =
        insert_delivery!(
          recipient: recipient,
          stream: :transactional,
          status: :suppressed,
          last_event_type: :suppressed
        )

      insert_event!(delivery, %{type: :suppressed, metadata: %{source: "historical event"}})

      insert_suppression!(%{
        tenant_id: @tenant_id,
        address: recipient,
        scope: :address_stream,
        stream: :transactional,
        reason: :manual,
        source: "initial-account-match",
        expires_at: future_expiry
      })

      insert_suppression!(%{
        tenant_id: "foreign-tenant",
        address: recipient,
        scope: :address_stream,
        stream: :transactional,
        reason: :manual,
        source: "foreign-account-match",
        expires_at: future_expiry
      })

      insert_suppression!(%{
        tenant_id: @tenant_id,
        address: recipient,
        scope: :address_stream,
        stream: :bulk,
        reason: :unsubscribe,
        source: "other-stream-match",
        expires_at: future_expiry
      })

      conn = operator_conn(conn)

      {:ok, view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => delivery.id,
            "full" => "1"
          })
        )

      assert html =~ "initial-account-match"
      refute html =~ "foreign-account-match"
      refute html =~ "other-stream-match"

      assert html =~
               "data-utc=\"#{Calendar.strftime(future_expiry, "%Y-%m-%d %H:%M:%S")}"

      [external_update] =
        TestRepo.query!(
          "UPDATE mailglass_suppressions SET source = $1 WHERE tenant_id = $2 AND address = $3 AND scope = 'address_stream' AND stream = 'transactional' RETURNING id",
          ["external-account-match", @tenant_id, recipient]
        ).rows

      assert length(external_update) == 1

      view
      |> element("[data-testid='operator-suppression-refresh']")
      |> render_click()

      html = render(view)
      assert html =~ "external-account-match"
      refute html =~ "initial-account-match"
      refute html =~ "foreign-account-match"
      refute html =~ "other-stream-match"

      [expired_update] =
        TestRepo.query!(
          "UPDATE mailglass_suppressions SET expires_at = $1 WHERE tenant_id = $2 AND address = $3 AND scope = 'address_stream' AND stream = 'transactional' RETURNING id",
          [expired_at, @tenant_id, recipient]
        ).rows

      assert length(expired_update) == 1

      view
      |> element("[data-testid='operator-suppression-refresh']")
      |> render_click()

      html = render(view)
      assert html =~ "No current mailglass match"
      assert html =~ "No current mailglass suppression matches this delivery."
      refute html =~ "external-account-match"
      refute html =~ "foreign-account-match"
      refute html =~ "other-stream-match"

      before_repeated_reads = %{
        events: TestRepo.query!("SELECT COUNT(*) FROM mailglass_events").rows,
        suppressions: TestRepo.query!("SELECT COUNT(*) FROM mailglass_suppressions").rows,
        deliveries: TestRepo.query!("SELECT COUNT(*) FROM mailglass_deliveries").rows
      }

      for _ <- 1..2 do
        view
        |> element("[data-testid='operator-suppression-refresh']")
        |> render_click()
      end

      after_repeated_reads = %{
        events: TestRepo.query!("SELECT COUNT(*) FROM mailglass_events").rows,
        suppressions: TestRepo.query!("SELECT COUNT(*) FROM mailglass_suppressions").rows,
        deliveries: TestRepo.query!("SELECT COUNT(*) FROM mailglass_deliveries").rows
      }

      assert after_repeated_reads == before_repeated_reads
    end

    test "full detail keeps exact Unicode labels, provider IDs, and timestamps readable", %{
      conn: conn
    } do
      occurred_at = ~U[2026-10-07 12:34:56Z]
      recipient = "māil+東京@example.com"
      provider_message_id = "msg-Ångström-東京"

      delivery =
        insert_delivery!(
          recipient: recipient,
          provider_message_id: provider_message_id,
          last_event_at: occurred_at,
          status: :sent,
          last_event_type: :delivered
        )

      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "delivery_id" => delivery.id,
            "full" => "1"
          })
        )

      assert html =~ recipient
      assert html =~ provider_message_id
      assert html =~ delivery.id
      assert html =~ ~s(data-utc="2026-10-07 12:34:56.000000 UTC")

      detail_html =
        render_component(&DetailHeader.detail_header/1,
          delivery: delivery,
          account_labels: %{@tenant_id => "Ångström 東京"}
        )

      assert detail_html =~ "Ångström 東京"
      assert detail_html =~ ~s|title="Ångström 東京 (tenant_id: test-tenant)"|
    end

    test "full detail keeps a selected Event outside the first 100 in a separate section", %{
      conn: conn
    } do
      delivery = insert_delivery!(recipient: "timeline-101@example.com")
      base = ~U[2026-10-01 00:00:00Z]

      events =
        for index <- 1..101 do
          insert_event!(delivery, %{
            type: if(index == 101, do: :failed, else: :sent),
            occurred_at: DateTime.add(base, index, :second),
            inserted_at: DateTime.add(base, index, :second),
            metadata: %{provider: "postmark", source: "webhook"}
          })
        end

      selected = List.last(events)
      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => delivery.id,
            "support_event_id" => selected.id,
            "full" => "1"
          })
        )

      visible_ids =
        html
        |> Floki.parse_fragment!()
        |> Floki.find("[data-testid='operator-timeline-event']")
        |> Enum.map(&(Floki.attribute(&1, "data-event-id") |> List.first()))

      assert length(visible_ids) == 100
      refute selected.id in visible_ids
      assert html =~ "At least one additional Event is not shown in this timeline."
      assert html =~ "Selected event"
      assert html =~ "This exact Event is outside the displayed timeline."
      assert html =~ selected.id
    end

    test "renders support cards, masks overview recipients, and distinguishes replay audit from reconcile facts",
         %{conn: conn} do
      conn = operator_conn(conn)

      %{
        selected_delivery: selected_delivery,
        replay_event: replay_event,
        reconcile_event: reconcile_event
      } =
        insert_support_summary_fixture!()

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => selected_delivery.id,
            "full" => "1"
          })
        )

      html = render(view)
      detail_html = view |> element("[data-testid='operator-detail-header']") |> render()

      assert html =~ ~s(data-testid="operator-support-cards")
      assert html =~ "Failed webhook attempts"
      assert html =~ ~r/\d+ provider reports? matche?s? no email/
      assert html =~ "Replay outcomes"
      assert html =~ "Reconciliation audit facts"
      assert html =~ "Reconciled Events"
      assert html =~ "Account-scoped facts from the current support window."
      assert html =~ "Replay succeeded"
      assert html =~ "Reconciled"
      assert html =~ replay_event.id
      assert html =~ reconcile_event.id
      refute html =~ "real-time"

      # In Full detail the list is replaced by the record; the detail header shows the
      # unmasked recipient (list masking is covered by the no-selection list test).
      assert detail_html =~ selected_delivery.recipient
    end

    # Phase 114 D-10: binds the gallery composed-group specimen
    # (GalleryLive.composed_support_triage/1) to production reality. The specimen
    # wraps `<div data-region>` around identity, timeline, suppression, support,
    # and replay action; this asserts the REAL operator detail column carries the
    # same data-region scope + group testids, so a specimen that drifts from
    # production composition fails the suite.
    test "production operator detail column carries data-region + the composed-group testids",
         %{conn: conn} do
      conn = operator_conn(conn)

      %{selected_delivery: selected_delivery} = insert_support_summary_fixture!()

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => selected_delivery.id,
            "full" => "1"
          })
        )

      detail_html = view |> element("#delivery-detail-#{selected_delivery.id}") |> render()

      # The data-region scope the plan-04 Floki ancestor-depth proof binds against.
      assert detail_html =~ "data-region"

      # The record identity, evidence groups, then replay action follow the approved order.
      assert_in_order(detail_html, [
        ~s(data-testid="operator-detail-header"),
        ~s(data-testid="operator-timeline"),
        ~s(data-testid="operator-suppression-card"),
        ~s(data-testid="operator-replay-action"),
        ~s(data-testid="operator-support-cards")
      ])
    end

    test "support card drilldowns reveal concrete webhook, replay audit, orphan, and reconcile exemplars",
         %{conn: conn} do
      conn = operator_conn(conn)

      %{
        selected_delivery: selected_delivery,
        reconcile_delivery: reconcile_delivery,
        orphan_event: orphan_event,
        replay_event: replay_event,
        reconcile_event: reconcile_event
      } = insert_support_summary_fixture!()

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => selected_delivery.id,
            "full" => "1"
          })
        )

      view
      |> element("[data-testid='support-card-failed-ingest-drilldown']")
      |> render_click()

      failed_ingest_html = render(view)

      assert failed_ingest_html =~ ~s(data-testid="support-card-failed-ingest-detail")
      assert failed_ingest_html =~ "failed-dead"

      view
      |> element("[data-testid='support-card-orphan-backlog-drilldown']")
      |> render_click()

      orphan_html = render(view)

      assert orphan_html =~ ~s(data-testid="support-card-orphan-backlog-detail")
      assert orphan_html =~ orphan_event.id
      assert orphan_html =~ "orphan-open"

      view
      |> element("[data-testid='support-card-replay-outcomes-drilldown']")
      |> render_click()

      replay_html = render(view)

      assert replay_html =~ "Showing replay audit fact"
      assert replay_html =~ replay_event.id
      assert replay_html =~ ~s(data-highlighted="true")

      view
      |> element("[data-testid='support-card-reconcile-facts-drilldown']")
      |> render_click()

      reconcile_html = render(view)
      detail_html = view |> element("[data-testid='operator-detail-header']") |> render()

      assert reconcile_html =~ "Showing reconcile fact"
      assert reconcile_html =~ reconcile_event.id
      assert detail_html =~ reconcile_delivery.recipient
      assert detail_html =~ ~s(pm-support-linked)
    end

    test "renders no timeline events and complaint removal restriction when selected delivery has no events",
         %{conn: conn} do
      conn = operator_conn(conn)

      delivery =
        insert_delivery!(
          recipient: "complaint@example.com",
          provider: "resend",
          status: :suppressed,
          last_event_type: :suppressed
        )

      insert_suppression!(%{
        tenant_id: @tenant_id,
        address: delivery.recipient,
        scope: :address,
        reason: :complaint,
        source: "webhook:auto_suppress"
      })

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      html = render(view)

      assert html =~ "No events are recorded for this Delivery."
      assert html =~ "mailglass does not allow removal of Complaint suppressions."
      refute html =~ "This Suppression is permanent."
    end

    test "rejects operator mounts without an authorized actor", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/login"}}} =
               live(conn, operator_path(%{"tenant_id" => @tenant_id}))
    end

    test "rejects blocked operators through the auth seam", %{conn: conn} do
      conn = operator_conn(conn, %{"current_user_id" => "blocked"})

      assert {:error, {:redirect, %{to: "/login"}}} =
               live(conn, operator_path(%{"tenant_id" => @tenant_id}))
    end

    @tag :phase175
    test "Phase 175 Delivery entry exposes replay from the selected quick and full detail", %{
      conn: conn
    } do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("pm-phase175-entry", 17501)

      filters = %{
        "tenant_id" => @tenant_id,
        "view" => "deliveries",
        "provider" => "postmark",
        "window_hours" => "168",
        "delivery_id" => delivery.id
      }

      {:ok, view, html} =
        live(conn, operator_path(Map.delete(filters, "delivery_id")))

      refute html =~ "Review webhook replay"

      view
      |> element(".operator-deliveries-table button[phx-value-id='#{delivery.id}']")
      |> render_click()

      quick_html = render(view)
      assert quick_html =~ ~s(id="operator-quick-view-replay-open-btn")
      assert quick_html =~ ~s(phx-value-origin="quick_view")
      assert quick_html =~ "Replay is ready."

      view
      |> element("#operator-quick-view-replay-open-btn")
      |> render_click()

      assert render(view) =~ webhook_event.id
      review_id = replay_review_id(view)

      render_hook(view, "confirm_replay", %{
        "review" => review_id,
        "delivery_id" => "forged-delivery-id",
        "webhook_event_id" => "forged-webhook-id"
      })

      assert [%{webhook_event_id: replayed_id}] =
               MailglassAdmin.TestOperatorAuth.destructive_calls()

      assert replayed_id == webhook_event.id

      assert Enum.count(
               replay_audit_rows_for(webhook_event.id),
               &(&1.type == :webhook_replay_succeeded)
             ) == 1

      assert render(view) =~ "Replay command added 1 newly normalized Event."
      assert render(view) =~ ~s(data-testid="operator-quick-view")

      view
      |> element(~s([data-testid="operator-quick-view-full"]))
      |> render_click()

      assert has_element?(
               view,
               "[data-testid='operator-replay-open'][phx-value-origin='full_detail']"
             )

      assert_patch(view, operator_path(filters |> Map.delete("view") |> Map.put("full", "1")))

      view
      |> element("[data-testid='operator-replay-open'][phx-value-origin='full_detail']")
      |> render_click()

      assert render(view) =~ webhook_event.id
      view |> element("#operator-replay-close") |> render_click()
    end

    @tag :phase175
    test "Phase 175 Delivery entry keeps same-looking ambiguous requests separate", %{conn: conn} do
      conn = operator_conn(conn)

      delivery =
        insert_delivery!(
          recipient: "same-looking@example.com",
          provider_message_id: "pm-same-looking"
        )

      first =
        insert_webhook_event!(
          provider_event_id: "same-visible-request-label-1",
          raw_payload: raw_postmark_payload("pm-same-looking", 17502)
        )

      second =
        insert_webhook_event!(
          provider_event_id: "same-visible-request-label-2",
          raw_payload: raw_postmark_payload("pm-same-looking", 17503)
        )

      insert_linked_event!(delivery, first, "child-same-looking-1")
      insert_linked_event!(delivery, second, "child-same-looking-2")

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id})
        )

      assert has_element?(view, "#operator-quick-view-replay-open-btn")

      view |> element("#operator-quick-view-replay-open-btn") |> render_click()

      html = render(view)
      assert html =~ "Replay is choice required."

      labels =
        html
        |> Floki.parse_document!()
        |> Floki.find("#operator-replay-targets label")
        |> Enum.map(&(Floki.text(&1) |> String.trim()))

      assert labels == ["POSTMARK webhook target", "POSTMARK webhook target"]

      [first_id, second_id] =
        html
        |> Floki.parse_document!()
        |> Floki.find("[data-testid='operator-replay-target-id']")
        |> Enum.map(&(Floki.text(&1) |> String.trim()))

      assert MapSet.new([first_id, second_id]) == MapSet.new([first.id, second.id])
      refute has_element?(view, "#operator-replay-confirm")
      refute has_element?(view, "#operator-replay-targets input[checked]")

      view
      |> form("#operator-replay-targets", %{"webhook_event_id" => second.id})
      |> render_change()

      assert has_element?(view, "#operator-replay-targets input[value='#{second.id}'][checked]")
      refute has_element?(view, "#operator-replay-targets input[value='#{first.id}'][checked]")
      assert replay_review_id(view)
    end

    @tag :phase175
    test "Phase 175 Delivery entry explains unavailable replay and rejects forged identities", %{
      conn: conn
    } do
      conn = operator_conn(conn)

      historical =
        insert_delivery!(
          recipient: "historical-phase175@example.com",
          provider_message_id: "pm-historical-phase175"
        )

      insert_event!(historical, %{
        type: :delivered,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => "unlinked-historical-child",
          "message_id" => historical.provider_message_id
        }
      })

      other =
        insert_delivery!(
          tenant_id: "foreign-tenant",
          recipient: "foreign-phase175@example.com",
          provider_message_id: "pm-other-phase175"
        )

      other_webhook =
        insert_webhook_event!(
          tenant_id: "foreign-tenant",
          provider_event_id: "postmark-webhook-phase175-foreign",
          raw_payload: raw_postmark_payload(other.provider_message_id, 17504)
        )

      insert_linked_event!(other, other_webhook, "seed-link-phase175-foreign")
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()

      {:ok, view, html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => historical.id})
        )

      assert html =~ "Historical rows without exact webhook linkage"
      refute has_element?(view, "#operator-quick-view-replay-open-btn")
      refute has_element?(view, "#operator-replay-confirm")

      render_hook(view, "open_replay", %{
        "origin" => "full_detail",
        "delivery_id" => other.id,
        "webhook_event_id" => other_webhook.id
      })

      refute has_element?(view, "[data-testid='operator-replay-modal']")

      render_hook(view, "open_replay", %{
        "origin" => "quick_view",
        "delivery_id" => other.id,
        "webhook_event_id" => other_webhook.id
      })

      render_hook(view, "confirm_replay", %{
        "review" => "forged-review-id",
        "delivery_id" => other.id,
        "webhook_event_id" => other_webhook.id
      })

      assert render(view) =~ "Historical rows without exact webhook linkage"
      refute render(view) =~ other_webhook.id
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []
      assert replay_audit_rows_for(other_webhook.id) == []
    end

    @tag :phase175
    test "Phase 175 Delivery entry discards a review after the selected delivery changes", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      {first, first_webhook} = insert_exact_replay_fixture!("pm-selected-first", 17505)
      {second, second_webhook} = insert_exact_replay_fixture!("pm-selected-second", 17506)
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => first.id})
        )

      render_hook(view, "open_replay", %{"origin" => "quick_view"})
      old_review_id = replay_review_id(view)
      assert render(view) =~ first_webhook.id

      render_patch(view, operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => second.id}))

      assert render(view) =~ second.recipient
      refute render(view) =~ first_webhook.id

      render_hook(view, "confirm_replay", %{
        "review" => old_review_id,
        "webhook_event_id" => second_webhook.id
      })

      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []
      assert replay_audit_rows_for(first_webhook.id) == []
      assert replay_audit_rows_for(second_webhook.id) == []
    end

    test "auto-populates the replay modal when exactly one target is available", %{conn: conn} do
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-exact-ui", 401)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view
      |> element("[data-testid='operator-replay-open']")
      |> render_click()

      html = render(view)

      assert html =~ ~s(data-testid="operator-replay-modal")
      assert html =~ "Replay is ready."
      assert html =~ "One exact webhook target is available for confirmation."
      refute html =~ "Replay is choice required."
      assert html =~ webhook_event.provider_event_id
      assert html =~ ~s(data-testid="operator-replay-confirm")
    end

    test "requires explicit target choice when multiple replay targets exist", %{conn: conn} do
      conn = operator_conn(conn)
      delivery = insert_delivery!(recipient: "many@example.com", provider_message_id: "pm-many")

      first =
        insert_webhook_event!(
          provider_event_id: "postmark-many-1",
          raw_payload: raw_postmark_payload("pm-many", 501)
        )

      second =
        insert_webhook_event!(
          provider_event_id: "postmark-many-2",
          raw_payload: raw_postmark_payload("pm-many", 502)
        )

      insert_linked_event!(delivery, first, "seed-many-1")
      insert_linked_event!(delivery, second, "seed-many-2")

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view
      |> element("[data-testid='operator-replay-open']")
      |> render_click()

      html = render(view)

      assert html =~ "Replay is choice required."
      assert html =~ "Choose one webhook target"
      assert html =~ first.provider_event_id
      assert html =~ second.provider_event_id
      refute html =~ ~s(data-testid="operator-replay-confirm")
      assert replay_audit_rows_for(first.id) == []
      assert replay_audit_rows_for(second.id) == []

      view
      |> form("#operator-replay-targets", %{"webhook_event_id" => second.id})
      |> render_change()

      assert render(view) =~ ~s(data-testid="operator-replay-confirm")
    end

    test "shows unavailable replay copy when no safe target can be resolved", %{conn: conn} do
      conn = operator_conn(conn)

      delivery =
        insert_delivery!(
          recipient: "historical@example.com",
          provider_message_id: "pm-historical"
        )

      insert_event!(delivery, %{
        type: :delivered,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => "historical-child-only",
          "message_id" => "pm-historical"
        }
      })

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      html = render(view)

      assert html =~ "Replay is unavailable."
      assert html =~ "Historical rows without exact webhook linkage"
      refute has_element?(view, "[data-testid='operator-replay-open']")
      refute has_element?(view, "[data-testid='operator-replay-modal']")
      refute html =~ ~s(data-testid="operator-replay-confirm")
    end

    @tag :phase175
    test "returns a stale-auth error without performing replay", %{conn: conn} do
      stale =
        DateTime.utc_now()
        |> DateTime.add(-1_800, :second)
        |> DateTime.truncate(:second)
        |> DateTime.to_iso8601()

      conn = operator_conn(conn, %{"recent_auth_at" => stale})
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-stale-ui", 601)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view
      |> element("[data-testid='operator-replay-open']")
      |> render_click()

      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert html =~ "Recent authentication is required."
      refute html =~ "Ask an Account administrator to review access."

      assert html =~ ~s(data-testid="operator-replay-feedback")
      assert html =~ ~s(data-testid="operator-replay-review-again")
      assert html =~ webhook_event.id
      assert has_element?(view, "#operator-replay-confirm[disabled]")
      assert replay_audit_rows_for(webhook_event.id) == []
    end

    @tag :phase175
    test "first exact target review after an unavailable read still requires deliberate selection",
         %{
           conn: conn
         } do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      on_exit(&OperatorFixtures.clear_reader_faults!/0)
      on_exit(&MailglassAdmin.TestOperatorAuth.reset_destructive_calls!/0)
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("phase175-first-rereview", 17543)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      OperatorFixtures.arm_reader_fault!("operator-1", "replay_targets", :known)
      open_html = view |> element("[data-testid='operator-replay-open']") |> render_click()

      assert open_html =~ ~s(data-testid="operator-replay-review-again")
      refute has_element?(view, "#operator-replay-confirm")

      review_html =
        view |> element("[data-testid='operator-replay-review-again']") |> render_click()

      assert review_html =~ "Review the exact stored request before confirming."
      refute review_html =~ "This exact request changed."
      assert has_element?(view, "#operator-replay-targets input[type='radio']")
      refute has_element?(view, "#operator-replay-confirm")
      assert replay_audit_rows_for(webhook_event.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      render_hook(view, "choose_replay_target", %{"webhook_event_id" => webhook_event.id})
      assert has_element?(view, "#operator-replay-confirm:not([disabled])")
    end

    test "rejects the same webhook ID when reviewed receipt facts change", %{conn: conn} do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-changed-review", 651)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()

      changed_received_at = DateTime.add(webhook_event.received_at, 1, :second)

      TestRepo.query!(
        "UPDATE mailglass_webhook_events SET received_at = $1 WHERE id = $2::uuid AND tenant_id = $3",
        [changed_received_at, Ecto.UUID.dump!(webhook_event.id), @tenant_id]
      )

      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert html =~ "Eligibility changed. Review the current request again."
      assert html =~ ~s(data-testid="operator-replay-feedback")
      assert html =~ ~s(data-testid="operator-replay-review-again")
      assert has_element?(view, "#operator-replay-confirm[disabled]")
      assert replay_audit_rows_for(webhook_event.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []
    end

    test "rejects a replaced exact target instead of falling back to the replacement", %{
      conn: conn
    } do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      conn = operator_conn(conn)
      {delivery, reviewed} = insert_exact_replay_fixture!("msg-replaced-review", 652)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      old_review_id = replay_review_id(view)

      TestRepo.delete!(reviewed)

      replacement =
        insert_webhook_event!(
          provider_event_id: "replacement-652",
          raw_payload: raw_postmark_payload(delivery.provider_message_id, 653)
        )

      insert_linked_event!(delivery, replacement, "seed-replacement-652")

      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert html =~ "Eligibility changed. Review the current request again."
      assert html =~ reviewed.id
      assert html =~ ~s(data-testid="operator-replay-review-again")
      assert replay_audit_rows_for(reviewed.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      changed_review_html =
        view |> element("[data-testid='operator-replay-review-again']") |> render_click()

      assert changed_review_html =~
               "This exact request changed. Review the current request before confirming."

      assert changed_review_html =~ replacement.id
      refute has_element?(view, "#operator-replay-confirm")

      # A queued Confirm from the rejected review cannot consume the new review.
      render_hook(view, "confirm_replay", %{"review" => old_review_id})
      assert replay_audit_rows_for(reviewed.id) == []
      assert replay_audit_rows_for(replacement.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      render_hook(view, "choose_replay_target", %{"webhook_event_id" => replacement.id})
      assert has_element?(view, "#operator-replay-confirm:not([disabled])")
      fresh_review_id = replay_review_id(view)
      refute fresh_review_id == old_review_id
      render_hook(view, "confirm_replay", %{"review" => fresh_review_id})

      assert Enum.count(
               replay_audit_rows_for(replacement.id),
               &(&1.type == :webhook_replay_succeeded)
             ) == 1

      assert replay_audit_rows_for(reviewed.id) == []

      assert [%{webhook_event_id: replacement_id}] =
               MailglassAdmin.TestOperatorAuth.destructive_calls()

      assert replacement_id == replacement.id
    end

    test "removed replay target refreshes to unavailable after an explicit new review", %{
      conn: conn
    } do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      conn = operator_conn(conn)
      {delivery, reviewed} = insert_exact_replay_fixture!("msg-removed-review", 653)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      old_review_id = replay_review_id(view)
      TestRepo.delete!(reviewed)

      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()
      assert html =~ "Eligibility changed. Review the current request again."
      assert html =~ reviewed.id
      assert html =~ ~s(data-testid="operator-replay-review-again")
      assert replay_audit_rows_for(reviewed.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      view |> element("#operator-replay-close") |> render_click()
      view |> element("[data-testid='operator-replay-open']") |> render_click()

      html = render(view)
      assert html =~ "Replay unavailable"
      assert html =~ "Historical rows without exact webhook linkage"
      refute html =~ ~s(data-testid="operator-replay-confirm")

      render_hook(view, "confirm_replay", %{"review" => old_review_id})
      assert replay_audit_rows_for(reviewed.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []
    end

    test "an unavailable replay-target read exposes a scoped retry without confirmation", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-review-read-retry", 655)
      OperatorFixtures.arm_reader_fault!("operator-1", "replay_targets", :known)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      unavailable_html = render(view)
      assert unavailable_html =~ "Current replay targets could not be refreshed."
      assert has_element?(view, "[data-testid='operator-replay-open']")
      refute render(view) =~ ~s(data-testid="operator-replay-confirm")

      view |> element("[data-testid='operator-replay-open']") |> render_click()

      if has_element?(view, "[data-testid='operator-replay-review-again']") do
        view |> element("[data-testid='operator-replay-review-again']") |> render_click()
      end

      assert render(view) =~ webhook_event.provider_event_id
      assert render(view) =~ ~s(data-testid="operator-replay-confirm")
    end

    @tag :g_168_9
    test "transient fresh Delivery read keeps the exact replay review retryable", %{conn: conn} do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      on_exit(&OperatorFixtures.clear_reader_faults!/0)
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("g-168-9-delivery-read", 656)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      review_id = replay_review_id(view)
      assert render(view) =~ webhook_event.id

      OperatorFixtures.arm_reader_fault!("operator-1", "selected_delivery", :known)
      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert Process.alive?(view.pid)
      assert html =~ ~s(data-testid="operator-replay-modal")
      assert html =~ webhook_event.id
      assert html =~ webhook_event.provider_event_id

      assert html =~ "Couldn’t refresh current Delivery eligibility. Review again before trying."
      assert html =~ ~s(data-testid="operator-replay-review-again")

      assert replay_review_id(view) == review_id
      assert has_element?(view, "#operator-replay-confirm[disabled]")
      refute html =~ "Replaying the reviewed request…"
      refute html =~ "Webhook replay requested"
      assert replay_audit_rows_for(webhook_event.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      view |> element("[data-testid='operator-replay-review-again']") |> render_click()
      fresh_review_id = replay_review_id(view)
      refute fresh_review_id == review_id
      assert render(view) =~ webhook_event.id
      assert has_element?(view, "#operator-replay-confirm:not([disabled])")

      retry_html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()
      assert retry_html =~ "Webhook replay requested"

      assert Enum.count(
               replay_audit_rows_for(webhook_event.id),
               &(&1.type == :webhook_replay_succeeded)
             ) == 1

      assert [%{webhook_event_id: retried_target_id}] =
               MailglassAdmin.TestOperatorAuth.destructive_calls()

      assert retried_target_id == webhook_event.id
    end

    @tag :g_168_9
    test "transient replay-target read keeps the exact replay review retryable", %{conn: conn} do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      on_exit(&OperatorFixtures.clear_reader_faults!/0)
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("g-168-9-target-read", 657)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      review_id = replay_review_id(view)
      assert render(view) =~ webhook_event.id

      OperatorFixtures.arm_reader_fault!("operator-1", "replay_targets", :known)
      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert Process.alive?(view.pid)
      assert html =~ ~s(data-testid="operator-replay-modal")
      assert html =~ webhook_event.id
      assert html =~ webhook_event.provider_event_id

      assert html =~ "Couldn’t refresh current Delivery eligibility. Review again before trying."
      assert html =~ ~s(data-testid="operator-replay-review-again")

      assert replay_review_id(view) == review_id
      assert has_element?(view, "#operator-replay-confirm[disabled]")
      refute html =~ "Replaying the reviewed request…"
      refute html =~ "Webhook replay requested"
      assert replay_audit_rows_for(webhook_event.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      view |> element("[data-testid='operator-replay-review-again']") |> render_click()
      fresh_review_id = replay_review_id(view)
      refute fresh_review_id == review_id
      assert render(view) =~ webhook_event.id
      assert has_element?(view, "#operator-replay-confirm:not([disabled])")

      retry_html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()
      assert retry_html =~ "Webhook replay requested"

      assert Enum.count(
               replay_audit_rows_for(webhook_event.id),
               &(&1.type == :webhook_replay_succeeded)
             ) == 1

      assert [%{webhook_event_id: retried_target_id}] =
               MailglassAdmin.TestOperatorAuth.destructive_calls()

      assert retried_target_id == webhook_event.id
    end

    test "one consumed review rejects a duplicate queued confirmation", %{conn: conn} do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-duplicate-review", 654)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      review_id = replay_review_id(view)
      render_hook(view, "confirm_replay", %{"review" => review_id})
      render_hook(view, "confirm_replay", %{"review" => review_id})

      audits = replay_audit_rows_for(webhook_event.id)
      assert Enum.count(audits, &(&1.type == :webhook_replay_requested)) == 1
      assert Enum.count(audits, &(&1.type == :webhook_replay_succeeded)) == 1
      assert length(MailglassAdmin.TestOperatorAuth.destructive_calls()) == 1
    end

    test "executes replay in place and surfaces durable replay results inline", %{conn: conn} do
      conn = operator_conn(conn)
      {delivery, _webhook_event} = insert_exact_replay_fixture!("msg-success-ui", 701)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view
      |> element("[data-testid='operator-replay-open']")
      |> render_click()

      view
      |> element("[data-testid='operator-replay-confirm']")
      |> render_click()

      html = render(view)

      assert html =~ "Replay command added 1 newly normalized Event."
      assert html =~ "newly normalized"
      assert html =~ "Webhook replay requested"
      assert html =~ "Webhook replay completed"
      assert html =~ "POSTMARK"
      assert html =~ "requested"
      assert html =~ "completed"
      assert html =~ "Last replay: completed • 1 newly normalized Event"
    end

    test "shows explicit no-op replay copy when the replay converges", %{conn: conn} do
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-noop-ui", 801)

      insert_event!(delivery, %{
        type: :delivered,
        idempotency_key:
          IdempotencyKey.for_webhook_event(:postmark, "Delivery:801:2026-05-01T00:00:00Z", 0),
        metadata:
          linked_replay_metadata(
            webhook_event,
            "Delivery:801:2026-05-01T00:00:00Z",
            delivery.provider_message_id
          )
      })

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view
      |> element("[data-testid='operator-replay-open']")
      |> render_click()

      view
      |> element("[data-testid='operator-replay-confirm']")
      |> render_click()

      html = render(view)

      assert html =~ "Replay command completed with no newly normalized Events."
      assert html =~ "Webhook replay completed"
      assert html =~ "Last replay: completed • 0 newly normalized Events"
    end

    @tag :phase175
    test "Phase 175 Delivery recovery re-reviews the exact request after command failure", %{
      conn: conn
    } do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("phase175-recovery-command", 17541)
      trigger_name = "reject_replay_recovery_#{System.unique_integer([:positive])}"
      schema = Mailglass.Config.schema()

      try do
        TestRepo.query!("""
        CREATE FUNCTION #{schema}.#{trigger_name}_fn() RETURNS trigger AS $$
        BEGIN
          IF NEW.type = 'webhook_replay_succeeded'
             AND NEW.metadata->>'webhook_event_id' = '#{webhook_event.id}' THEN
            RAISE EXCEPTION 'private simulated replay recovery failure';
          END IF;
          RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        """)

        TestRepo.query!("""
        CREATE TRIGGER #{trigger_name}
        BEFORE INSERT ON #{schema}.mailglass_events
        FOR EACH ROW EXECUTE FUNCTION #{schema}.#{trigger_name}_fn();
        """)

        {:ok, view, _html} =
          live(
            conn,
            operator_path(%{
              "tenant_id" => @tenant_id,
              "delivery_id" => delivery.id,
              "full" => "1"
            })
          )

        view |> element("[data-testid='operator-replay-open']") |> render_click()
        reviewed_id = replay_review_id(view)
        html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

        assert html =~ ~s(data-testid="operator-replay-modal")
        assert html =~ ~s(data-testid="operator-replay-feedback")

        assert html =~
                 "Replay couldn’t be completed. Review current eligibility before trying again."

        assert html =~ webhook_event.id
        refute html =~ "private simulated replay recovery failure"
        assert replay_review_id(view) == reviewed_id
        assert has_element?(view, "#operator-replay-confirm[disabled]")

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_requested)
               ) == 1

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_failed)
               ) == 1

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_succeeded)
               ) == 0

        TestRepo.query!("DROP TRIGGER IF EXISTS #{trigger_name} ON #{schema}.mailglass_events")
        TestRepo.query!("DROP FUNCTION IF EXISTS #{schema}.#{trigger_name}_fn()")

        view |> element("[data-testid='operator-replay-review-again']") |> render_click()
        fresh_review_id = replay_review_id(view)
        refute fresh_review_id == reviewed_id
        assert render(view) =~ webhook_event.id
        assert has_element?(view, "#operator-replay-confirm:not([disabled])")

        success_html =
          view |> element("[data-testid='operator-replay-confirm']") |> render_click()

        assert success_html =~ "Replay command added 1 newly normalized Event."

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_requested)
               ) == 2

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_failed)
               ) == 1

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_succeeded)
               ) == 1

        assert Enum.map(
                 MailglassAdmin.TestOperatorAuth.destructive_calls(),
                 & &1.webhook_event_id
               ) ==
                 [webhook_event.id, webhook_event.id]
      after
        TestRepo.query!("DROP TRIGGER IF EXISTS #{trigger_name} ON #{schema}.mailglass_events")
        TestRepo.query!("DROP FUNCTION IF EXISTS #{schema}.#{trigger_name}_fn()")
      end
    end

    @tag :phase175
    test "Phase 175 Delivery safety rechecks authorization revoked after review opens", %{
      conn: conn
    } do
      MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      revoked_key = {MailglassAdmin.TestOperatorAuth, :delivery_replay_revoked}
      :persistent_term.erase(revoked_key)

      on_exit(fn ->
        :persistent_term.erase(revoked_key)
        MailglassAdmin.TestOperatorAuth.reset_destructive_calls!()
      end)

      conn = operator_conn(conn)

      {delivery, webhook_event} =
        insert_exact_replay_fixture!("phase175-revoked-after-open", 17542)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => delivery.id,
            "full" => "1"
          })
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      reviewed_id = replay_review_id(view)
      assert render(view) =~ webhook_event.id

      :persistent_term.put(revoked_key, true)
      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert html =~
               "Replay isn’t allowed for your account. Ask an Account administrator to review access."

      assert html =~ ~s(data-testid="operator-replay-modal")
      assert html =~ webhook_event.id
      assert replay_review_id(view) == reviewed_id
      assert replay_audit_rows_for(webhook_event.id) == []
      assert MailglassAdmin.TestOperatorAuth.destructive_calls() == []

      :persistent_term.put(revoked_key, false)
      view |> element("[data-testid='operator-replay-review-again']") |> render_click()
      fresh_review_id = replay_review_id(view)
      refute fresh_review_id == reviewed_id
      assert render(view) =~ webhook_event.id

      success_html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()
      assert success_html =~ "Replay command added 1 newly normalized Event."

      assert Enum.count(
               replay_audit_rows_for(webhook_event.id),
               &(&1.type == :webhook_replay_requested)
             ) == 1

      assert Enum.count(
               replay_audit_rows_for(webhook_event.id),
               &(&1.type == :webhook_replay_succeeded)
             ) == 1

      assert [%{delivery_id: authorized_delivery, webhook_event_id: authorized_target}] =
               MailglassAdmin.TestOperatorAuth.destructive_calls()

      assert authorized_delivery == delivery.id
      assert authorized_target == webhook_event.id
    end

    test "reports terminal audit write failure safely and retains requested and failed evidence",
         %{
           conn: conn
         } do
      conn = operator_conn(conn)
      {delivery, webhook_event} = insert_exact_replay_fixture!("msg-terminal-audit-ui", 803)
      trigger_name = "reject_terminal_replay_ui_#{System.unique_integer([:positive])}"
      schema = Mailglass.Config.schema()

      try do
        TestRepo.query!("""
        CREATE FUNCTION #{schema}.#{trigger_name}_fn() RETURNS trigger AS $$
        BEGIN
          IF NEW.type = 'webhook_replay_succeeded'
             AND NEW.metadata->>'webhook_event_id' = '#{webhook_event.id}' THEN
            RAISE EXCEPTION 'private simulated terminal audit failure detail';
          END IF;
          RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        """)

        TestRepo.query!("""
        CREATE TRIGGER #{trigger_name}
        BEFORE INSERT ON #{schema}.mailglass_events
        FOR EACH ROW EXECUTE FUNCTION #{schema}.#{trigger_name}_fn();
        """)

        {:ok, view, _html} =
          live(
            conn,
            operator_path(%{
              "tenant_id" => @tenant_id,
              "delivery_id" => delivery.id,
              "full" => "1"
            })
          )

        view |> element("[data-testid='operator-replay-open']") |> render_click()
        html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

        assert html =~
                 "Replay couldn’t be completed. Review current eligibility before trying again."

        assert html =~ ~s(data-testid="operator-replay-modal")
        assert html =~ ~s(data-testid="operator-replay-review-again")
        refute html =~ "private simulated terminal audit failure detail"

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_requested)
               ) == 1

        assert Enum.count(
                 replay_audit_rows_for(webhook_event.id),
                 &(&1.type == :webhook_replay_failed)
               ) == 1

        assert has_element?(view, "#operator-replay-confirm[disabled]")

        assert replay_audit_rows_for(webhook_event.id)
               |> Enum.any?(&(&1.type == :webhook_replay_succeeded)) == false
      after
        TestRepo.query!("DROP TRIGGER IF EXISTS #{trigger_name} ON #{schema}.mailglass_events")
        TestRepo.query!("DROP FUNCTION IF EXISTS #{schema}.#{trigger_name}_fn()")
      end
    end

    test "requested-only replay evidence says completion has not been recorded and hides untrusted metadata",
         %{conn: conn} do
      conn = operator_conn(conn)
      delivery = insert_delivery!(recipient: "requested-only@example.com")

      OperatorFixtures.insert_replay_audit!(delivery, :webhook_replay_requested, %{
        "provider" => "postmark",
        "actor_id" => "private-operator-identifier",
        "failure_reason" => "raw provider response secret"
      })

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      assert html =~ "Last replay: requested • completion not recorded"
      assert html =~ "POSTMARK"
      refute html =~ "private-operator-identifier"
      refute html =~ "raw provider response secret"
    end

    test "keeps known command feedback when replay audit refresh is unavailable", %{conn: conn} do
      conn = operator_conn(conn, %{"auth_method" => "fault:replay_history"})
      {delivery, _webhook_event} = insert_exact_replay_fixture!("msg-audit-read-fails", 802)

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      view |> element("[data-testid='operator-replay-open']") |> render_click()
      html = view |> element("[data-testid='operator-replay-confirm']") |> render_click()

      assert html =~ "Replay command added 1 newly normalized Event."
      assert html =~ "The latest persisted replay evidence could not be refreshed."
      refute html =~ "Last replay: completed"
    end
  end

  describe "CR-01/02/03 nil-guards" do
    test "suppression card renders successful no-match and configured-store caveat" do
      html = render_component(&SuppressionCard.suppression_card/1, suppression_state: %{})

      assert html =~ "No current mailglass match"

      assert html =~
               "No current mailglass suppression matches this delivery."

      assert html =~ "Other configured stores and provider restrictions are not checked."
    end

    test "suppressed status badge renders a real Suppressed badge" do
      html = render_component(&Components.status_badge/1, status: :suppressed, size: :sm)

      assert html =~ "badge-warning"
      assert html =~ "Suppressed"
      assert html =~ "hero-minus-circle"
      refute html =~ "Unknown"
    end

    test "support exemplar event tolerates missing selected delivery", %{conn: conn} do
      conn = operator_conn(conn)

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      render_hook(view, "open_support_exemplar", %{"focus" => "failed_ingest"})

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "window_hours" => "168",
          "support_focus" => "failed_ingest"
        })
      )
    end

    test "confirm replay event tolerates missing selected delivery", %{conn: conn} do
      conn = operator_conn(conn)

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      html = render_hook(view, "confirm_replay", %{})

      assert html =~ ~s(data-testid="operator-shell")
      refute html =~ ~s(data-testid="operator-replay-modal")
      refute html =~ "Select a delivery before replaying a webhook."
    end
  end

  describe "filters_active? empty states" do
    test "renders honest result count and disabled pagination boundaries" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 7,
            page: 1,
            per_page: 20,
            total_pages: 2,
            has_previous?: false,
            has_next?: true
          },
          previous_page_path: "/ops/mail?tenant_id=test-tenant&view=deliveries&page=1",
          next_page_path: "/ops/mail?tenant_id=test-tenant&view=deliveries&page=2"
        )

      assert html =~ ~s(data-testid="operator-result-count")
      assert html =~ "7 emails"
      assert html =~ ~s(data-testid="operator-pagination")
      assert html =~ ~s(data-testid="operator-pagination-prev-disabled")
      assert html =~ ~s(aria-disabled="true")
      assert html =~ ~s(data-testid="operator-pagination-next")
      assert html =~ "page=2"
    end

    test "omits pagination chrome for one-page results while keeping count" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            per_page: 20,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ "1 email"
      refute html =~ ~s(data-testid="operator-pagination")
    end

    test "filtered empty state names the active filters and offers reset" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: true
        )

      assert html =~ "No activity matches the current filters"
      assert html =~ "Change or clear a filter to see more."
      assert html =~ ~s(phx-click="clear_filters")
      assert html =~ ~s(data-testid="operator-empty-filtered")
    end

    test "truly empty state avoids reset action" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false
        )

      assert html =~ "No activity in this time window"

      assert html =~
               "No emails have been recorded for this Account during the selected time window."

      assert html =~ ~s(data-testid="operator-empty-truly")
      refute html =~ ~s(phx-click="clear_filters")
    end

    test "out-of-range pages are distinct from an empty Account" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 21,
            page: 3,
            per_page: 20,
            total_pages: 2,
            has_previous?: true,
            has_next?: false
          },
          previous_page_path: "/ops/mail?tenant_id=test-tenant&view=deliveries&page=2"
        )

      assert html =~ "No activity on this page"
      assert html =~ "Move to an available page"
      assert html =~ ~s(data-testid="operator-pagination-prev")
    end
  end

  describe "delivery pagination metadata" do
    test "delivery page links preserve tenant scope and expose honest boundaries", %{conn: conn} do
      conn = operator_conn(conn)

      for index <- 1..21 do
        insert_delivery!(
          recipient: "page-#{index}@example.com",
          provider_message_id: "pm-page-#{index}",
          last_event_at: hours_ago(index)
        )
      end

      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ ~s(data-testid="operator-result-count")
      assert html =~ "21 emails"
      assert html =~ "Open delivery"
      assert html =~ ~s(data-testid="operator-pagination")
      assert html =~ ~s(data-testid="operator-pagination-prev-disabled")
      assert html =~ "tenant_id=#{@tenant_id}"
      assert html =~ "page=2"
    end
  end

  describe "exact delivery selection errors" do
    test "distinguishes malformed links from non-disclosing missing or foreign IDs", %{conn: conn} do
      conn = operator_conn(conn)

      {:ok, _view, invalid_html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => "not-a-uuid",
            "full" => "1"
          })
        )

      assert invalid_html =~ "This delivery link is invalid."
      refute invalid_html =~ "operator-empty-truly"

      foreign =
        insert_delivery!(
          tenant_id: "foreign-tenant",
          recipient: "private-foreign@example.com"
        )

      {:ok, _view, foreign_html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => foreign.id,
            "full" => "1"
          })
        )

      assert foreign_html =~ "This delivery is not available in the selected Account."
      refute foreign_html =~ "private-foreign@example.com"
      refute foreign_html =~ foreign.id
    end
  end

  describe "transient delivery read failures" do
    test "a failed list read is not rendered as an empty Account and exposes retry", %{conn: conn} do
      conn = operator_conn(conn, %{"auth_method" => "fault:deliveries"})

      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ "Couldn&#39;t load activity for these filters"
      assert html =~ "Retry loading activity"
      refute html =~ ~s(data-testid="operator-result-count")
      refute html =~ "No activity in this time window"
      refute html =~ "synthetic transient operator read failure"
    end

    test "an unavailable exact read retains the requested ID and offers scoped retry", %{
      conn: conn
    } do
      conn = operator_conn(conn, %{"auth_method" => "fault:exact_delivery"})
      requested_id = Ecto.UUID.generate()

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "delivery_id" => requested_id,
            "full" => "1"
          })
        )

      assert html =~ "Delivery details are temporarily unavailable."
      assert html =~ "Retry details"
      assert html =~ "Back to Activity"
      # The sr-only status region may state the settled list read; no visible empty pane renders.
      refute html =~ ~s(data-testid="operator-empty-truly")
      refute html =~ ~s(data-testid="data-state-empty")
    end
  end

  describe "operator tracking-clean" do
    test "operator source files do not use arbitrary tracking utilities" do
      files = [
        "lib/mailglass_admin/operator_live.ex",
        "lib/mailglass_admin/operator/suppression_card.ex",
        "lib/mailglass_admin/operator/support_cards.ex",
        "lib/mailglass_admin/operator/replay_modal.ex",
        "lib/mailglass_admin/operator/filters_form.ex",
        "lib/mailglass_admin/operator/deliveries_list.ex",
        "lib/mailglass_admin/operator/detail_header.ex"
      ]

      offenders =
        for file <- files,
            {line, index} <- file |> File.read!() |> String.split("\n") |> Enum.with_index(1),
            not String.match?(line, ~r/^\s*#/),
            String.contains?(line, "tracking-["),
            do: "#{file}:#{index}:#{line}"

      assert offenders == []
    end
  end

  describe "browser seed ordering" do
    test "suppressed browser seed appends after existing index-pinned rows" do
      %{tenant_id: tenant_id} = OperatorFixtures.seed_browser_scenario!()

      deliveries =
        TestRepo.all(
          from(delivery in Delivery,
            where: delivery.tenant_id == ^tenant_id,
            order_by: [desc: delivery.last_event_at]
          )
        )

      assert List.first(deliveries).recipient == "browser-selected@example.com"
      assert List.last(deliveries).recipient == "browser-suppressed@example.com"
      assert List.last(deliveries).status == :suppressed
    end

    test "browser reset seeds the inbound outcome and missing-state matrix" do
      %{tenant_id: tenant_id} = OperatorFixtures.seed_browser_scenario!()

      records =
        TestRepo.all(
          from(record in InboundRecord,
            where: record.tenant_id == ^tenant_id,
            order_by: [desc: record.received_at]
          )
        )

      assert Enum.count(records) >= 9
      assert Enum.any?(records, &(&1.envelope_recipient == "nomatch@browser-scenario.example"))
      assert Enum.any?(records, &(&1.subject == "general route question"))
      assert Enum.any?(records, &(&1.suppression_flagged == true))
      assert Enum.any?(records, &String.contains?(&1.subject || "", "extended context"))

      outcomes =
        TestRepo.all(
          from(run in ExecutionRun,
            where: run.tenant_id == ^tenant_id and run.source == :fresh,
            select: run.outcome
          )
        )

      assert :accept in outcomes
      assert :no_match in outcomes
      assert :reject in outcomes
      assert :bounce in outcomes
      assert :failed in outcomes

      no_match_run =
        TestRepo.one!(
          from(run in ExecutionRun,
            join: record in InboundRecord,
            on: record.id == run.inbound_record_id,
            where:
              run.tenant_id == ^tenant_id and
                record.envelope_recipient == "nomatch@browser-scenario.example",
            select: run
          )
        )

      assert no_match_run.outcome == :no_match
      assert is_nil(no_match_run.mailbox)

      assert TestRepo.exists?(
               from(record in InboundRecord,
                 where:
                   record.tenant_id == ^tenant_id and
                     record.provider_message_id == "pm_browser_inbound_no_run",
                 left_join: run in ExecutionRun,
                 on: run.inbound_record_id == record.id,
                 where: is_nil(run.id)
               )
             )

      assert TestRepo.exists?(
               from(record in InboundRecord,
                 where:
                   record.tenant_id == ^tenant_id and
                     record.provider_message_id == "pm_browser_inbound_missing_evidence",
                 left_join: evidence in InboundEvidence,
                 on: evidence.inbound_record_id == record.id,
                 where: is_nil(evidence.id)
               )
             )
    end
  end

  describe "cross-surface tenant scope" do
    test "bare operator URL with exactly one accessible tenant canonicalizes to tenant_id", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      insert_delivery!(tenant_id: "solo-tenant", recipient: "solo@example.com")

      {:ok, view, _html} = live(conn, @base_path)

      render(view)

      assert_patch(view, operator_path(%{"tenant_id" => "solo-tenant"}))
    end

    test "bare operator URL with multiple accessible tenants renders selector copy", %{conn: conn} do
      conn = operator_conn(conn)

      insert_delivery!(
        tenant_id: "alpha-tenant",
        recipient: "alpha@example.com",
        provider_message_id: "pm-alpha-tenant"
      )

      insert_delivery!(
        tenant_id: "beta-tenant",
        recipient: "beta@example.com",
        provider_message_id: "pm-beta-tenant"
      )

      {:ok, _view, html} = live(conn, @base_path)

      assert html =~ "Choose an Account"
      assert html =~ "Select an Account to see its activity."
      assert html =~ "Choose Account"
      assert html =~ "alpha-tenant"
      assert html =~ "beta-tenant"
      refute html =~ "add <code"
      refute html =~ "tenant_id=…"
    end

    test "clear filters preserves the selected tenant on deliveries", %{conn: conn} do
      conn = operator_conn(conn)
      insert_delivery!(provider: "postmark")
      insert_delivery!(tenant_id: "fjordline-aps", provider: "sendgrid")

      {:ok, view, _html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "provider" => "postmark",
            "view" => "deliveries"
          })
        )

      render_hook(view, "clear_filters", %{})

      assert_patch(view, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))
    end

    test "quick view ✕ closes to the deliveries list (not the overview), dropping delivery id",
         %{conn: conn} do
      conn = operator_conn(conn)
      delivery = insert_delivery!(recipient: "back@example.com")

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id}))

      view
      |> element(~s(a[data-testid="operator-detail-back"]))
      |> render_click()

      # Regression: closing returns to the deliveries LIST (view=deliveries), never the
      # overview — the ✕ dropped delivery_id but kept the surface.
      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "view" => "deliveries",
          "window_hours" => "168"
        })
      )

      refute render(view) =~ ~s(data-testid="operator-quick-view")
    end

    test "clicking the dimmed scrim closes the Quick view back to the deliveries list",
         %{conn: conn} do
      conn = operator_conn(conn)
      delivery = insert_delivery!(recipient: "scrim@example.com")

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id}))

      assert render(view) =~ ~s(data-testid="operator-quick-view")

      # Regression: the scrim is a patch link covering the dimmed area; clicking it
      # dismisses the overlay and lands on the list, never the overview.
      view
      |> element(~s(a[data-testid="operator-quick-view-scrim"]))
      |> render_click()

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "view" => "deliveries",
          "window_hours" => "168"
        })
      )

      refute render(view) =~ ~s(data-testid="operator-quick-view")
    end

    test "quick view keyboard: arrows flip records, Enter opens full detail, Escape closes",
         %{conn: conn} do
      conn = operator_conn(conn)
      insert_delivery!(recipient: "kb-a@example.com", provider_message_id: "pm-kb-a")
      insert_delivery!(recipient: "kb-b@example.com", provider_message_id: "pm-kb-b")

      {:ok, view, _html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      # Read the list order straight from the DOM so prev/next assertions are
      # deterministic regardless of insertion/order defaults.
      [first_id, second_id | _] =
        ~r/phx-value-id="([^"]+)"/
        |> Regex.scan(render(view))
        |> Enum.map(fn [_, id] -> id end)
        |> Enum.uniq()

      view
      |> element(".operator-deliveries-table button[phx-value-id='#{first_id}']")
      |> render_click()

      assert render(view) =~ ~s(data-testid="operator-quick-view")

      # ArrowDown/j/ArrowRight = next; ArrowUp/k/ArrowLeft = prev (all reach detail_key
      # now that the Escape-only phx-key filter is gone).
      render_hook(view, "detail_key", %{"key" => "ArrowDown"})

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "delivery_id" => second_id,
          "window_hours" => "168"
        })
      )

      render_hook(view, "detail_key", %{"key" => "ArrowLeft"})

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "delivery_id" => first_id,
          "window_hours" => "168"
        })
      )

      # Enter → Full detail.
      render_hook(view, "detail_key", %{"key" => "Enter"})

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "delivery_id" => first_id,
          "window_hours" => "168",
          "full" => "1"
        })
      )

      # Escape → close to the deliveries list.
      render_hook(view, "detail_key", %{"key" => "Escape"})

      assert_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "view" => "deliveries",
          "window_hours" => "168"
        })
      )
    end

    @tag :phase177
    test "rendered Inbound nav target preserves the current tenant", %{conn: conn} do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ "/ops/mail/inbound?tenant_id=#{@tenant_id}"
      assert html =~ "/ops/mail?tenant_id=#{@tenant_id}&amp;view=deliveries"

      # Phase 177: with an Account selected the Preview link carries the
      # closed-set return context (and no top-level tenant_id).
      {:ok, doc} = Floki.parse_fragment(html)

      [preview_href | _] =
        doc
        |> Floki.find(~s([data-testid="surface-nav-sidebar"] a))
        |> Enum.filter(fn link -> link |> Floki.text() |> String.trim() == "Preview" end)
        |> Enum.flat_map(&Floki.attribute(&1, "href"))

      uri = URI.parse(preview_href)
      assert uri.path == "/dev/mail"

      assert uri.query |> URI.query_decoder() |> Enum.sort() == [
               {"return_surface", "overview"},
               {"return_tenant_id", @tenant_id}
             ]
    end
  end

  describe "root layout theme (MountPathHook)" do
    test "theme cookie themes the operator ROOT <html>, not just the shell", %{conn: conn} do
      conn =
        conn
        |> operator_conn()
        |> Plug.Conn.put_req_header("cookie", "#{@theme_cookie}=dark")

      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ ~s|<html lang="en" data-theme="mailglass-dark">|
    end

    test "legacy theme query redirects through persistence", %{conn: conn} do
      conn = operator_conn(conn)

      assert {:error,
              {:redirect,
               %{
                 to: "/ops/mail/theme/dark?return_to=%2Fops%2Fmail%3Ftenant_id%3Dtest-tenant"
               }}} = live(conn, operator_path(%{"tenant_id" => @tenant_id, "theme" => "dark"}))
    end

    test "no theme param leaves the operator root <html> un-themed", %{conn: conn} do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      refute html =~ ~s|<html lang="en" data-theme="mailglass-dark">|
    end
  end

  describe "Phase 176 Deliveries direct filters" do
    @describetag :phase176

    test "Phase 176 select change commits one sorted canonical push patch", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))

      path = assert_patch_kind(view, :push)

      assert path ==
               operator_path(%{
                 "tenant_id" => @tenant_id,
                 "view" => "deliveries",
                 "event" => "failed",
                 "window_hours" => "168"
               })

      assert selected_filter_value(render(view), "#filters_event") == "failed"
    end

    test "Phase 176 the same payload twice yields exactly one patch", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())
      payload = filter_change("event", %{"event" => "failed"})

      render_hook(view, "validate_filters", payload)
      assert_patch_kind(view, :push)

      render_hook(view, "validate_filters", payload)
      refute_patch(view)
    end

    test "Phase 176 a select equal to the committed value is a no-op", %{conn: conn} do
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "failed",
            "window_hours" => "168"
          })
        )

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))
      refute_patch(view)
    end

    test "Phase 176 an unchanged commit from a bare entry URL is a no-op, a changing one pushes",
         %{conn: conn} do
      # Bare entry URL: no window_hours key (the shape other tests deep-link with).
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("event", %{"event" => ""}))
      refute_patch(view)

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))
      path = assert_patch_kind(view, :push)

      assert %{"event" => "failed", "window_hours" => "168", "tenant_id" => @tenant_id} =
               path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
    end

    test "Phase 176 a foreign tenant_id never changes the Account on change or submit", %{
      conn: conn
    } do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(
        view,
        "validate_filters",
        filter_change("event", %{"event" => "failed", "tenant_id" => "foreign-tenant"})
      )

      change_path = assert_patch_kind(view, :push)
      change_query = change_path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert change_query["tenant_id"] == @tenant_id
      refute change_path =~ "foreign-tenant"

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "tenant_id" => "foreign-tenant",
          "event" => "failed",
          "search" => "foo ",
          "window_hours" => "168",
          "provider" => ""
        }
      })

      submit_path = assert_patch_kind(view, :push)
      submit_query = submit_path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert submit_query["tenant_id"] == @tenant_id
      assert submit_query["search"] == "foo"
      refute submit_path =~ "foreign-tenant"
    end

    test "Phase 176 commits drop page and selection keys but carry support state", %{conn: conn} do
      delivery = insert_delivery!(last_event_type: :sent)
      support_event_id = Ecto.UUID.generate()

      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "delivery_id" => delivery.id,
            "full" => "1",
            "page" => "2",
            "support_focus" => "failed_ingest",
            "support_event_id" => support_event_id
          })
        )

      render_hook(
        view,
        "validate_filters",
        filter_change("provider", %{
          "provider" => "postmark",
          "page" => "2",
          "delivery_id" => delivery.id,
          "inbound_id" => "inb-1",
          "full" => "1"
        })
      )

      path = assert_patch_kind(view, :push)
      query = path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()

      for dropped <- ["page", "delivery_id", "inbound_id", "full"] do
        refute Map.has_key?(query, dropped), "#{dropped} must not survive a filter commit"
      end

      assert query["support_focus"] == "failed_ingest"
      assert query["support_event_id"] == support_event_id
      assert query["window_hours"] == "168"
      assert query["provider"] == "postmark"
    end

    test "Phase 176 choosing the blank All option drops that key from the URL", %{conn: conn} do
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "failed",
            "window_hours" => "168"
          })
        )

      render_hook(view, "validate_filters", filter_change("event", %{"event" => ""}))

      path = assert_patch_kind(view, :push)
      query = path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      refute Map.has_key?(query, "event")
      assert query["window_hours"] == "168"
    end

    test "Phase 176 payload key order never changes the canonical URL", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", %{
        "filters" => %{
          "window_hours" => "720",
          "provider" => "postmark",
          "event" => "failed",
          "search" => ""
        },
        "_target" => ["filters", "provider"]
      })

      first = assert_patch_kind(view, :push)
      assert first == URI.parse(first).path <> "?" <> sorted_query(first)
    end

    test "Phase 176 Enter trims search and commits it to the URL", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => "foo ",
          "event" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      path = assert_patch_kind(view, :push)

      assert path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query() |> Map.get("search") ==
               "foo"
    end

    test "Phase 176 a 500-character search round-trips through the canonical URL", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())
      long = String.duplicate("a", 500)

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => long,
          "event" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      path = assert_patch_kind(view, :push)
      query = path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert query["search"] == long
      assert render(view) =~ long
    end

    test "Phase 176 a commit starting on page 2 patches to page 1 and renders page 1", %{
      conn: conn
    } do
      for index <- 1..21 do
        insert_delivery!(
          recipient: "reset-#{index}@example.com",
          provider_message_id: "pm-reset-#{index}",
          last_event_type: :sent,
          last_event_at: hours_ago(index)
        )
      end

      {:ok, view, html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "sent",
            "page" => "2"
          })
        )

      assert html =~ "Page 2 of 2"

      render_hook(
        view,
        "validate_filters",
        filter_change("event", %{"event" => "sent", "provider" => "postmark"})
      )

      path = assert_patch_kind(view, :push)

      refute path
             |> URI.parse()
             |> Map.fetch!(:query)
             |> URI.decode_query()
             |> Map.has_key?("page")

      assert render(view) =~ "Page 1 of 2"
    end

    test "Phase 176 pagination links keep the committed filters and only change page", %{
      conn: conn
    } do
      for index <- 1..21 do
        insert_delivery!(
          recipient: "links-#{index}@example.com",
          provider_message_id: "pm-links-#{index}",
          last_event_type: :sent,
          last_event_at: hours_ago(index)
        )
      end

      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(
        view,
        "validate_filters",
        filter_change("provider", %{"event" => "sent", "provider" => "postmark"})
      )

      assert_patch_kind(view, :push)

      [href] =
        view
        |> render()
        |> Floki.parse_document!()
        |> Floki.find("[data-testid='operator-pagination-next']")
        |> Floki.attribute("href")

      query = href |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert query["event"] == "sent"
      assert query["provider"] == "postmark"
      assert query["tenant_id"] == @tenant_id
      assert query["page"] == "2"
    end

    test "Phase 176 search pushes the first commit of an edit, replaces later ones, a select ends it",
         %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "a"}))
      assert_patch_kind(view, :push)

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "ab"}))
      assert_patch_kind(view, :replace)

      render_hook(
        view,
        "validate_filters",
        filter_change("event", %{"search" => "ab", "event" => "failed"})
      )

      assert_patch_kind(view, :push)

      render_hook(
        view,
        "validate_filters",
        filter_change("search", %{"search" => "abc", "event" => "failed"})
      )

      assert_patch_kind(view, :push)
    end

    test "Phase 176 successive search commits end at the latest value with kinds push then replace",
         %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "ab"}))
      first = assert_patch_kind(view, :push)

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "abc"}))
      final = assert_patch_kind(view, :replace)

      assert first |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query() |> Map.get("search") ==
               "ab"

      assert final |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query() |> Map.get("search") ==
               "abc"
    end

    test "Phase 176 clearing Search or whitespace-only Search drops the search key", %{conn: conn} do
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "search" => "abc",
            "window_hours" => "168"
          })
        )

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "   "}))
      path = assert_patch_kind(view, :push)

      refute path
             |> URI.parse()
             |> Map.fetch!(:query)
             |> URI.decode_query()
             |> Map.has_key?("search")

      assert path ==
               operator_path(%{
                 "tenant_id" => @tenant_id,
                 "view" => "deliveries",
                 "window_hours" => "168"
               })
    end

    test "Phase 176 trailing whitespace canonicalizes to the same search URL", %{conn: conn} do
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "search" => "foo",
            "window_hours" => "168"
          })
        )

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "foo "}))
      refute_patch(view)
    end

    test "Phase 176 rapid select, search and Enter end at the last URL with push, push, replace",
         %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))

      render_hook(
        view,
        "validate_filters",
        filter_change("search", %{"event" => "failed", "search" => "abc"})
      )

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "event" => "failed",
          "search" => "abcd",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      assert_patch_kind(view, :push)
      assert_patch_kind(view, :push)
      final = assert_patch_kind(view, :replace)
      refute_patch(view)

      assert final ==
               operator_path(%{
                 "tenant_id" => @tenant_id,
                 "view" => "deliveries",
                 "event" => "failed",
                 "search" => "abcd",
                 "window_hours" => "168"
               })

      html = render(view)
      assert selected_filter_value(html, "#filters_event") == "failed"
      assert html =~ ~s(value="abcd")
    end

    test "Phase 176 a no-op commit does not leak a pending kind into the next non-commit patch",
         %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "abc"}))
      assert_patch_kind(view, :push)

      # Same value again: a no-op, no patch, nothing pending.
      render_hook(view, "validate_filters", filter_change("search", %{"search" => "abc"}))
      refute_patch(view)

      # Back to the earlier location is a non-commit patch and ends the search edit.
      render_patch(view, deliveries_path())

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "xyz"}))
      assert_patch_kind(view, :push)
    end

    test "Phase 176 Back ends the search edit and restores the earlier filter state", %{
      conn: conn
    } do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))
      assert_patch_kind(view, :push)

      render_patch(view, deliveries_path())

      html = render(view)
      assert selected_filter_value(html, "#filters_event") in [nil, ""]

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "q"}))
      assert_patch_kind(view, :push)
    end

    test "Phase 176 Enter after an unchanged search commit is a no-op", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "abc"}))
      assert_patch_kind(view, :push)

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => "abc",
          "event" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      refute_patch(view)
    end

    test "Phase 176 Enter with a changed value finalizes a search edit with replace", %{
      conn: conn
    } do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("search", %{"search" => "abc"}))
      assert_patch_kind(view, :push)

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => "abcd",
          "event" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      assert_patch_kind(view, :replace)
    end

    test "Phase 176 Enter without an in-flight search edit pushes", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => "abc",
          "event" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      assert_patch_kind(view, :push)

      render_hook(
        view,
        "validate_filters",
        filter_change("event", %{"search" => "abc", "event" => "failed"})
      )

      assert_patch_kind(view, :push)

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => "abcd",
          "event" => "failed",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      assert_patch_kind(view, :push)
    end

    test "Phase 176 Account canonicalization replaces history", %{conn: conn} do
      insert_delivery!(tenant_id: "solo-tenant", recipient: "solo@example.com")

      {:ok, view, _html} = live(operator_conn(conn), @base_path)
      render(view)

      path = assert_patch_kind(view, :replace)
      assert path == operator_path(%{"tenant_id" => "solo-tenant"})
    end

    test "Phase 176 recover restores a valid differing draft with replace", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "recover_filters", %{
        "filters" => %{
          "event" => "failed",
          "search" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      path = assert_patch_kind(view, :replace)

      assert path |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query() |> Map.get("event") ==
               "failed"
    end

    test "Phase 176 recover keeps an invalid draft as a draft and never patches", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      html =
        render_hook(view, "recover_filters", %{
          "filters" => %{
            "event" => "not-real",
            "search" => "",
            "provider" => "",
            "window_hours" => "168"
          }
        })

      refute_patch(view)
      assert html =~ "Latest recorded event was not applied. Choose a listed event."
    end

    test "Phase 176 recover ignores a foreign tenant_id and an identical draft", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "recover_filters", %{
        "filters" => %{
          "tenant_id" => "foreign-tenant",
          "event" => "failed",
          "search" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      path = assert_patch_kind(view, :replace)
      refute path =~ "foreign-tenant"
      assert path =~ "tenant_id=#{@tenant_id}"

      render_hook(view, "recover_filters", %{
        "filters" => %{
          "event" => "failed",
          "search" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      refute_patch(view)
    end

    test "Phase 176 Clear with nothing applied produces no patch and stays enabled", %{conn: conn} do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      assert has_element?(view, "#operator-filters button[phx-click='clear_filters']")
      refute has_element?(view, "#operator-filters button[phx-click='clear_filters'][disabled]")

      view |> element("#operator-filters button[phx-click='clear_filters']") |> render_click()
      refute_patch(view)
    end

    test "Phase 176 Clear with filters applied pushes", %{conn: conn} do
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "failed",
            "window_hours" => "168"
          })
        )

      render_hook(view, "clear_filters", %{})
      path = assert_patch_kind(view, :push)
      refute path =~ "event="
    end

    test "Phase 176 More filters toggle is labelled, controls the panel and starts collapsed",
         %{conn: conn} do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      toggle =
        view
        |> render()
        |> Floki.parse_document!()
        |> Floki.find("[data-testid='operator-filters-toggle']")

      assert Floki.attribute(toggle, "aria-controls") == ["operator-filter-panel"]
      assert Floki.attribute(toggle, "aria-expanded") == ["false"]
      assert toggle_label(view) == "More filters"
      assert has_element?(view, "#operator-filter-panel")
    end

    test "Phase 185 the Time window control keeps its width and wraps instead of shrinking at 375 px",
         %{conn: conn} do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      wrapper =
        view
        |> render()
        |> Floki.parse_document!()
        |> Floki.find("#operator-filters > div:first-child > div")
        |> Enum.find(&(Floki.find(&1, "#filters_window_hours") != []))

      assert wrapper, "the Time window select must sit in a direct child of the filter row"
      classes = wrapper |> Floki.attribute("class") |> hd() |> String.split()

      # A flexible, shrinkable wrapper let the row squeeze the select to the word "Last",
      # hiding which period was searched (found by the Phase 185 review gate).
      assert "shrink-0" in classes
      assert "w-40" in classes
      refute "flex-1" in classes
      refute "min-w-0" in classes
    end

    test "Phase 176 More filters toggle counts committed filters only", %{conn: conn} do
      insert_delivery!(last_event_type: :sent)

      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "sent",
            "provider" => "postmark"
          })
        )

      assert toggle_label(view) == "More filters (2 applied)"

      # An applied filter is never out of sight on arrival, and can be cleared.
      assert has_element?(view, "#operator-filter-panel[phx-mounted]")
      refute has_element?(view, "button.mg-filters-clear-idle")
    end

    test "Phase 176 More filters toggle counts only the filters behind it, not search or window",
         %{conn: conn} do
      insert_delivery!(last_event_type: :sent)

      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "search" => "match",
            "window_hours" => "720"
          })
        )

      assert toggle_label(view) == "More filters"
      refute has_element?(view, "#operator-filter-panel[phx-mounted]")
      refute has_element?(view, "button.mg-filters-clear-idle")

      {:ok, default_view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "168"
          })
        )

      assert toggle_label(default_view) == "More filters"
      assert has_element?(default_view, "button.mg-filters-clear-idle")
    end

    test "Phase 176 More filters toggle ignores an invalid draft and follows the committed URL",
         %{conn: conn} do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "not-real"}))
      refute_patch(view)
      assert toggle_label(view) == "More filters"

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))
      assert_patch_kind(view, :push)
      assert toggle_label(view) == "More filters (1 applied)"
    end

    test "Phase 176 the filter form has no Apply, submit, loading or tenant control", %{
      conn: conn
    } do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      form = view |> render() |> Floki.parse_document!() |> Floki.find("#operator-filters")
      assert form != []
      assert Floki.find(form, "[type='submit']") == []
      assert Floki.find(form, "[phx-disable-with]") == []
      assert Floki.find(form, "#filters_tenant_id") == []
      refute Floki.text(form) =~ "Apply"

      assert has_element?(
               view,
               "#operator-filters button[phx-click='clear_filters']",
               "Clear filters"
             )

      refute has_element?(view, "#operator-filters [disabled]")
    end

    test "Phase 176 Search is debounced and carries the search-field attributes only on Search",
         %{
           conn: conn
         } do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      form = view |> render() |> Floki.parse_document!() |> Floki.find("#operator-filters")
      [search] = Floki.find(form, "#filters_search")

      assert Floki.attribute(search, "phx-debounce") == ["300"]
      assert Floki.attribute(search, "phx-hook") == ["FilterSearchSync"]
      assert Floki.attribute(search, "autocomplete") == ["off"]
      assert Floki.attribute(search, "enterkeyhint") == ["search"]
      assert Floki.attribute(search, "data-committed") == [""]
      assert Floki.attribute(search, "disabled") == []
      assert Floki.attribute(search, "readonly") == []

      for select <- Floki.find(form, "select") do
        assert Floki.attribute(select, "phx-debounce") == []
      end
    end

    test "Phase 176 the filter form has exactly one implicit-submission text field", %{
      conn: conn
    } do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      form = view |> render() |> Floki.parse_document!() |> Floki.find("#operator-filters")

      text_like =
        ~w(text search email url tel password number date datetime-local month time week)

      text_inputs =
        form
        |> Floki.find("input")
        |> Enum.filter(fn input ->
          case Floki.attribute(input, "type") do
            [] -> true
            [type] -> type in text_like
          end
        end)

      assert length(text_inputs) == 1
      assert Floki.find(form, "button[type='submit'], input[type='submit']") == []
    end

    test "Phase 176 data-committed follows the committed search while a draft differs", %{
      conn: conn
    } do
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      render_hook(view, "apply_filters", %{
        "filters" => %{
          "search" => "foo",
          "event" => "",
          "provider" => "",
          "window_hours" => "168"
        }
      })

      assert_patch_kind(view, :push)
      assert search_attr(view, "data-committed") == ["foo"]

      render_hook(
        view,
        "validate_filters",
        filter_change("event", %{"search" => "foobar draft", "event" => "not-real"})
      )

      refute_patch(view)
      assert search_attr(view, "data-committed") == ["foo"]
    end

    test "Phase 176 an invalid draft stays a draft with a pending note outside the filter panel",
         %{conn: conn} do
      insert_delivery!(recipient: "previous@example.com", last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      html =
        render_hook(view, "validate_filters", filter_change("event", %{"event" => "not-real"}))

      refute_patch(view)
      document = Floki.parse_document!(html)

      [select] = Floki.find(document, "#filters_event")
      assert Floki.attribute(select, "aria-invalid") == ["true"]
      [described_by] = Floki.attribute(select, "aria-describedby")
      assert "filters_event-error" in String.split(described_by)

      assert Floki.find(document, "#filters_event-error") |> Floki.text() =~
               "Latest recorded event was not applied. Choose a listed event."

      note = Floki.find(document, "[data-testid='filters-draft-pending-note']")

      assert Floki.text(note) =~
               "Showing results for your previous filters until the highlighted field is fixed."

      assert Floki.find(
               document,
               "#operator-filter-panel [data-testid='filters-draft-pending-note']"
             ) ==
               []

      assert Floki.find(document, "[data-testid='filters-url-invalid-note']") == []
      assert html =~ "previous@example.com"
      assert toggle_label(view) == "More filters"

      # A later valid commit clears the note.
      render_hook(view, "validate_filters", filter_change("event", %{"event" => "sent"}))
      assert_patch_kind(view, :push)
      refute has_element?(view, "[data-testid='filters-draft-pending-note']")
      refute has_element?(view, "#filters_event-error")
    end

    test "Phase 176 an invalid URL value is labelled as excluded, never an unlabelled fallback",
         %{conn: conn} do
      insert_delivery!(recipient: "fallback@example.com", last_event_type: :sent)

      {:ok, view, html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "bogus"
          })
        )

      assert html =~ "Latest recorded event was not applied. Choose a listed event."
      assert html =~ "fallback@example.com"

      note =
        html |> Floki.parse_document!() |> Floki.find("[data-testid='filters-url-invalid-note']")

      assert Floki.text(note) =~ "Showing results without the Latest recorded event filter."
      refute Floki.text(note) =~ "default time window"
      refute has_element?(view, "[data-testid='filters-draft-pending-note']")

      {:ok, view, html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "bogus"
          })
        )

      note =
        html |> Floki.parse_document!() |> Floki.find("[data-testid='filters-url-invalid-note']")

      assert Floki.text(note) =~ "Showing results for the default time window instead."
      refute Floki.text(note) =~ "Latest recorded event"

      # A later valid commit removes the URL note.
      render_hook(view, "validate_filters", filter_change("event", %{"event" => "sent"}))
      assert_patch_kind(view, :push)
      refute has_element?(view, "[data-testid='filters-url-invalid-note']")
    end

    test "Phase 176 Deliveries new-query read failure shows a truthful error, no count and no empty copy",
         %{conn: conn} do
      insert_delivery!(recipient: "readable@example.com", last_event_type: :sent)
      {:ok, view, html} = live(operator_conn(conn), deliveries_path())
      assert html =~ "readable@example.com"

      OperatorFixtures.arm_reader_fault!("operator-1", "deliveries", :known)

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "sent"}))
      path = assert_patch_kind(view, :push)
      assert path =~ "event=sent"

      html = render(view)
      assert html =~ "Couldn&#39;t load activity for these filters"
      assert html =~ "The read failed. Your filters are unchanged. Retry, or change a filter."

      assert has_element?(
               view,
               "[data-testid='operator-retry-deliveries']",
               "Retry loading activity"
             )

      refute has_element?(view, "[data-testid='operator-result-count']")
      refute has_element?(view, "[data-testid='operator-delivery-row']")
      refute has_element?(view, "[data-testid='operator-empty-filtered']")
      refute has_element?(view, "[data-testid='operator-empty-truly']")
      refute html =~ "No activity matches the current filters"
      refute html =~ "readable@example.com"
      refute html =~ "synthetic"
      assert selected_filter_value(html, "#filters_event") == "sent"
    end

    test "Phase 176 results status region exists at first render and announces the settled count",
         %{conn: conn} do
      insert_delivery!(
        recipient: "one@example.com",
        last_event_type: :sent,
        provider_message_id: "pm_status_one"
      )

      insert_delivery!(
        recipient: "two@example.com",
        last_event_type: :sent,
        provider_message_id: "pm_status_two"
      )

      {:ok, view, html} = live(operator_conn(conn), deliveries_path())

      region =
        html |> Floki.parse_document!() |> Floki.find("#operator-results-status")

      assert [_] = region
      assert Floki.attribute(region, "role") == ["status"]
      assert Floki.attribute(region, "aria-live") == ["polite"]
      assert Floki.attribute(region, "aria-atomic") == ["true"]
      assert Floki.attribute(region, "class") |> List.first() =~ "sr-only"
      assert status_text(view) == "2 emails match"

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "failed"}))
      assert_patch_kind(view, :push)
      assert status_text(view) == "No emails match the current filters"
    end

    test "Phase 176 results status text ignores invalid drafts and identical re-reads", %{
      conn: conn
    } do
      insert_delivery!(recipient: "steady@example.com", last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())
      settled = status_text(view)
      assert settled == "1 email matches"

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "not-real"}))
      refute_patch(view)
      assert status_text(view) == settled

      render_hook(view, "retry_deliveries", %{})
      assert status_text(view) == settled
    end

    test "Phase 176 a same-query failed read keeps rows under the stale panel with the load time",
         %{conn: conn} do
      insert_delivery!(recipient: "kept@example.com", last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())
      assert has_element?(view, "[data-testid='operator-result-count']")

      OperatorFixtures.arm_reader_fault!("operator-1", "deliveries", :known)
      render_hook(view, "retry_deliveries", %{})

      html = render(view)
      assert html =~ "kept@example.com"
      assert has_element?(view, "[data-testid='operator-delivery-row']")
      assert has_element?(view, "[data-testid='data-state-stale']")

      assert html =~
               ~r/Showing results from [A-Z][a-z]{2} \d{1,2}, \d{4}, \d{1,2}:\d{2} [AP]M UTC; refresh failed/

      assert html =~ "mailglass couldn&#39;t re-read these results. Retry to check for updates."
      assert has_element?(view, "[data-testid='operator-stale-loaded-at']", "Results loaded")

      assert has_element?(
               view,
               "[data-testid='operator-retry-deliveries']",
               "Retry loading activity"
             )

      refute has_element?(view, "[data-testid='operator-result-count']")
      refute html =~ "synthetic"

      assert status_text(view) =~
               ~r/^Showing results from [A-Z][a-z]{2} \d{1,2}, \d{4}, \d{1,2}:\d{2} [AP]M UTC; refresh failed$/

      # The next successful read settles back to the count and drops the stale panel.
      view |> element("[data-testid='operator-retry-deliveries']") |> render_click()
      refute has_element?(view, "[data-testid='data-state-stale']")
      assert has_element?(view, "[data-testid='operator-result-count']")
      assert status_text(view) == "1 email matches"
    end

    test "Phase 176 Deliveries Retry adds no history and re-reads the committed filters", %{
      conn: conn
    } do
      insert_delivery!(recipient: "retried@example.com", last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      OperatorFixtures.arm_reader_fault!("operator-1", "deliveries", :known)
      render_hook(view, "validate_filters", filter_change("event", %{"event" => "sent"}))
      assert_patch_kind(view, :push)
      assert has_element?(view, "[data-testid='operator-retry-deliveries']")

      view |> element("[data-testid='operator-retry-deliveries']") |> render_click()

      refute_patch(view)
      html = render(view)
      assert html =~ "retried@example.com"
      assert has_element?(view, "[data-testid='operator-result-count']")
      refute html =~ "Couldn&#39;t load activity for these filters"
    end

    test "Phase 176 gap: an empty narrower window keeps the toolbar and a way back", %{conn: conn} do
      insert_delivery!(recipient: "older@example.com", last_event_at: hours_ago(48))
      {:ok, view, html} = live(operator_conn(conn), deliveries_path())
      assert html =~ "older@example.com"

      render_hook(
        view,
        "validate_filters",
        filter_change("window_hours", %{"window_hours" => "24"})
      )

      to = assert_patch_kind(view, :push)
      assert to =~ "window_hours=24"

      html = render(view)
      assert has_element?(view, "[data-testid='operator-filters']")
      assert has_element?(view, "#operator-filters")
      assert selected_filter_value(html, "#filters_window_hours") == "24"
      assert has_element?(view, "[data-testid='operator-empty-filtered']")
      assert html =~ "No activity matches the current filters"
      assert has_element?(view, "[data-testid='operator-empty-reset']")
      refute has_element?(view, "[data-testid='operator-empty-truly']")
      refute html =~ "No activity in this time window"
      assert status_text(view) =~ "No emails match the current filters"
    end

    test "Phase 176 gap: a direct URL with an empty narrower window keeps the toolbar", %{
      conn: conn
    } do
      insert_delivery!(recipient: "older@example.com", last_event_at: hours_ago(48))

      {:ok, view, html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "24"
          })
        )

      assert has_element?(view, "#operator-filters")
      assert has_element?(view, "[data-testid='operator-empty-filtered']")
      refute has_element?(view, "[data-testid='operator-empty-truly']")
      assert selected_filter_value(html, "#filters_window_hours") == "24"
    end

    test "Phase 176 gap: the default window written out explicitly is not a filter", %{
      conn: conn
    } do
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "168"
          })
        )

      assert has_element?(view, "[data-testid='operator-empty-truly']")
      refute has_element?(view, "[data-testid='operator-empty-filtered']")
      refute has_element?(view, "[data-testid='operator-filters']")
    end

    test "Phase 176 gap: Clear filters and the empty-state branch agree on the window", %{
      conn: conn
    } do
      insert_delivery!(recipient: "older@example.com", last_event_at: hours_ago(48))

      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "720"
          })
        )

      assert toggle_label(view) == "More filters"
      refute has_element?(view, "button.mg-filters-clear-idle")
    end

    test "Phase 176 gap: the More filters toggle switches a class, never an inline display", %{
      conn: conn
    } do
      insert_delivery!(last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      doc = view |> render() |> Floki.parse_document!()

      [command] =
        doc
        |> Floki.find("[data-testid='operator-filters-toggle']")
        |> Floki.attribute("phx-click")

      ops = command |> Jason.decode!() |> Enum.map(fn [op, args] -> {op, args} end)
      op_names = Enum.map(ops, &elem(&1, 0))

      refute "toggle" in op_names
      assert {"toggle_class", class_args} = Enum.find(ops, &(elem(&1, 0) == "toggle_class"))
      assert class_args["names"] == ["mg-inbound-filters-open"]
      assert class_args["to"] == "#operator-filter-panel"

      assert Enum.find_index(op_names, &(&1 == "toggle_class")) <
               Enum.find_index(op_names, &(&1 == "toggle_attr"))

      assert doc |> Floki.find("#operator-filter-panel") |> Floki.attribute("class") ==
               ["hidden"]
    end

    test "Phase 176 gap: a PubSub refresh does not rewrite the status region", %{conn: conn} do
      insert_delivery!(recipient: "first@example.com", provider_message_id: "pm_first")
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())
      assert status_text(view) == "1 email matches"

      second =
        insert_delivery!(recipient: "second@example.com", provider_message_id: "pm_second")

      broadcast = fn ->
        Phoenix.PubSub.broadcast(
          Mailglass.PubSub,
          Mailglass.PubSub.Topics.events(@tenant_id),
          {:delivery_updated, second.id, :sent, %{tenant_id: @tenant_id}}
        )

        render(view)
      end

      html = broadcast.()
      assert html =~ "first@example.com"
      assert html =~ "second@example.com"
      assert status_text(view) == "1 email matches"

      third =
        insert_delivery!(recipient: "third@example.com", provider_message_id: "pm_third")

      Phoenix.PubSub.broadcast(
        Mailglass.PubSub,
        Mailglass.PubSub.Topics.events(@tenant_id),
        {:delivery_updated, third.id, :sent, %{tenant_id: @tenant_id}}
      )

      assert render(view) =~ "third@example.com"
      assert status_text(view) == "1 email matches"

      render_hook(view, "validate_filters", filter_change("event", %{"event" => "sent"}))
      assert_patch_kind(view, :push)
      assert status_text(view) == "3 emails match"
    end

    test "Phase 176 gap: a blank window normalizes quietly without a Custom period option", %{
      conn: conn
    } do
      insert_delivery!(last_event_type: :sent)

      {:ok, view, html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => ""
          })
        )

      refute html =~ "Custom period"
      refute html =~ "Time window was not applied"
      assert selected_filter_value(html, "#filters_window_hours") == "168"
      assert has_element?(view, "#operator-filters")

      # D-13 stays for non-blank invalid values: blank is absent, not invalid.
      {:ok, _view, invalid_html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "window_hours" => "abc"
          })
        )

      assert invalid_html =~ "Time window was not applied"
    end

    test "Phase 176 gap: a URL-invalid filter stays labelled as excluded after a later edit or a reconnect",
         %{conn: conn} do
      insert_delivery!(recipient: "kept@example.com", last_event_type: :sent)

      url_note = fn view ->
        view
        |> render()
        |> Floki.parse_document!()
        |> Floki.find("[data-testid='filters-url-invalid-note']")
      end

      draft_note = fn view ->
        view
        |> render()
        |> Floki.parse_document!()
        |> Floki.find("[data-testid='filters-draft-pending-note']")
      end

      window_path =
        operator_path(%{
          "tenant_id" => @tenant_id,
          "view" => "deliveries",
          "window_hours" => "abc"
        })

      # First render (unchanged): the URL note shows, the draft note does not.
      {:ok, view, _html} = live(operator_conn(conn), window_path)
      assert Floki.text(url_note.(view)) =~ "Showing results for the default time window instead."
      assert draft_note.(view) == []

      # Search edit that re-posts the URL's own invalid value (D-12 + D-13 together).
      render_hook(
        view,
        "validate_filters",
        filter_change("search", %{"search" => "ada", "window_hours" => "abc"})
      )

      refute_patch(view)
      assert Floki.text(url_note.(view)) =~ "Showing results for the default time window instead."

      assert Floki.text(draft_note.(view)) =~
               "Showing results for your previous filters until the highlighted field is fixed."

      assert render(view) =~ "Time window was not applied. Choose a positive listed time window."

      # Reconnect: phx-auto-recover re-posts the same invalid value.
      {:ok, view, _html} = live(operator_conn(conn), window_path)

      render_hook(view, "recover_filters", %{
        "filters" => %{
          "search" => "",
          "window_hours" => "abc",
          "event" => "",
          "provider" => ""
        }
      })

      refute_patch(view)
      assert Floki.text(url_note.(view)) =~ "Showing results for the default time window instead."

      assert Floki.text(draft_note.(view)) =~
               "Showing results for your previous filters until the highlighted field is fixed."

      # Enum: URL event=bogus, then a Search change that posts event=bogus.
      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "bogus"
          })
        )

      render_hook(
        view,
        "validate_filters",
        filter_change("search", %{"search" => "ada", "event" => "bogus"})
      )

      refute_patch(view)

      assert Floki.text(url_note.(view)) =~
               "Showing results without the Latest recorded event filter."

      assert draft_note.(view) != []

      # A second field that is invalid only in the draft is not named by the URL note.
      {:ok, view, _html} = live(operator_conn(conn), window_path)

      render_hook(
        view,
        "validate_filters",
        filter_change("event", %{"window_hours" => "abc", "event" => "bogus"})
      )

      refute_patch(view)
      note_text = Floki.text(url_note.(view))
      assert note_text =~ "default time window"
      refute note_text =~ "Latest recorded event"
      assert draft_note.(view) != []

      # Recovery: a valid commit clears both notes.
      {:ok, view, _html} = live(operator_conn(conn), window_path)

      render_hook(
        view,
        "validate_filters",
        filter_change("window_hours", %{"window_hours" => "24"})
      )

      assert_patch_kind(view, :push)
      assert url_note.(view) == []
      assert draft_note.(view) == []
    end

    test "Phase 176 gap: a rejected event stays selected as a Not applied option", %{conn: conn} do
      insert_delivery!(last_event_type: :sent)

      options = fn html ->
        html |> Floki.parse_document!() |> Floki.find("#filters_event option")
      end

      not_applied = fn html ->
        html
        |> options.()
        |> Enum.filter(
          &(&1
            |> Floki.text()
            |> String.trim()
            |> String.starts_with?("Not applied"))
        )
      end

      {:ok, _view, baseline} = live(operator_conn(conn), deliveries_path())
      # The prompt carries no selected attribute; the browser shows it first.
      assert selected_filter_value(baseline, "#filters_event") in [nil, ""]
      assert not_applied.(baseline) == []

      # URL-backed rejected value.
      {:ok, view, html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "bogus"
          })
        )

      assert html =~ "Latest recorded event was not applied. Choose a listed event."
      assert selected_filter_value(html, "#filters_event") == "bogus"

      assert [option] = not_applied.(html)
      assert Floki.attribute(option, "value") == ["bogus"]
      assert option |> Floki.text() |> String.trim() == "Not applied: bogus"
      # Enabled: a disabled option is left out of submission and would clear the filter.
      assert Floki.attribute(option, "disabled") == []
      # Directly after the prompt.
      assert [_prompt, ^option | _] = options.(html)

      # A change event that posts the rejected value keeps it selected and never patches.
      html =
        render_hook(
          view,
          "validate_filters",
          filter_change("search", %{"search" => "x", "event" => "bogus"})
        )

      refute_patch(view)
      assert selected_filter_value(html, "#filters_event") == "bogus"
      assert [_] = not_applied.(html)

      # Draft-only rejected value.
      {:ok, view, _html} = live(operator_conn(conn), deliveries_path())

      html =
        render_hook(view, "validate_filters", filter_change("event", %{"event" => "bogus"}))

      refute_patch(view)
      assert selected_filter_value(html, "#filters_event") == "bogus"
      assert [option] = not_applied.(html)
      assert option |> Floki.text() |> String.trim() == "Not applied: bogus"

      # Encoding: quotes and angle brackets are escaped, one extra option, nothing injected.
      raw = ~s(a"b<c>)

      {:ok, _view, html} =
        live(
          operator_conn(conn),
          operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries", "event" => raw})
        )

      assert [option] = not_applied.(html)
      assert Floki.attribute(option, "value") == [raw]
      assert option |> Floki.text() |> String.trim() == "Not applied: " <> raw
      assert length(options.(html)) == length(options.(baseline)) + 1
      assert Floki.find(Floki.parse_document!(html), "#filters_event option *") == []

      # Blank: the prompt is selected and no Not applied option appears.
      {:ok, _view, html} =
        live(
          operator_conn(conn),
          operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries", "event" => ""})
        )

      # The prompt carries no selected attribute; the browser shows it first.
      assert selected_filter_value(html, "#filters_event") in [nil, ""]
      assert not_applied.(html) == []
    end
  end

  defp status_text(view) do
    view
    |> render()
    |> Floki.parse_document!()
    |> Floki.find("#operator-results-status")
    |> Floki.text()
    |> String.trim()
  end

  defp toggle_label(view) do
    view
    |> render()
    |> Floki.parse_document!()
    |> Floki.find("[data-testid='operator-filters-toggle']")
    |> Floki.text()
    |> String.split()
    |> Enum.join(" ")
  end

  defp deliveries_path do
    operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"})
  end

  # A phx-change payload as the browser sends it: the changed field in `_target`.
  defp filter_change(field, overrides) do
    %{
      "_target" => ["filters", field],
      "filters" =>
        Map.merge(
          %{"search" => "", "window_hours" => "168", "event" => "", "provider" => ""},
          overrides
        )
    }
  end

  defp assert_patch_kind(view, kind) do
    %{proxy: {ref, topic, _pid}} = view
    assert_receive {^ref, {:patch, ^topic, %{kind: ^kind, to: to}}}
    to
  end

  defp search_attr(view, name) do
    view
    |> render()
    |> Floki.parse_document!()
    |> Floki.find("#operator-filters #filters_search")
    |> Floki.attribute(name)
  end

  defp refute_patch(view) do
    %{proxy: {ref, topic, _pid}} = view
    refute_receive {^ref, {:patch, ^topic, _opts}}, 50
  end

  defp sorted_query(path) do
    path
    |> URI.parse()
    |> Map.fetch!(:query)
    |> URI.decode_query()
    |> Enum.sort()
    |> URI.encode_query()
  end

  defp operator_path(params) do
    @base_path <> "?" <> URI.encode_query(params)
  end

  defp selected_filter_value(html, selector) do
    html
    |> Floki.parse_document!()
    |> Floki.find("#{selector} option")
    |> Enum.find_value(fn option ->
      if option |> Floki.attribute("selected") |> Enum.any?() do
        option |> Floki.attribute("value") |> List.first()
      end
    end)
  end

  defp operator_conn(conn, session \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    Plug.Test.init_test_session(conn, %{
      "current_user_id" => "operator-1",
      "tenant_id" => @tenant_id,
      "auth_method" => "password",
      "recent_auth_at" => now
    })
    |> Plug.Conn.fetch_session()
    |> Plug.Conn.configure_session(renew: false)
    |> then(fn conn ->
      Plug.Test.init_test_session(conn, Map.merge(get_session_map(conn), session))
    end)
  end

  defp get_session_map(conn) do
    %{
      "current_user_id" => Plug.Conn.get_session(conn, "current_user_id"),
      "tenant_id" => Plug.Conn.get_session(conn, "tenant_id"),
      "auth_method" => Plug.Conn.get_session(conn, "auth_method"),
      "recent_auth_at" => Plug.Conn.get_session(conn, "recent_auth_at")
    }
  end

  defp insert_delivery!(attrs) do
    defaults = %{
      tenant_id: @tenant_id,
      mailable: "Mailglass.Example.OperatorMailer",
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
      Ecto.Adapters.SQL.query!(
        TestRepo,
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
  end

  defp hours_ago(hours), do: DateTime.add(DateTime.utc_now(), -hours, :hour)

  defp insert_exact_replay_fixture!(provider_message_id, replay_id) do
    delivery =
      insert_delivery!(
        recipient: "replay-#{replay_id}@example.com",
        provider_message_id: provider_message_id,
        last_event_type: :sent
      )

    webhook_event =
      insert_webhook_event!(
        provider_event_id: "postmark-webhook-#{replay_id}",
        raw_payload: raw_postmark_payload(provider_message_id, replay_id)
      )

    insert_linked_event!(delivery, webhook_event, "seed-link-#{replay_id}")

    {delivery, webhook_event}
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

  defp raw_postmark_payload(provider_message_id, replay_id) do
    %{
      "RecordType" => "Delivery",
      "MessageID" => provider_message_id,
      "ID" => replay_id,
      "DeliveredAt" => "2026-05-01T00:00:00Z"
    }
  end

  defp replay_audit_rows_for(webhook_event_id) do
    TestRepo.all(
      from(event in Event,
        where:
          event.type in [
            :webhook_replay_requested,
            :webhook_replay_succeeded,
            :webhook_replay_failed
          ] and
            fragment("?->>'webhook_event_id' = ?", event.metadata, ^webhook_event_id)
      )
    )
  end

  defp replay_review_id(view) do
    {:ok, document} = render(view) |> Floki.parse_document()
    [button] = Floki.find(document, "#operator-replay-confirm")
    [review_id] = Floki.attribute(button, "phx-value-review")
    review_id
  end

  defp insert_support_summary_fixture! do
    selected_delivery =
      insert_delivery!(
        recipient: "selected@example.com",
        provider_message_id: "pm-support-selected",
        status: :sent,
        last_event_type: :delivered
      )

    reconcile_delivery =
      insert_delivery!(
        recipient: "linked@example.com",
        provider_message_id: "pm-support-linked",
        status: :sent,
        last_event_type: :delivered
      )

    insert_event!(selected_delivery, %{
      type: :delivered,
      occurred_at: hours_ago(4),
      metadata: %{"provider" => "postmark", "source" => "webhook"}
    })

    replay_webhook_event =
      insert_webhook_event!(
        provider_event_id: "support-replay-webhook",
        raw_payload: raw_postmark_payload("pm-support-selected", 901)
      )

    insert_linked_event!(selected_delivery, replay_webhook_event, "support-replay-child")

    {:ok, replay_event} =
      Mailglass.Events.append(%{
        tenant_id: @tenant_id,
        delivery_id: selected_delivery.id,
        type: :webhook_replay_succeeded,
        occurred_at: hours_ago(1),
        metadata: %{
          "provider" => "postmark",
          "webhook_event_id" => replay_webhook_event.id,
          "webhook_provider_event_id" => replay_webhook_event.provider_event_id,
          "outcome" => "replayed",
          "actor_id" => "operator-1"
        }
      })

    {:ok, orphan_event} =
      Mailglass.Events.append(%{
        tenant_id: @tenant_id,
        type: :delivered,
        delivery_id: nil,
        occurred_at: hours_ago(5),
        needs_reconciliation: true,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => "orphan-open",
          "provider_message_id" => "pm-orphan-open"
        }
      })

    {:ok, linked_orphan} =
      Mailglass.Events.append(%{
        tenant_id: @tenant_id,
        type: :delivered,
        delivery_id: nil,
        occurred_at: hours_ago(3),
        needs_reconciliation: true,
        metadata: %{
          "provider" => "postmark",
          "provider_event_id" => "orphan-linked",
          "provider_message_id" => "pm-orphan-linked"
        }
      })

    {:ok, reconcile_event} =
      Mailglass.Events.append(%{
        tenant_id: @tenant_id,
        delivery_id: reconcile_delivery.id,
        type: :reconciled,
        occurred_at: minutes_ago(30),
        metadata: %{
          "reconciled_from_event_id" => linked_orphan.id,
          "reconciled_provider" => "postmark",
          "reconciled_provider_event_id" => "orphan-linked"
        }
      })

    _failed_ingest =
      insert_webhook_event!(
        provider_event_id: "failed-ingest",
        status: :failed,
        received_at: hours_ago(2)
      )

    _dead_ingest =
      insert_webhook_event!(
        provider_event_id: "failed-dead",
        status: :dead,
        received_at: minutes_ago(45)
      )

    insert_event!(reconcile_delivery, %{
      type: :delivered,
      occurred_at: hours_ago(2),
      metadata: %{"provider" => "postmark", "source" => "webhook"}
    })

    %{
      selected_delivery: selected_delivery,
      reconcile_delivery: reconcile_delivery,
      orphan_event: orphan_event,
      replay_event: replay_event,
      reconcile_event: reconcile_event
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

  describe "Operator Health branch" do
    test "bare /ops/mail/ with no accessible tenants renders no-tenant shell state", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, @base_path)

      assert html =~ "Email health"
      assert html =~ ~s(data-testid="tenant-selector")
      assert html =~ "No Accounts with mail activity"
      assert html =~ "Send a Message from your app"
      assert html =~ "tenant_id"
      refute html =~ ~s(data-testid="operator-master-detail")
      refute html =~ ~s(data-testid="operator-deliveries-list")
    end

    test "no-tenant Health suppresses health row", %{conn: conn} do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, @base_path)

      assert html =~ "No Accounts with mail activity"
      assert html =~ ~s(data-testid="tenant-selector")
      refute html =~ ~s(data-testid="operator-overview-health")
    end

    @tag :phase177
    test "quiet Health has one empty state and no zero-count or audit cards", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))

      assert has_element?(
               view,
               "[data-testid='operator-health-status']",
               "No mail activity in this period"
             )

      assert has_element?(view, "[data-testid='operator-health-outbound-activity']", "0")
      refute has_element?(view, "[data-testid='operator-overview-health-failures']")
      refute has_element?(view, "[data-testid='operator-overview-health-orphans']")

      refute has_element?(view, "[data-testid='operator-health-additional-records']")

      refute render(view) =~ "Active suppression records"
      refute render(view) =~ "Replay history"
      refute render(view) =~ "Reconciliation history"
    end

    test "Health shows only nonzero problems with shared help and scoped investigation links", %{
      conn: conn
    } do
      insert_support_summary_fixture!()
      {:ok, view, html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      assert has_element?(view, "[data-testid='operator-health-status']", "Needs attention")

      assert has_element?(
               view,
               "[data-testid='operator-overview-health-failures']",
               "Failed webhook attempts"
             )

      assert has_element?(
               view,
               "[data-testid='operator-overview-health-orphans']",
               "Provider reports that match no email"
             )

      assert has_element?(view, "#operator-overview-health-failures-help-tooltip[role='tooltip']")

      assert html =~
               "These failures affect delivery tracking; they are not failed emails."

      refute html =~ "mg-stat-card-tooltip"
      refute html =~ "No issues found"
      refute html =~ "Additional records"
    end

    test "Health counts activity and failures across all pages without inheriting investigation filters",
         %{conn: conn} do
      for i <- 1..25,
          do:
            insert_delivery!(last_event_type: :delivered, provider_message_id: "pm_activity_#{i}")

      insert_delivery!(status: :failed, last_event_type: :failed, provider: "mailgun")
      insert_delivery!(status: :failed, last_event_type: :failed, tenant_id: "foreign-tenant")

      insert_delivery!(
        status: :failed,
        last_event_type: :failed,
        last_event_at: hours_ago(200),
        provider_message_id: "pm_old_activity"
      )

      {:ok, view, _html} =
        live(
          operator_conn(conn),
          operator_path(%{
            "tenant_id" => @tenant_id,
            "search" => "absent",
            "provider" => "postmark",
            "event" => "opened"
          })
        )

      assert has_element?(view, "[data-testid='operator-health-outbound-activity']", "26")
      assert has_element?(view, "[data-testid='operator-health-deliveries-failed']", "1")

      href =
        view
        |> element("[data-testid='operator-health-deliveries-failed-link']")
        |> render()
        |> Floki.parse_document!()
        |> Floki.attribute("href")
        |> hd()

      assert href =~ "event=failed"
      assert href =~ "tenant_id=#{@tenant_id}"
      refute href =~ "provider="
      refute href =~ "search="
    end

    test "active mail with no recorded problems has a bounded all-clear", %{conn: conn} do
      arm_earned_all_clear!()
      insert_delivery!(last_event_type: :delivered)
      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      render_async(view)

      assert has_element?(view, "[data-testid='operator-health-status']", "No issues found")
      assert has_element?(view, "[data-testid='operator-health-status']", "in this period")
      refute has_element?(view, "[data-testid='operator-overview-health-failures']")
      refute render(view) =~ "Email delivery is healthy"
    end

    test "a persisted send failure stays visible without a matching latest event", %{conn: conn} do
      insert_delivery!(status: :failed, last_event_type: :sent)
      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      assert has_element?(view, "[data-testid='operator-health-deliveries-failed']", "1")
      assert has_element?(view, "[data-testid='operator-health-status']", "Needs attention")

      href =
        view
        |> element("[data-testid='operator-health-deliveries-failed-link']")
        |> render()
        |> Floki.parse_document!()
        |> Floki.attribute("href")
        |> hd()

      refute href =~ "event=failed"
    end

    test "active mail without an earned verdict or with queued emails keeps the all-clear withheld",
         %{conn: conn} do
      on_exit(&OperatorFixtures.clear_absence_reader!/0)
      insert_delivery!(last_event_type: :delivered)

      cases = [
        {AbsenceLive.insufficient_verdict(), AbsenceLive.queue_result(0)},
        {AbsenceLive.flowing_verdict(), AbsenceLive.queue_result(2)}
      ]

      for {verdict, queue} <- cases do
        OperatorFixtures.arm_absence_reader!(verdict, queue_reader: queue)

        {:ok, view, _html} =
          live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))

        render_async(view)

        assert has_element?(
                 view,
                 "[data-testid='operator-health-status']",
                 "No failed emails recorded"
               )

        refute has_element?(view, "[data-testid='operator-health-status']", "No issues found")
        refute render(view) =~ "No issues found"
      end
    end

    @tag :phase177
    test "a stale zero result cannot produce an all-clear", %{conn: conn} do
      insert_delivery!(last_event_type: :delivered)
      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      OperatorFixtures.arm_reader_fault!("operator-1", "failed_ingest", :known)
      html = render_click(view, "retry_health")
      assert html =~ "Health check incomplete"
      assert html =~ ~s(data-testid="operator-health-stale-failed_ingest")
      refute html =~ "No issues found"
      refute html =~ "No mail activity in this period"
    end

    test "Health shows received message activity and only inbound processing or routing problems",
         %{conn: conn} do
      for outcome <- [:accept, :ignore, :no_match, :failed] do
        record =
          InboundRecord.changeset(%{
            tenant_id: @tenant_id,
            provider: "postmark",
            received_at: hours_ago(1)
          })
          |> TestRepo.insert!()

        evidence =
          InboundEvidence.changeset(%{
            tenant_id: @tenant_id,
            inbound_record_id: record.id,
            provider: "postmark",
            raw_payload: %{},
            verification_facts: %{}
          })
          |> TestRepo.insert!()

        ExecutionRun.changeset(%{
          tenant_id: @tenant_id,
          inbound_record_id: record.id,
          inbound_evidence_id: evidence.id,
          source: :fresh,
          mailbox: if(outcome == :no_match, do: nil, else: "SupportMailbox"),
          outcome: outcome,
          failure: if(outcome == :failed, do: %{"error" => "processing failed"}, else: %{})
        })
        |> TestRepo.insert!()
      end

      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      assert has_element?(view, "[data-testid='operator-health-inbound-activity']", "4")
      assert has_element?(view, "[data-testid='operator-health-inbound-failed']", "1")
      assert has_element?(view, "[data-testid='operator-health-inbound-no_match']", "1")

      href =
        view
        |> element("[data-testid='operator-health-inbound-failed-link']")
        |> render()
        |> Floki.parse_document!()
        |> Floki.attribute("href")
        |> hd()

      assert href =~ "/inbound?"
      assert href =~ "outcome=failed"
      assert href =~ "tenant_id=#{@tenant_id}"
    end

    test "?view=deliveries param shows the Activity list not Health", %{conn: conn} do
      conn = operator_conn(conn)
      _delivery = insert_delivery!(recipient: "view-test@example.com")

      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ ~s(data-testid="operator-master-detail")
      assert html =~ ~s(data-testid="operator-deliveries-list")
      refute html =~ ~s(data-testid="operator-overview")

      {:ok, doc} = Floki.parse_document(html)
      assert [mobile_card] = Floki.find(doc, ~s(ul[data-testid="operator-deliveries-list"] > li))
      assert "space-y-sm" in (mobile_card |> Floki.attribute("class") |> hd() |> String.split())
    end

    # SHELL-02: operator-overview-nav block deleted (D-04/D-NAV-DUP)
    test "Health does NOT render the redundant Navigate block (operator-overview-nav deleted)", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      refute html =~ ~s(data-testid="operator-overview-nav"),
             "operator-overview-nav block must be deleted (D-04)"
    end

    test "failures stat card links to Account-scoped failed webhook evidence", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      insert_webhook_event!(status: :failed)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ ~s(data-testid="operator-overview-health-failures-link"),
             "failures stat card must be wrapped in a drill-through link"

      {:ok, doc} = Floki.parse_document(html)

      failures_link =
        doc
        |> Floki.find(~s([data-testid="operator-overview-health-failures-link"]))
        |> List.first()

      assert failures_link != nil, "expected operator-overview-health-failures-link element"

      href = failures_link |> Floki.attribute("href") |> List.first() || ""

      assert href =~ "support_focus=failed_ingest",
             "failures drill-through href must select failed webhook evidence, got: #{inspect(href)}"

      refute href =~ "event=failed",
             "webhook processing failure is not a Delivery event filter"

      assert href =~ "tenant_id=#{@tenant_id}",
             "failures drill-through link must preserve tenant_id, got: #{inspect(href)}"
    end

    test "Health does not read routine suppression or replay/reconciliation history", %{
      conn: conn
    } do
      on_exit(&OperatorFixtures.clear_reader_faults!/0)
      arm_earned_all_clear!()
      insert_delivery!(last_event_type: :delivered)
      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      render_async(view)

      for operation <- ["active_suppressions", "replay_outcomes", "reconcile_facts"],
          do: OperatorFixtures.arm_reader_fault!("operator-1", operation, :unexpected)

      render_click(view, "retry_health")
      render_async(view)
      html = render(view)
      assert html =~ "No issues found"
      refute html =~ "Additional records"
      refute html =~ "Active suppression records"
      refute html =~ "Replay history"
      refute html =~ "Reconciliation history"

      assert_push_event(view, "mailglass:toast", %{
        message: "Email health refreshed.",
        error: false
      })
    end

    test "unmatched webhooks stat card links to support-focused Deliveries evidence", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      %{orphan_event: orphan_event} = insert_support_summary_fixture!()

      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      {:ok, doc} = Floki.parse_document(html)

      unmatched_link =
        doc
        |> Floki.find(~s([data-testid="operator-overview-health-orphans-link"]))
        |> List.first()

      assert unmatched_link != nil,
             "expected operator-overview-health-orphans-link element"

      href = unmatched_link |> Floki.attribute("href") |> List.first() || ""

      assert href =~ "view=deliveries",
             "unmatched-webhooks drill-through href must open Deliveries, got: #{inspect(href)}"

      assert href =~ "support_focus=orphan_backlog",
             "unmatched-webhooks drill-through href must focus orphan_backlog support evidence, got: #{inspect(href)}"

      assert href =~ "support_event_id=#{orphan_event.id}",
             "unmatched-webhooks drill-through href must preserve the oldest unmatched webhook id, got: #{inspect(href)}"

      refute href =~ "status=",
             "unmatched-webhooks drill-through must not pretend unmatched provider webhooks are a delivery status filter"
    end

    test "support-focused Deliveries route renders unmatched evidence without selected delivery",
         %{
           conn: conn
         } do
      conn = operator_conn(conn)
      %{orphan_event: orphan_event} = insert_support_summary_fixture!()

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "support_focus" => "orphan_backlog",
            "support_event_id" => orphan_event.id
          })
        )

      assert html =~ ~s(data-testid="operator-support-focus-detail")
      assert html =~ "Exact Account Event"
      assert html =~ "Oldest provider report: orphan-open"
      assert html =~ "Showing exact Account Event"
      refute html =~ "Select a delivery to inspect its event timeline and suppression state."
    end

    test "exact processed webhook URL retains its ID and current status without a failure claim",
         %{
           conn: conn
         } do
      fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)

      TestRepo.query!(
        "UPDATE mailglass_webhook_events SET status = 'succeeded' WHERE id = $1::uuid AND tenant_id = $2",
        [Ecto.UUID.dump!(fixture.older_webhook_event_id), @tenant_id]
      )

      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "support_focus" => "failed_ingest",
            "support_webhook_event_id" => fixture.older_webhook_event_id
          })
        )

      {:ok, document} = Floki.parse_document(html)
      [exact] = Floki.find(document, "[data-testid='operator-support-exact-evidence']")
      exact_text = Floki.text(exact)

      assert exact_text =~ "Exact Account webhook"
      assert exact_text =~ fixture.older_webhook_event_id
      assert exact_text =~ "Succeeded"
      assert html =~ "Showing the selected webhook event"
      refute exact_text =~ "Exact failed webhook"
      assert html =~ "The selected webhook event is shown below"
    end

    test "exact webhook ID survives a newer failure example and an empty Delivery result", %{
      conn: conn
    } do
      fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)

      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "opened",
            "support_focus" => "failed_ingest",
            "support_webhook_event_id" => fixture.older_webhook_event_id
          })
        )

      assert html =~ ~s(data-testid="operator-support-exact-evidence")
      assert html =~ ~s(data-testid="data-state-empty")
      {:ok, document} = Floki.parse_document(html)
      [exact] = Floki.find(document, "[data-testid='operator-support-exact-evidence']")
      exact_text = Floki.text(exact)
      assert exact_text =~ fixture.older_webhook_event_id
      assert exact_text =~ "Dead"
      refute exact_text =~ fixture.newer_webhook_event_id
      refute Floki.find(exact, "[data-testid='operator-support-linked-delivery']") |> Enum.any?()
    end

    test "exact Account Event is independent of the moving oldest exemplar and reports no linkage",
         %{
           conn: conn
         } do
      fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)

      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "opened",
            "support_focus" => "orphan_backlog",
            "support_event_id" => fixture.newer_unlinked_event_id
          })
        )

      {:ok, document} = Floki.parse_document(html)
      [exact] = Floki.find(document, "[data-testid='operator-support-exact-evidence']")
      exact_text = Floki.text(exact)

      assert exact_text =~ fixture.newer_unlinked_event_id
      assert exact_text =~ "Exact Account Event"
      assert exact_text =~ "No Delivery linkage is recorded for this Event."
      assert exact_text =~ "phase169-long-safe-reference-"
      refute Floki.find(exact, "[data-testid='operator-support-linked-delivery']") |> Enum.any?()
      assert html =~ "phase169-unlinked-event"
    end

    test "a linked exact Event opens its recorded Delivery, not the selected Delivery", %{
      conn: conn
    } do
      fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)
      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "event" => "opened",
            "delivery_id" => fixture.selected_delivery_id,
            "full" => "1",
            "support_focus" => "orphan_backlog",
            "support_event_id" => fixture.linked_event_id
          })
        )

      assert html =~ fixture.selected_delivery_id
      assert html =~ fixture.other_delivery_id
      {:ok, document} = Floki.parse_document(html)
      [exact] = Floki.find(document, "[data-testid='operator-support-exact-evidence']")
      exact_text = Floki.text(exact)
      assert exact_text =~ "Exact Account Event"
      assert exact_text =~ fixture.linked_event_id
      assert exact_text =~ "Linked Delivery: #{fixture.other_delivery_id}"
      refute exact_text =~ "No Delivery linkage is recorded"
      [link] = Floki.find(document, "[data-testid='operator-support-linked-delivery']")
      href = link |> Floki.attribute("href") |> List.first()
      assert href =~ "delivery_id=#{fixture.other_delivery_id}"
      refute href =~ "delivery_id=#{fixture.selected_delivery_id}"
      assert Floki.text(link) =~ fixture.other_delivery_id
    end

    test "exact orphan URL shows its later reconciliation linkage and keeps the source Event ID",
         %{
           conn: conn
         } do
      fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)

      {:ok, reconciliation} =
        Mailglass.Events.append(%{
          tenant_id: @tenant_id,
          delivery_id: fixture.other_delivery_id,
          type: :reconciled,
          occurred_at: DateTime.utc_now(),
          metadata: %{"reconciled_from_event_id" => fixture.newer_unlinked_event_id}
        })

      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "support_focus" => "orphan_backlog",
            "support_event_id" => fixture.newer_unlinked_event_id
          })
        )

      {:ok, document} = Floki.parse_document(html)
      [exact] = Floki.find(document, "[data-testid='operator-support-exact-evidence']")
      exact_text = Floki.text(exact)

      assert exact_text =~ fixture.newer_unlinked_event_id
      assert exact_text =~ reconciliation.id
      assert exact_text =~ fixture.other_delivery_id
      assert exact_text =~ "Resolved by reconciliation Event"
      refute exact_text =~ "No Delivery linkage is recorded for this Event."
      refute exact_text =~ "Exact unmatched Event"
    end

    test "foreign exact support IDs share the non-disclosing Account state", %{conn: conn} do
      _fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)

      foreign =
        insert_webhook_event!(%{
          tenant_id: "foreign-tenant",
          provider_event_id: "secret-foreign-reference"
        })

      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "support_focus" => "failed_ingest",
            "support_webhook_event_id" => foreign.id
          })
        )

      assert html =~ ~s(data-testid="operator-support-exact-not-found")
      refute html =~ foreign.id
      refute html =~ "secret-foreign-reference"
    end

    test "an unavailable exact read does not degrade other Account support observations", %{
      conn: conn
    } do
      fixture = OperatorFixtures.seed_phase169_support_empty!(@tenant_id)
      OperatorFixtures.arm_reader_fault!("operator-1", "exact_unmatched_event", :known)
      OperatorFixtures.arm_reader_fault!("operator-1", "failed_ingest", :known)
      conn = operator_conn(conn)

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{
            "tenant_id" => @tenant_id,
            "view" => "deliveries",
            "support_focus" => "orphan_backlog",
            "support_event_id" => fixture.unlinked_event_id
          })
        )

      assert html =~ ~s(data-testid="operator-support-exact-unavailable")
      assert html =~ ~s(data-testid="support-card-orphan-backlog-tier1")
      assert html =~ "Failed webhook attempts unavailable"
      refute html =~ "No failed webhook attempts in this window"
      refute html =~ "synthetic transient operator read failure"
    end

    @tag :g_168_7
    test "exact support evidence fallback is scoped to the selected Account", %{conn: conn} do
      conn = operator_conn(conn)
      other_tenant_id = "g-168-7-account-b"

      _account_a_delivery =
        insert_delivery!(tenant_id: @tenant_id, provider_message_id: "g-168-7-account-a")

      _other_tenant_delivery =
        insert_delivery!(tenant_id: other_tenant_id, provider_message_id: "g-168-7-account-b")

      webhook =
        insert_webhook_event!(%{
          provider_event_id: "g-168-7-private-provider-event",
          status: :failed
        })

      account_a_path =
        operator_path(%{
          "tenant_id" => @tenant_id,
          "view" => "deliveries",
          "support_focus" => "failed_ingest",
          "support_webhook_event_id" => webhook.id
        })

      {:ok, view, html} = live(conn, account_a_path)
      assert html =~ webhook.id
      assert html =~ webhook.provider_event_id

      # Same-Account transient reads may still show the last exact record as stale.
      OperatorFixtures.arm_reader_fault!("operator-1", "exact_failed_ingest", :known)

      render_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "view" => "deliveries",
          "event" => "opened",
          "support_focus" => "failed_ingest",
          "support_webhook_event_id" => webhook.id
        })
      )

      html = render(view)
      assert html =~ ~s(data-testid="operator-support-exact-stale")
      assert html =~ webhook.id

      # The request identity is otherwise unchanged. A fresh transient failure for
      # Account B must not reuse any exact value loaded under Account A.
      OperatorFixtures.arm_reader_fault!("operator-1", "exact_failed_ingest", :known)

      render_patch(
        view,
        operator_path(%{
          "tenant_id" => other_tenant_id,
          "view" => "deliveries",
          "event" => "opened",
          "support_focus" => "failed_ingest",
          "support_webhook_event_id" => webhook.id
        })
      )

      html = render(view)
      assert html =~ other_tenant_id
      assert html =~ ~s(data-testid="operator-support-exact-unavailable")
      refute html =~ webhook.id
      refute html =~ webhook.provider_event_id
      refute html =~ "synthetic transient operator read failure"
    end

    test "zero Health observations use limited evidence copy without global clearance", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ ~s(data-testid="operator-overview-health"),
             "overview health block must render without crashing"

      refute html =~ "No matching evidence"
      refute html =~ "Email delivery is healthy"
      refute html =~ "All clear"
    end

    test "failed webhook rows remain a named observation without overall health claims", %{
      conn: conn
    } do
      conn = operator_conn(conn)
      insert_webhook_event!(status: :failed)

      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ "Failed webhook attempts"
      assert html =~ "Needs attention"
      refute html =~ "Email delivery is healthy"
    end
  end

  describe "motion-reveal re-fire fix (GAP-19 / MOTION-01)" do
    test "delivery detail pane motion-reveal div carries a record-keyed id (D-01)", %{conn: conn} do
      conn = operator_conn(conn)

      delivery =
        insert_delivery!(
          recipient: "motion@example.com",
          provider: "postmark",
          status: :sent,
          last_event_type: :delivered
        )

      {:ok, _view, html} =
        live(
          conn,
          operator_path(%{"tenant_id" => @tenant_id, "delivery_id" => delivery.id, "full" => "1"})
        )

      assert html =~ ~s(id="delivery-detail-#{delivery.id}")
    end
  end

  defp minutes_ago(minutes), do: DateTime.add(DateTime.utc_now(), -minutes, :minute)

  defp assert_in_order(html, phrases) do
    offsets =
      Enum.map(phrases, fn phrase ->
        case :binary.match(html, phrase) do
          {offset, _length} -> offset
          :nomatch -> flunk("expected #{inspect(phrase)} to appear in rendered HTML")
        end
      end)

    assert offsets == Enum.sort(offsets),
           "expected phrases to appear in order: #{inspect(phrases)}"
  end

  describe "dual table+card presentation (DATA-01, Plan 02 Task 1)" do
    test "both operator-deliveries-table and operator-deliveries-cards testids are rendered when deliveries are present" do
      delivery = %{
        id: "test-delivery-id-001",
        tenant_id: "t1",
        recipient: "dual@example.com",
        provider: "postmark",
        provider_message_id: "pm-dual-001",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: ~U[2026-06-01 12:00:00Z]
      }

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [delivery],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(data-testid="operator-deliveries-table")
      assert html =~ ~s(data-testid="operator-deliveries-cards")
    end

    test "desktop table shows the latest downstream outcome and event" do
      delivery = %{
        id: "test-delivery-id-002",
        tenant_id: "t1",
        recipient: "headers@example.com",
        provider: "postmark",
        provider_message_id: "pm-headers-002",
        status: :sent,
        last_event_type: :delivered,
        last_event_at: ~U[2026-06-01 12:00:00Z],
        delivery_confirmed: true,
        delivered_at: ~U[2026-06-01 12:00:00Z],
        bounced_at: nil,
        terminal: true,
        complained_at: nil,
        suppressed_at: nil
      }

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [delivery],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ "<table"
      assert html =~ ~s(scope="col")
      assert html =~ "Outcome"
      # The class word is the latest event's word, so no separate latest-event line.
      refute html =~ "Latest event"
      assert html =~ "Delivered"
    end

    test "both presentations carry phx-click=select_delivery and phx-value-id; selected delivery carries aria-selected=true in both" do
      delivery = %{
        id: "selected-delivery-id-003",
        tenant_id: "t1",
        recipient: "select@example.com",
        provider: "postmark",
        provider_message_id: "pm-sel-003",
        status: :delivered,
        last_event_type: :delivered,
        last_event_at: ~U[2026-06-01 12:00:00Z]
      }

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [delivery],
          selected_delivery: delivery,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(phx-click="select_delivery")
      assert html =~ ~s(phx-value-id="selected-delivery-id-003")
      # aria-selected="true" must appear for the selected delivery
      assert html =~ ~s(aria-selected="true")
    end

    test "recipients are readable in both table and card presentations" do
      delivery = %{
        id: "mask-delivery-id-004",
        tenant_id: "t1",
        recipient: "masktest@example.com",
        provider: "postmark",
        provider_message_id: "pm-mask-004",
        status: :sent,
        last_event_type: :sent,
        last_event_at: ~U[2026-06-01 12:00:00Z]
      }

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [delivery],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ "masktest@example.com"
      refute html =~ "m*******@e******.com"
    end

    test "delivery id renders with a title attribute equal to the id and a truncate/mono class in both presentations" do
      delivery = %{
        id: "title-delivery-id-005",
        tenant_id: "t1",
        recipient: "title@example.com",
        provider: "postmark",
        provider_message_id: "pm-title-005",
        status: :sent,
        last_event_type: :sent,
        last_event_at: ~U[2026-06-01 12:00:00Z]
      }

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [delivery],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(title="title-delivery-id-005")
      assert html =~ "truncate"
      assert html =~ "mono"
    end

    test "result count reads from page_meta.total_count — 1 email for total_count 1 regardless of list length" do
      delivery = %{
        id: "count-delivery-id-006",
        tenant_id: "t1",
        recipient: "count@example.com",
        provider: "postmark",
        provider_message_id: "pm-count-006",
        status: :sent,
        last_event_type: :sent,
        last_event_at: ~U[2026-06-01 12:00:00Z]
      }

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [delivery, delivery],
          selected_delivery: nil,
          filters_active?: false,
          page_meta: %{
            total_count: 1,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ "1 email"
      refute html =~ "2 emails"
    end
  end

  describe "four distinct data-state branches (DATA-03, Plan 02 Task 2)" do
    test "no-data deliveries path emits data-state-empty with the 'No activity' heading" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :empty,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(data-testid="data-state-empty")
      assert html =~ "No activity in this time window"
    end

    test "error signal emits actionable update recovery distinct from empty" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :error,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(data-testid="data-state-error")
      assert html =~ "Couldn&#39;t load activity for these filters"
      assert html =~ "The read failed. Your filters are unchanged. Retry, or change a filter."
      refute html =~ ~s(data-testid="operator-result-count")

      refute html =~ ~s(data-testid="data-state-empty")
    end

    test "permission-denied signal emits data-state-permission-denied with 'Access restricted' — never the no-data testid" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :permission_denied,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(data-testid="data-state-permission-denied")
      assert html =~ "Access restricted"
      refute html =~ ~s(data-testid="data-state-empty")
    end

    test "stale signal asks the operator to refresh without inventing an observation time" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :stale,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ ~s(data-testid="data-state-stale")
      assert html =~ "Showing earlier results; refresh failed"
      assert html =~ "mailglass couldn&#39;t re-read these results. Retry to check for updates."
      assert html =~ "Retry loading activity"
      refute html =~ ~s(data-testid="operator-stale-loaded-at")
      refute html =~ "14:32"
      refute html =~ ~s(data-testid="operator-result-count")
    end

    @tag :phase176
    test "Phase 176 stale signal with a load time names it in the title and a timestamp line" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :stale,
          loaded_at: ~U[2026-10-28 14:05:09Z],
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      assert html =~ "Showing results from Oct 28, 2026, 2:05 PM UTC; refresh failed"
      assert html =~ ~s(data-testid="operator-stale-loaded-at")
      assert html =~ ~s(datetime="2026-10-28T14:05:09Z")
    end

    test "no two states share a testid — the legacy filtered/truly-empty distinction is preserved within :empty" do
      empty_html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :empty,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      error_html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :error,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      permission_html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :permission_denied,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      stale_html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: [],
          selected_delivery: nil,
          filters_active?: false,
          data_state: :stale,
          page_meta: %{
            total_count: 0,
            page: 1,
            total_pages: 1,
            has_previous?: false,
            has_next?: false
          }
        )

      # :empty and :error must have different testids
      assert empty_html =~ ~s(data-testid="data-state-empty")
      refute empty_html =~ ~s(data-testid="data-state-error")
      assert error_html =~ ~s(data-testid="data-state-error")
      refute error_html =~ ~s(data-testid="data-state-empty")
      # :permission_denied must not use the no-data testid
      assert permission_html =~ ~s(data-testid="data-state-permission-denied")
      refute permission_html =~ ~s(data-testid="data-state-empty")
      # :stale must be distinct
      assert stale_html =~ ~s(data-testid="data-state-stale")
      refute stale_html =~ ~s(data-testid="data-state-empty")
    end
  end

  describe "Health copy stays limited to persisted observations" do
    @tag :g_168_10
    @tag :phase177
    test "stale Health values are scoped to the selected observation window", %{conn: conn} do
      conn = operator_conn(conn)
      provider_event_id = "g-168-10-outside-short-window"

      insert_webhook_event!(%{
        provider_event_id: provider_event_id,
        status: :failed,
        received_at: hours_ago(100),
        processed_at: hours_ago(100)
      })

      {:ok, view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "window_hours" => "168"}))

      assert has_element?(view, "[data-testid='operator-health-window']", "Last 7 days")

      [initial_card] =
        Floki.find(
          Floki.parse_document!(html),
          "[data-testid='operator-overview-health-failures']"
        )

      assert Floki.text(
               hd(
                 Floki.find(
                   initial_card,
                   "[data-testid='operator-overview-health-failures-count']"
                 )
               )
             )
             |> String.trim() == "1"

      # The last value remains valid as stale when a read for the same interval fails.
      OperatorFixtures.arm_reader_fault!("operator-1", "failed_ingest", :known)

      render_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "event" => "opened",
          "window_hours" => "168"
        })
      )

      same_window_html = render(view)
      assert has_element?(view, "[data-testid='operator-health-window']", "Last 7 days")

      [same_window_card] =
        Floki.find(
          Floki.parse_document!(same_window_html),
          "[data-testid='operator-overview-health-failures']"
        )

      assert Floki.text(
               hd(
                 Floki.find(
                   same_window_card,
                   "[data-testid='operator-overview-health-failures-count']"
                 )
               )
             )
             |> String.trim() == "1"

      assert Floki.text(same_window_card) =~ "Not refreshed"

      # The same observation is outside 24 hours. A transient read in this new
      # interval must not relabel the 168-hour value as current or stale.
      OperatorFixtures.arm_reader_fault!("operator-1", "failed_ingest", :known)

      render_patch(
        view,
        operator_path(%{
          "tenant_id" => @tenant_id,
          "event" => "opened",
          "window_hours" => "24"
        })
      )

      changed_window_html = render(view)
      assert has_element?(view, "[data-testid='operator-health-window']", "Last 1 day")

      assert changed_window_html =~ ~s(data-testid="operator-health-unavailable-failed_ingest")

      assert changed_window_html |> Floki.parse_document!() |> Floki.text() =~
               "couldn't be loaded"

      assert changed_window_html =~ "Health check incomplete"
      refute changed_window_html =~ ~s(data-testid="operator-overview-health-failures")
      refute changed_window_html =~ provider_event_id
      refute changed_window_html =~ "synthetic transient operator read failure"
    end

    test "refresh health confirms completed reads", %{conn: conn} do
      {:ok, view, _html} = live(operator_conn(conn), operator_path(%{"tenant_id" => @tenant_id}))
      html = render_click(view, "retry_health")
      assert html =~ "hero-arrow-path"

      assert_push_event(view, "mailglass:toast", %{
        message: "Email health refreshed.",
        error: false
      })
    end

    @tag :phase177
    test "keeps a failed observation isolated while retaining its last known value", %{conn: conn} do
      conn = operator_conn(conn)
      insert_support_summary_fixture!()
      {:ok, view, initial_html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))
      initial = Floki.parse_document!(initial_html)

      initial_orphans =
        initial
        |> Floki.find("[data-testid='operator-overview-health-orphans-count']")
        |> List.first()
        |> Floki.text()

      OperatorFixtures.arm_reader_fault!("operator-1", "orphan_backlog", :known)
      html = render_click(view, "retry_health")
      document = Floki.parse_document!(html)

      assert_push_event(view, "mailglass:toast", %{
        message: "Some health checks couldn't be refreshed. Showing the last results retrieved.",
        error: true
      })

      assert html =~ ~s(data-testid="operator-health-stale-orphan_backlog")

      current_orphans =
        document
        |> Floki.find("[data-testid='operator-overview-health-orphans-count']")
        |> List.first()
        |> Floki.text()

      assert current_orphans == initial_orphans

      assert html =~ ~s(data-testid="operator-overview-health-failures")
      refute html =~ ~s(data-testid="operator-overview-health-suppressions")
      refute html =~ "synthetic transient operator read failure"
    end

    test "propagates unexpected observation failures", %{conn: conn} do
      Process.flag(:trap_exit, true)
      conn = operator_conn(conn)
      {:ok, view, _html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      OperatorFixtures.arm_reader_fault!("operator-1", "failed_ingest", :unexpected)

      exit = catch_exit(render_click(view, "retry_health"))
      assert inspect(exit) =~ "synthetic unexpected operator read failure"
    end

    test "Health subtitle summarizes the investigation task", %{conn: conn} do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ "Find email issues and inspect the records behind them.",
             "Health subtitle should orient the page without listing every record type"
    end

    test "Health subtitle stays focused while attention status stays in cards", %{conn: conn} do
      conn = operator_conn(conn)
      # Insert a failed webhook_event to force attention state
      insert_webhook_event!(status: :failed)

      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ ~s(data-testid="operator-overview-health-failures")

      assert html =~ "Needs attention",
             "attention state must still be visible in the stat-card context"

      refute html =~ "Email delivery needs attention.",
             "Health header must not render the old unexplained status sentence"

      assert html =~ "Find email issues and inspect the records behind them.",
             "Health subtitle should stay focused even in attention state"
    end

    test "Health subtitle never contains 'Oops' or 'Navigate to'", %{conn: conn} do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      refute html =~ "Oops",
             "subtitle must never contain 'Oops'"

      refute html =~ "Navigate to",
             "subtitle must never contain 'Navigate to'"
    end

    test "the Activity gloss line says what one row is", %{conn: conn} do
      conn = operator_conn(conn)
      insert_delivery!(recipient: "sub-test@example.com")

      {:ok, _view, html} =
        live(conn, operator_path(%{"tenant_id" => @tenant_id, "view" => "deliveries"}))

      assert html =~ "Every email your app sent, one row per delivery.",
             "the Activity gloss should say what one row is, without promising proof"
    end

    test "zero observations never render global clearance language", %{conn: conn} do
      conn = operator_conn(conn)
      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      refute html =~ "No matching evidence"
      refute html =~ "Email delivery is healthy"
    end

    test "attention state does NOT render the calm paragraph", %{conn: conn} do
      conn = operator_conn(conn)
      insert_webhook_event!(status: :failed)

      {:ok, _view, html} = live(conn, operator_path(%{"tenant_id" => @tenant_id}))

      refute html =~ "Email delivery is healthy"
    end
  end

  describe "Health overview layout" do
    test "issue rows replace the decorative KPI card grid" do
      insert_webhook_event!(status: :failed)

      {:ok, _view, html} =
        live(operator_conn(build_conn()), operator_path(%{"tenant_id" => @tenant_id}))

      assert html =~ ~s(data-testid="operator-overview-health-failures")
      refute html =~ "mg-stat-card-tooltip"
      refute html =~ ~s(data-testid="operator-overview-health-suppressions")
      refute html =~ ~s(data-testid="operator-health-additional-records")
    end
  end
end

# FACADE-03: zero-admin-code-change proof — admin dashboard renders a written
# record against a schema-isolated DB with NO mailglass_admin/lib/ changes.
#
# Placed in a separate module because ExUnit prohibits setup_all inside a
# describe block. This module owns its own setup_all (DDL phase: CREATE SCHEMA
# + prefixed migration, once before any test, in Sandbox :auto mode) and its
# own per-test setup (Sandbox owner + tenant stamp + conn), reproducing the
# MailglassAdmin.LiveViewCase contract without inheriting its ordering.
#
# Sandbox-owner ordering (footgun 13): schema exists BEFORE the Sandbox owner
# starts. setup_all creates the schema; per-test setup then starts the owner.
defmodule MailglassAdmin.OperatorLive.Facade03SchemaIsolationTest do
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  alias Mailglass.Outbound.Delivery
  alias MailglassAdmin.TestRepo

  @endpoint MailglassAdmin.TestSupport.AdminBootstrap.endpoint()
  @base_path "/ops/mail"
  @schema_prefix "mailglass"
  @schema_tenant "facade03-tenant"

  # Inline wrapper migration — mirrors the one in ShippedMigrationDivergenceTest.
  # The SET LOCAL search_path pin binds v01's unqualified trigger DDL to
  # @schema_prefix so it does not collide with public.mailglass_events.
  defmodule Facade03WrapperMigration do
    use Ecto.Migration

    @prefix "mailglass"

    def up do
      execute("SET LOCAL search_path TO #{@prefix}, public")
      Mailglass.Migration.up(prefix: @prefix, repo: MailglassAdmin.TestRepo)
    end

    def down do
      execute("SET LOCAL search_path TO #{@prefix}, public")
      Mailglass.Migration.down(prefix: @prefix, repo: MailglassAdmin.TestRepo)
    end
  end

  # Inbound wrapper migration — the operator LiveView reads inbound tables
  # (list_tenants → mailglass_inbound_records) on every mount, so the isolated
  # "mailglass" schema must carry the inbound tables too, not just core. Inbound
  # composes via a NESTED migrator (MailglassInbound.Migration.up drives its own
  # Migrations.Postgres), so a naive direct DDL call does not work outside an
  # active Ecto.Migration.Runner — it must be driven by its own
  # Ecto.Migrator.up with a distinct version slot. This mirrors the canonical
  # pattern in mailglass_inbound/test/test_helper.exs.
  defmodule Facade03InboundWrapperMigration do
    use Ecto.Migration

    @prefix "mailglass"

    def up do
      MailglassInbound.Migration.up(prefix: @prefix, repo: MailglassAdmin.TestRepo)
    end

    def down do
      MailglassInbound.Migration.down(prefix: @prefix, repo: MailglassAdmin.TestRepo)
    end
  end

  # Stands up the mailglass schema ONCE before any test in this module.
  # Must run in Sandbox :auto mode so the DDL commits outside any
  # transactional wrapper. Restores :manual after migration so the per-test
  # start_owner! (shared: true) works normally.
  setup_all do
    # Ensure the synthetic endpoint is started (idempotent).
    MailglassAdmin.TestSupport.AdminBootstrap.setup_all()

    # Override :schema so the facade injects prefix: "mailglass" for reads
    # in this module's tests (temporarily; restored in on_exit). Both the core
    # and inbound facades read their own schema key — the operator LiveView
    # touches both (deliveries + inbound records), so both must flip.
    original_schema = Application.get_env(:mailglass, :schema)
    original_inbound_schema = Application.get_env(:mailglass_inbound, :schema)
    Application.put_env(:mailglass, :schema, @schema_prefix)
    Application.put_env(:mailglass_inbound, :schema, @schema_prefix)
    :persistent_term.erase({Mailglass.Config, :schema})
    :persistent_term.erase({MailglassInbound.Config, :schema})

    # DDL phase — flip to :auto so CREATE SCHEMA + migration can commit.
    Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :auto)
    {:ok, _} = TestRepo.query("DROP SCHEMA IF EXISTS #{@schema_prefix} CASCADE")
    {:ok, _} = TestRepo.query("CREATE SCHEMA #{@schema_prefix}")

    # Version slots above the public-schema install slot (99_000_000_000_001 in
    # test_helper.exs) so Ecto's monotonic-order warning does not fire.
    version = System.unique_integer([:positive, :monotonic]) + 99_000_000_100_000
    inbound_version = System.unique_integer([:positive, :monotonic]) + 99_000_000_100_000

    {:ok, _, _} =
      Ecto.Migrator.with_repo(TestRepo, fn repo ->
        Ecto.Migrator.up(repo, version, Facade03WrapperMigration, log: false)
        # Inbound tables into the SAME isolated schema (its own version slot; the
        # inbound migrator composes a nested runner, so it needs a fresh
        # Ecto.Migrator.up rather than a call inside the core wrapper body).
        Ecto.Migrator.up(repo, inbound_version, Facade03InboundWrapperMigration, log: false)
      end)

    # Restore :manual so the per-test setup (start_owner! shared: true) works.
    Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :manual)

    on_exit(fn ->
      # Flip to :auto so cleanup queries can run outside any Sandbox tx wrapper.
      # There is no Sandbox owner at this point (all per-test owners have exited).
      Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :auto)
      {:ok, _} = TestRepo.query("DROP SCHEMA IF EXISTS #{@schema_prefix} CASCADE")

      {:ok, _} =
        TestRepo.query("DELETE FROM schema_migrations WHERE version = ANY($1)", [
          [version, inbound_version]
        ])

      Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :manual)

      if original_schema do
        Application.put_env(:mailglass, :schema, original_schema)
      else
        Application.delete_env(:mailglass, :schema)
      end

      if original_inbound_schema do
        Application.put_env(:mailglass_inbound, :schema, original_inbound_schema)
      else
        Application.delete_env(:mailglass_inbound, :schema)
      end

      :persistent_term.erase({Mailglass.Config, :schema})
      :persistent_term.erase({MailglassInbound.Config, :schema})
    end)

    :ok
  end

  # Per-test setup: start the Sandbox owner (schema already exists from setup_all),
  # stamp the test tenant, build the Phoenix conn. Reproduces LiveViewCase's setup
  # contract (live_view_case.ex:34-40) without inheriting its ordering.
  # Note: the citext probe is intentionally skipped here. The schema creation in
  # setup_all does not drop/recreate the citext extension (it stays in public),
  # so there is no stale-OID risk. The standard probe would fail because
  # SuppressionStore.check goes through the facade with prefix: "mailglass" while
  # the probe's direct TestRepo.insert targets public — conflicting schema contexts.
  setup do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(TestRepo, shared: true)
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)

    Mailglass.Tenancy.put_current(@schema_tenant)

    conn = MailglassAdmin.TestSupport.AdminBootstrap.build_conn()
    {:ok, conn: conn}
  end

  describe "FACADE-03: admin zero-code-change proof — schema-isolated render" do
    test "write→read→render round-trip: delivery in mailglass schema appears in dashboard",
         %{conn: conn} do
      # WRITE: insert a delivery with explicit prefix: "mailglass" so it lands
      # in mailglass.mailglass_deliveries.
      now = DateTime.utc_now()

      delivery =
        %{
          tenant_id: @schema_tenant,
          mailable: "Mailglass.Example.AdminRenderProofMailer",
          stream: :transactional,
          recipient: "facade03-proof@example.com",
          recipient_domain: "example.com",
          provider: "postmark",
          status: :sent,
          last_event_type: :sent,
          last_event_at: now,
          metadata: %{}
        }
        |> Delivery.changeset()
        |> TestRepo.insert!(prefix: @schema_prefix)

      # Isolation check: delivery must NOT be in public schema.
      {:ok, %{rows: [[pub_count]]}} =
        TestRepo.query(
          "SELECT COUNT(*) FROM public.mailglass_deliveries WHERE tenant_id = $1",
          [@schema_tenant]
        )

      assert pub_count == 0,
             "delivery must not land in public.mailglass_deliveries — " <>
               "facade routes to #{@schema_prefix}"

      # READ + RENDER: mount the admin operator LiveView for the test tenant.
      # Operator reads route through Mailglass.Operator.Deliveries →
      # Mailglass.Repo.all/2 → puts prefix: Config.schema() = "mailglass".
      # If the facade were bypassed (write in public), the dashboard would be empty.
      conn =
        conn
        |> Plug.Test.init_test_session(%{
          "current_user_id" => "operator-1",
          "tenant_id" => @schema_tenant,
          "auth_method" => "password",
          "recent_auth_at" =>
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })
        |> Plug.Conn.fetch_session()

      {:ok, _view, html} =
        live(
          conn,
          @base_path <>
            "?" <>
            URI.encode_query(%{"tenant_id" => @schema_tenant, "view" => "deliveries"})
        )

      # The masked recipient (mask_recipient/1 applies) or delivery ID must
      # appear in the deliveries list, proving the facade read from mailglass.*.
      # A facade-bypassing write (in public) would yield an empty dashboard here.
      assert html =~ delivery.id or html =~ "facade03" or html =~ "f***3@e******.com",
             "admin dashboard must render the delivery from #{@schema_prefix}.mailglass_deliveries; " <>
               "a hidden facade-bypassing write (in public) would yield an empty dashboard"

      assert html =~ ~s(data-testid="operator-master-detail"),
             "master-detail must render when deliveries exist in the #{@schema_prefix} schema"
    end
  end
end
