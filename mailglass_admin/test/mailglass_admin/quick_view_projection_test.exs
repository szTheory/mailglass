defmodule MailglassAdmin.QuickViewProjectionTest do
  use MailglassAdmin.LiveViewCase, async: false

  import Ecto.Query
  import Phoenix.Component, only: [sigil_H: 2]

  alias Mailglass.Operator.Deliveries
  alias Mailglass.Operator.Timeline
  alias Mailglass.Events.Event
  alias Mailglass.Tenancy
  alias MailglassAdmin.Copy
  alias MailglassAdmin.Inbound.DetailHeader, as: InboundDetailHeader
  alias MailglassAdmin.Inbound.EvidenceCard
  alias MailglassAdmin.Inbound.QuickView, as: InboundQuickView
  alias MailglassAdmin.OptionalDeps.MailglassInbound
  alias MailglassAdmin.Preview.{AssignsForm, Sidebar}
  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.HealthOverview
  alias MailglassAdmin.Operator.Shell
  alias MailglassAdmin.SurfaceNav
  alias MailglassAdmin.Operator.QuickView, as: DeliveryQuickView
  alias MailglassAdmin.TestSupport.{InboundFixtures, OperatorFixtures}
  alias MailglassDemo.PasswordResetScenarios
  alias MailglassDemo.QuickViewScenarios

  @tag :phase175
  test "Phase 175 Northstar and Fjordline facts match scoped Delivery projections" do
    for {scenario_id, tenant_id} <- [
          {:northstar_complete, "northstar"},
          {:fjordline_long_unicode, "fjordline-aps"}
        ] do
      OperatorFixtures.seed_persona_cohort!()
      Tenancy.put_current(tenant_id)

      page =
        Deliveries.list_recent_deliveries_page(
          %{tenant_id: tenant_id, window_hours: 168},
          per_page: 20
        )

      assert [persisted] = page.entries
      assert page.total_count == 1

      pure = QuickViewScenarios.delivery_investigation(scenario_id)
      expected = pure.delivery

      assert persisted.tenant_id == tenant_id
      assert persisted.tenant_id == expected.tenant_id
      assert persisted.recipient == expected.recipient
      assert persisted.subject == expected.subject
      assert persisted.provider == expected.provider
      assert persisted.provider_message_id == expected.provider_message_id
      assert persisted.mailable == expected.mailable
      assert persisted.status == expected.status
      assert persisted.last_event_type == expected.last_event_type
      assert persisted.stream == expected.stream

      # The materializer generates Delivery IDs and independently anchors event times.
      assert persisted.id != expected.id
      assert %DateTime{} = persisted.last_event_at
      assert %DateTime{} = expected.last_event_at
      assert pure.position == %{index: 1, total: page.total_count}

      persisted_html =
        render_component(&DetailHeader.detail_header/1, Map.put(pure, :delivery, persisted))

      pure_html = render_component(&DetailHeader.detail_header/1, pure)

      assert rendered_text(persisted_html) =~ persisted.id
      assert rendered_text(pure_html) =~ expected.id
      assert rendered_text(persisted_html) =~ pure.account_labels[tenant_id]
      assert rendered_text(pure_html) =~ pure.account_labels[tenant_id]
      assert rendered_text(persisted_html) =~ expected.recipient
      assert rendered_text(pure_html) =~ expected.recipient
    end
  end

  test "Fjordline Delivery pure facts match the tenant-scoped production projection" do
    OperatorFixtures.seed_persona_cohort!()
    Tenancy.put_current("fjordline-aps")

    page =
      Deliveries.list_recent_deliveries_page(
        %{tenant_id: "fjordline-aps", window_hours: 168},
        per_page: 20
      )

    assert [persisted] = page.entries
    assert page.total_count == 1

    pure = QuickViewScenarios.delivery(:fjordline_single_unicode)
    expected = pure.delivery

    assert persisted.tenant_id == "fjordline-aps"
    assert persisted.recipient == expected.recipient
    assert persisted.subject == expected.subject
    assert persisted.provider == expected.provider
    assert persisted.provider_message_id == expected.provider_message_id
    assert persisted.mailable == expected.mailable
    assert persisted.status == expected.status
    assert persisted.last_event_type == expected.last_event_type

    # These timestamps are independently anchored by each materializer.
    assert %DateTime{} = persisted.last_event_at
    assert %DateTime{} = expected.last_event_at
    assert pure.position == %{index: 1, total: page.total_count}

    # The persona's legitimate nil reject reason is outside this list projection.
    assert %Event{reject_reason: nil} =
             TestRepo.one(
               from(event in Event,
                 where: event.tenant_id == "fjordline-aps" and event.type == :delivered,
                 select: event
               )
             )

    persisted_html =
      render_component(
        &DeliveryQuickView.quick_view/1,
        Map.put(pure, :delivery, persisted)
      )

    pure_html = render_component(&DeliveryQuickView.quick_view/1, pure)

    for html <- [persisted_html, pure_html] do
      text = rendered_text(html)
      assert text =~ expected.recipient
      assert text =~ expected.subject
      assert text =~ "Fjordline A/S"
      assert text =~ "POSTMARK"
      assert text =~ "Delivered"
    end

    assert rendered_text(persisted_html) =~ persisted.id
    assert rendered_text(pure_html) =~ expected.id
  end

  test "normal Inbound facts match the scoped production projection at position 3 of 6" do
    pure = QuickViewScenarios.inbound(:northstar_normal)
    expected = pure.record

    Mailglass.Clock.Frozen.freeze(DateTime.add(expected.received_at, 24, :hour))
    on_exit(fn -> Mailglass.Clock.Frozen.unfreeze() end)

    newer_times = [
      DateTime.add(expected.received_at, 3_600),
      DateTime.add(expected.received_at, 1_800)
    ]

    older_times = [
      DateTime.add(expected.received_at, -1_800),
      DateTime.add(expected.received_at, -3_600),
      DateTime.add(expected.received_at, -5_400)
    ]

    Enum.each(newer_times ++ older_times, fn received_at ->
      InboundFixtures.seed_matched!(expected.tenant_id,
        provider: expected.provider,
        recipient: "neighbor-#{DateTime.to_unix(received_at)}@northstar.example",
        subject: "Neighbor record",
        received_at: received_at,
        mailbox: Northstar.Mailboxes.SupportMailbox
      )
    end)

    %{record: inserted} =
      InboundFixtures.seed_matched!(expected.tenant_id,
        provider: expected.provider,
        recipient: expected.envelope_recipient,
        subject: expected.subject,
        received_at: expected.received_at,
        mailbox: Northstar.Mailboxes.SupportMailbox
      )

    Tenancy.put_current(expected.tenant_id)

    page =
      MailglassInbound.list_records_page(
        %{tenant_id: expected.tenant_id, window_hours: 168},
        per_page: 20
      )

    assert page.total_count == 6
    index = Enum.find_index(page.entries, &(&1.id == inserted.id))
    assert index == 2
    persisted = Enum.at(page.entries, index)
    assert persisted.id == inserted.id
    assert persisted.tenant_id == expected.tenant_id
    assert persisted.envelope_recipient == expected.envelope_recipient
    assert persisted.subject == expected.subject
    assert persisted.provider == expected.provider
    assert persisted.outcome == expected.outcome

    assert DateTime.truncate(persisted.received_at, :second) ==
             DateTime.truncate(expected.received_at, :second)

    assert persisted.mailbox == expected.mailbox

    persisted_html =
      render_component(
        &InboundQuickView.quick_view/1,
        Map.put(pure, :record, persisted)
      )

    pure_html = render_component(&InboundQuickView.quick_view/1, pure)

    for html <- [persisted_html, pure_html] do
      text = rendered_text(html)
      assert text =~ expected.envelope_recipient
      assert text =~ expected.subject
      assert text =~ pure.account_labels[expected.tenant_id]
      assert text =~ String.upcase(expected.provider)
      assert text =~ "Accepted"
      assert text =~ "SupportMailbox"
      assert text =~ "3 of 6"
    end

    assert rendered_text(persisted_html) =~ persisted.id
    assert rendered_text(pure_html) =~ expected.id
    assert pure.position == %{index: index + 1, total: page.total_count}
  end

  test "Unicode Inbound facts stay exact and foreign Account rows remain excluded" do
    pure = QuickViewScenarios.inbound(:fjordline_single_unicode)
    expected = pure.record

    Mailglass.Clock.Frozen.freeze(DateTime.add(expected.received_at, 24, :hour))
    on_exit(fn -> Mailglass.Clock.Frozen.unfreeze() end)

    %{record: inserted} =
      InboundFixtures.seed_matched!(expected.tenant_id,
        provider: expected.provider,
        recipient: expected.envelope_recipient,
        subject: expected.subject,
        received_at: expected.received_at,
        mailbox: Fjordline.Mailboxes.SupportMailbox
      )

    %{record: foreign} =
      InboundFixtures.seed_matched!("other-account",
        provider: "postmark",
        recipient: "foreign@example.test",
        subject: "Foreign Account message",
        received_at: expected.received_at
      )

    Tenancy.put_current(expected.tenant_id)

    page =
      MailglassInbound.list_records_page(
        %{tenant_id: expected.tenant_id, window_hours: 168},
        per_page: 20
      )

    assert [persisted] = page.entries
    assert page.total_count == 1
    assert persisted.id == inserted.id
    assert persisted.tenant_id == expected.tenant_id
    assert persisted.envelope_recipient == expected.envelope_recipient
    assert persisted.subject == expected.subject
    assert persisted.provider == expected.provider
    assert persisted.outcome == expected.outcome

    assert DateTime.truncate(persisted.received_at, :second) ==
             DateTime.truncate(expected.received_at, :second)

    assert persisted.mailbox == expected.mailbox

    persisted_html =
      render_component(
        &InboundQuickView.quick_view/1,
        Map.put(pure, :record, persisted)
      )

    pure_html = render_component(&InboundQuickView.quick_view/1, pure)

    for html <- [persisted_html, pure_html] do
      text = rendered_text(html)
      assert text =~ expected.envelope_recipient
      assert text =~ expected.subject
      assert text =~ pure.account_labels[expected.tenant_id]
      assert text =~ String.upcase(expected.provider)
      assert text =~ "Accepted"
      assert text =~ "SupportMailbox"
    end

    assert rendered_text(persisted_html) =~ persisted.id
    assert rendered_text(pure_html) =~ expected.id
    refute Enum.any?(page.entries, &(&1.id == foreign.id))
    assert pure.position == %{index: 1, total: page.total_count}
  end

  test "Helios stays absent and unavailable Inbound remains an honest rendering-only state" do
    OperatorFixtures.seed_persona_cohort!()
    Tenancy.put_current("helios-void")

    delivery_page =
      Deliveries.list_recent_deliveries_page(
        %{tenant_id: "helios-void", window_hours: 168},
        per_page: 20
      )

    assert delivery_page.entries == []

    assert Code.ensure_loaded?(MailglassAdmin.OptionalDeps.MailglassInbound)

    inbound_page =
      MailglassInbound.list_records_page(%{tenant_id: "helios-void", window_hours: 168},
        per_page: 20
      )

    assert inbound_page.entries == []

    unavailable = QuickViewScenarios.inbound(:selected_unavailable)
    assert unavailable.record == nil
    assert unavailable.detail_error == :read_unavailable

    html = render_component(&InboundQuickView.quick_view/1, unavailable)
    assert html =~ "temporarily unavailable"
    refute html =~ "SupportMailbox"
    refute html =~ "Record ID"
  end

  @tag :phase176
  test "Phase 176 retained Inbound evidence scenarios render through production components" do
    long_local =
      "elisabeth.vandenberg-schoonhoven.accounts-payable.rotterdam" <>
        "@finance.vandenberg-freight-forwarding.example"

    # {scenario, markup the header must contain, markup the card must contain}
    table = [
      {:normal_contacts, ["Alex Rivera", "alex.rivera@example.com", "Northstar Billing"],
       ["Reveal raw source", "Raw provider source"]},
      {:long_local_part, [long_local], []},
      {:unicode, ["佐藤美咲@sato-kogyo.example", "Zoë Lindström-Wójcik", "zoe@example.com"], []},
      {:spoofed_display_name,
       [
         "billing@northstar.example",
         "invoices@northstar-payments.example",
         "inbound-address-spoof-cue"
       ], []},
      {:many_recipients,
       ["Show 2 more", "sofia.alvarez@example.com", "hannah.okafor@example.com"], []},
      {:missing_headers, ["No From header", "No To header", "Not recorded by provider"], []},
      {:unparseable, ["Unparseable address", "dispatch (at) carrier-portal.example"], []},
      {:evidence_unknown, [], ["Payload size", "Header count"]},
      {:evidence_empty_revealed, [], ["Provider sent an empty payload.", "Hide raw source"]},
      {:evidence_large_revealed, [], ["inbound-evidence-raw", "NS-48240"]},
      {:evidence_denied, [], ["permission to reveal raw source."]}
    ]

    for {id, header_needles, card_needles} <- table do
      scenario = QuickViewScenarios.inbound_evidence(id)

      header =
        render_component(&InboundDetailHeader.detail_header/1,
          detail: scenario.detail,
          account_labels: scenario.account_labels
        )

      card =
        render_component(&EvidenceCard.evidence_card/1,
          evidence: scenario.evidence,
          reveal_state: scenario.reveal_state,
          received_at: scenario.received_at
        )

      assert header =~ ~s(data-testid="inbound-detail-header"), "#{id} header"
      assert header =~ ~s(data-testid="inbound-contact-delivered-to"), "#{id} delivered-to"
      assert card =~ ~s(data-testid="inbound-evidence-card"), "#{id} card"
      assert scenario.proof_boundary == "story-render-only"
      assert scenario.scenario_id == "inbound-evidence-" <> String.replace("#{id}", "_", "-")

      for needle <- header_needles do
        assert header =~ needle, "#{id}: header should contain #{inspect(needle)}"
      end

      for needle <- card_needles do
        assert card =~ needle, "#{id}: card should contain #{inspect(needle)}"
      end

      # No retained fixture may show a masked-looking address.
      refute header =~ ~r/\w\*{2,}@/, "#{id}: masked-looking address in header"
    end

    # Defining facts that need more than a substring.
    assert render_scenario(:normal_contacts).header =~ "Provider message ID"

    assert render_scenario(:normal_contacts).header =~
             "20261028091434.4f1a9c2e7b3d8a05@mg.northstar.example"

    assert render_scenario(:spoofed_display_name).header =~ "inbound-address-spoof-cue"
    refute render_scenario(:normal_contacts).header =~ "inbound-address-spoof-cue"

    assert scenario_header_text(:many_recipients) |> count("@example.com") >= 7

    # Unknown size and count read Unavailable, never 0 bytes.
    unknown = render_scenario(:evidence_unknown).card
    assert fact(unknown, "Payload size") == "Unavailable"
    assert fact(unknown, "Header count") == "Unavailable"
    refute rendered_text(unknown) =~ "0 bytes"
    refute unknown =~ ~s(data-testid="inbound-evidence-raw")

    # A genuinely empty payload is a known zero, revealed with its own copy.
    empty = render_scenario(:evidence_empty_revealed).card
    assert fact(empty, "Payload size") == "0 bytes"
    assert empty =~ ~s(aria-expanded="true")
    assert empty =~ ~s(data-testid="inbound-evidence-raw")

    # Multi-KB revealed source: scrollable focusable <pre> and a thousands-separated size.
    large = render_scenario(:evidence_large_revealed).card
    assert large =~ ~r/<pre[^>]*tabindex="0"/
    assert fact(large, "Payload size") =~ ~r/^\d{1,3}(,\d{3})+ bytes$/

    # Denied: the denied copy shows and no payload byte reaches the markup.
    denied = render_scenario(:evidence_denied).card
    assert denied =~ ~s(data-testid="inbound-evidence-denied")
    # The account numbers exist only in the denied payload and raw MIME.
    refute denied =~ "DE89 3704 0044 0532 0130 00"
    refute denied =~ "GB82 WEST 1234 5698 7654 32"
    refute denied =~ ~s(data-testid="inbound-evidence-raw")

    assert_raise ArgumentError, ~r/unknown retained Inbound evidence scenario/, fn ->
      QuickViewScenarios.inbound_evidence(:no_such_scenario)
    end
  end

  @health_overview_keys ~w(issues activity states deliveries_path inbound_path window_copy
                           window_description observed_at absence absence_queued)a

  @health_issue_testids ~w(
    operator-health-deliveries-failed
    operator-health-deliveries-bounced
    operator-health-deliveries-rejected
    operator-health-deliveries-deferred
    operator-health-inbound-failed
    operator-health-inbound-no_match
    operator-overview-health-failures
    operator-overview-health-orphans
  )

  @tag :phase177
  test "Phase 177 northstar_normal Health scenario renders through the production component" do
    scenario = QuickViewScenarios.health_overview(:northstar_normal)

    assert scenario.scenario_id == "health-overview-northstar-normal"
    assert scenario.variation_id == "northstar_normal"
    assert scenario.state == "normal-no-issues"
    assert scenario.proof_boundary == "story-render-only"
    assert is_binary(scenario.role_job)

    assigns = Map.take(scenario, @health_overview_keys)
    assert Enum.sort(Map.keys(assigns)) == Enum.sort(@health_overview_keys)

    html = render_component(&HealthOverview.overview/1, assigns)
    assert html =~ ~s(data-testid="operator-health-layout")
    assert html =~ "No issues found"
    assert scenario.absence.verdict == :confirmed_flowing
    assert scenario.absence_queued == %{count: 0, lookback_hours: 720}

    for issue <- scenario.issues do
      assert html =~ ~s(data-testid="#{issue.testid}"), "#{issue.testid} row"
    end

    assert_raise ArgumentError, ~r/unknown retained Health scenario/, fn ->
      QuickViewScenarios.health_overview(:no_such_scenario)
    end
  end

  @tag :phase177
  test "Phase 177 northstar_normal Health scenario matches the population the real route derives" do
    OperatorFixtures.seed_persona_cohort!()
    scenario = QuickViewScenarios.health_overview(:northstar_normal)

    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    conn =
      Phoenix.ConnTest.build_conn()
      |> Plug.Test.init_test_session(%{
        "current_user_id" => "operator-1",
        "tenant_id" => "northstar",
        "auth_method" => "password",
        "recent_auth_at" => now
      })

    {:ok, _view, live_html} = live(conn, "/ops/mail?tenant_id=northstar")

    region =
      live_html
      |> Floki.parse_document!()
      |> Floki.find("[data-testid='operator-overview-health']")

    live_issues =
      for node <- Floki.find(region, "[data-testid]"),
          testid = node |> Floki.attribute("data-testid") |> List.first(),
          testid in @health_issue_testids do
        count =
          region
          |> Floki.find("[data-testid='#{testid}-count']")
          |> Floki.text()
          |> String.trim()
          |> String.to_integer()

        {testid, count}
      end

    manifest_issues = Enum.map(scenario.issues, &{&1.testid, &1.count})
    assert live_issues == manifest_issues

    # Activity totals come from the same derivation; an empty issue list alone
    # would make the comparison vacuous.
    live_activity =
      for id <- ~w(operator-health-outbound-activity operator-health-inbound-activity) do
        region
        |> Floki.find("[data-testid='#{id}'] .tabular-nums")
        |> Floki.text()
        |> String.trim()
        |> String.to_integer()
      end

    assert live_activity == [scenario.activity.deliveries.total, scenario.activity.inbound.total]
    assert live_activity == [1, 0]
  end

  @tag :phase177
  test "Phase 177 retained Health scenarios render their defining states through production markup" do
    # {scenario, markup that must appear, markup that must not appear}
    table = [
      {:helios_empty, ["No mail activity in this period"],
       ["<ul", "Needs attention", "No issues found"]},
      {:stale,
       [
         "Not refreshed",
         "Needs attention",
         ~r/Webhook processing wasn(&#39;|')t refreshed/,
         "Showing results from"
       ], ["No issues found"]},
      {:unavailable,
       [
         "Health check incomplete",
         ~r/couldn(&#39;|')t be loaded\./,
         "Inbound activity unavailable"
       ], ["No issues found"]},
      {:fjordline_long_unicode, ["48213907", "1204388", "Provider reports that match no email"],
       ["No issues found"]}
    ]

    for {id, needles, absent} <- table do
      scenario = QuickViewScenarios.health_overview(id)
      assert scenario.proof_boundary == "story-render-only"
      assert scenario.scenario_id == "health-overview-" <> String.replace("#{id}", "_", "-")
      assert scenario.absence == nil
      assert scenario.absence_queued == nil

      html =
        render_component(&HealthOverview.overview/1, Map.take(scenario, @health_overview_keys))

      assert html =~ ~s(data-testid="operator-health-layout"), "#{id} layout"

      for needle <- needles,
          do: assert(html =~ needle, "#{id}: should contain #{inspect(needle)}")

      for needle <- absent,
          do: refute(html =~ needle, "#{id}: must not contain #{inspect(needle)}")

      for issue <- scenario.issues do
        assert html =~ ~s(data-testid="#{issue.testid}"), "#{id}: #{issue.testid} row"
      end
    end
  end

  @tag :phase177
  test "Phase 177 Health escapes hostile issue text and keeps ten-digit counts" do
    scenario = QuickViewScenarios.health_overview(:fjordline_long_unicode)
    [first | rest] = scenario.issues

    hostile = %{
      first
      | count: 1_234_567_890,
        label: "Fjordline A/S <img src=x onerror=alert(1)> Zoë 山田太郎 مرحبا بالعالم 😀"
    }

    html =
      render_component(
        &HealthOverview.overview/1,
        scenario |> Map.take(@health_overview_keys) |> Map.put(:issues, [hostile | rest])
      )

    for needle <- ["1234567890", "&lt;img src=x onerror=alert(1)&gt;", "山田太郎", "😀"],
        do: assert(html =~ needle, "should contain #{inspect(needle)}")

    refute html =~ "<img src=x"
  end

  @tag :phase177
  test "Phase 177 Account scope escapes a hostile Account label in the control and the menu" do
    label =
      "Fjordline A/S <img src=x onerror=alert(1)> Zoë 山田太郎 مرحبا بالعالم 😀 Account <b>bold</b>"

    scenario = QuickViewScenarios.account_scope(:long_label)
    [selected | rest] = scenario.tenant_options

    html =
      account_scope_html(%{
        scenario
        | tenant_options: [%{selected | label: label} | rest],
          account_labels: Map.put(scenario.account_labels, selected.id, label)
      })

    for needle <- ["&lt;b&gt;bold&lt;/b&gt;", "山田太郎", "😀", "break-words"],
        do: assert(html =~ needle, "should contain #{inspect(needle)}")

    refute html =~ "<b>bold</b>"
    refute html =~ "<img src=x"
  end

  @tag :phase177
  test "Phase 177 retained Account scope scenarios render the control inside the scope group" do
    # {scenario, markup that must appear, markup that must not appear}
    table = [
      {:none, ["No Accounts yet"], ["<details", "operator-account-option"]},
      {:one, ["Northstar Logistics"], ["<details", "operator-account-option"]},
      {:many, ["<details", "Available Accounts", "Helios Trial", "Fjordline A/S"],
       ["No Accounts yet"]},
      {:long_label,
       [
         "Fjordline Færge- og Godstransport A/S, Sønderjylland og de sydfynske øer",
         "break-words"
       ], []}
    ]

    for {id, needles, absent} <- table do
      scenario = QuickViewScenarios.account_scope(id)
      assert scenario.proof_boundary == "story-render-only"
      assert scenario.scenario_id == "account-scope-" <> String.replace("#{id}", "_", "-")

      html = account_scope_html(scenario)
      assert html =~ ~s(data-testid="operator-account-context"), "#{id} control"
      assert html =~ ~s(data-testid="surface-nav-scope-group"), "#{id} scope group"
      assert html =~ "Applies to Health, Activity and Inbound.", "#{id} scope description"

      for needle <- needles,
          do: assert(html =~ needle, "#{id}: should contain #{inspect(needle)}")

      for needle <- absent,
          do: refute(html =~ needle, "#{id}: must not contain #{inspect(needle)}")
    end

    many = account_scope_html(QuickViewScenarios.account_scope(:many))
    assert length(String.split(many, ~s(data-testid="operator-account-option"))) - 1 == 3

    assert_raise ArgumentError, ~r/unknown retained Account scope scenario/, fn ->
      QuickViewScenarios.account_scope(:no_such_scenario)
    end
  end

  @tag :phase177
  test "Phase 177 retained Preview chrome scenarios show a plain return and never an Account" do
    valid = preview_chrome_html(QuickViewScenarios.preview_chrome(:valid_return))
    assert valid =~ ~s(data-testid="preview-return-link")
    # The manifest supplies this label as data; it must read as the production label.
    assert valid =~ MailglassAdmin.Preview.ReturnContext.back_label("deliveries")
    assert valid =~ "Back to Activity"
    assert valid =~ ~s(data-testid="preview-scope-label")
    assert valid =~ "Not tied to an Account"

    direct = preview_chrome_html(QuickViewScenarios.preview_chrome(:direct_entry))
    refute direct =~ ~s(data-testid="preview-return-link")
    assert direct =~ ~s(data-testid="preview-scope-label")

    for {id, html} <- [valid_return: valid, direct_entry: direct] do
      scenario = QuickViewScenarios.preview_chrome(id)
      assert scenario.proof_boundary == "story-render-only"
      assert scenario.scenario_id == "preview-chrome-" <> String.replace("#{id}", "_", "-")
      assert html =~ ~s(data-testid="surface-nav-sidebar")

      visible = Regex.replace(~r/<[^>]*>/, html, "")

      for forbidden <- ["Fjordline", "Northstar", "fjordline-aps", "northstar", "Helios"] do
        refute visible =~ forbidden, "#{id}: visible text names #{forbidden}"
      end
    end

    assert_raise ArgumentError, ~r/unknown retained Preview chrome scenario/, fn ->
      QuickViewScenarios.preview_chrome(:no_such_scenario)
    end
  end

  @tag :phase177
  test "Phase 177 Account scope and Preview chrome story files compose their production components" do
    account = File.read!(story_path("areas/account_scope.story.exs"))
    assert {:defmodule, _, _} = Code.string_to_quoted!(account)
    assert account =~ "Storybook.Areas.AccountScope"
    assert account =~ "QuickViewScenarios.account_scope"
    assert account =~ "Shell.account_context"
    assert account =~ "SurfaceNav.nav"

    preview = File.read!(story_path("areas/preview_chrome.story.exs"))
    assert {:defmodule, _, _} = Code.string_to_quoted!(preview)
    assert preview =~ "Storybook.Areas.PreviewChrome"
    assert preview =~ "QuickViewScenarios.preview_chrome"
    assert preview =~ "SurfaceNav.nav"

    health = File.read!(story_path("areas/health_overview.story.exs"))

    for id <- ~w(northstar_normal helios_empty stale unavailable fjordline_long_unicode) do
      assert health =~ id, "Health story must list #{id}"
    end
  end

  @tag :phase177
  test "Phase 177 manifest carries the eleven retained scenarios with the full object shape" do
    ids = ~w(
      health-overview-northstar-normal health-overview-helios-empty health-overview-stale
      health-overview-unavailable health-overview-fjordline-long-unicode
      account-scope-none account-scope-one account-scope-many account-scope-long-label
      preview-chrome-valid-return preview-chrome-direct-entry
    )

    retained =
      QuickViewScenarios.scenarios()
      |> Enum.filter(
        &String.starts_with?(&1["id"], ["health-overview-", "account-scope-", "preview-chrome-"])
      )

    assert Enum.sort(Enum.map(retained, & &1["id"])) == Enum.sort(ids)

    required =
      ~w(id story_path theme_owner variation_id role_job source cohort
                  state reason owning_requirements proof_boundary feedback_ids rendered projection)

    for scenario <- retained do
      for key <- required,
          do: assert(Map.has_key?(scenario, key), "#{scenario["id"]} lacks #{key}")

      assert scenario["proof_boundary"] == "story-render-only"
      assert scenario["rendered"] == true
    end
  end

  @tag :phase177
  test "Phase 177 Health story file composes the production component from the manifest builder" do
    source = File.read!(story_path("areas/health_overview.story.exs"))
    assert {:defmodule, _, _} = Code.string_to_quoted!(source)
    assert source =~ "Storybook.Areas.HealthOverview"
    assert source =~ "QuickViewScenarios.health_overview"
    assert source =~ "HealthOverview.overview"
  end

  @tag :phase178
  test "Phase 178 Preview authoring story file composes the production components from the manifest builder" do
    source = File.read!(story_path("areas/preview_authoring.story.exs"))
    assert {:defmodule, _, _} = Code.string_to_quoted!(source)
    assert source =~ "Storybook.Areas.PreviewAuthoring"
    assert source =~ "QuickViewScenarios.preview_authoring"
    assert source =~ "AssignsForm.assigns_form"
    assert source =~ "Sidebar.menu"
    # Storybook's header picker is the only theme control; it reaches this wrapper.
    refute source =~ "review-theme"
    assert source =~ ~s(data-theme-owner="preview-authoring-story")
  end

  @tag :phase178
  test "Phase 178 Preview authoring typed values decode to the InviteMailer scenario defaults" do
    scenario = QuickViewScenarios.preview_authoring(:typed_values)

    assert scenario.form.scenario_assigns ==
             MailglassAdmin.Fixtures.InviteMailer.preview_props()[:invite_admin]

    assert scenario.form.draft_assigns == %{}
    assert scenario.form.field_errors == %{}
    assert scenario.scenario_id == "preview-authoring-typed-values"
    assert scenario.proof_boundary == "story-render-only"
    assert scenario.menu.open == false
  end

  @tag :phase178
  test "Phase 178 Preview authoring typed values story render shows the live route's field set",
       %{conn: conn} do
    story_form = preview_authoring_form(:typed_values)
    story_fields = field_summary(Floki.parse_fragment!(story_form))

    assert length(story_fields) == 8
    assert {"Inviter", "text"} in story_fields
    assert {"Seats", "number"} in story_fields
    assert {"Send reminder?", "checkbox"} in story_fields
    assert {"Expires on", "date"} in story_fields
    assert {"Role (atom)", "readonly"} in story_fields
    assert {"Metadata (map)", "readonly"} in story_fields
    assert {"Invited at (DateTime)", "readonly"} in story_fields

    assert story_form =~ ~s(data-testid="preview-assigns-readonly-note")

    conn =
      Plug.Test.init_test_session(conn, %{
        "mailables" => [MailglassAdmin.Fixtures.InviteMailer]
      })

    {:ok, _view, live_html} =
      live(conn, "/dev/mail/MailglassAdmin.Fixtures.InviteMailer/invite_admin")

    live_form =
      live_html
      |> Floki.parse_document!()
      |> Floki.find("[data-testid='preview-assigns-form']")

    assert live_form != []
    assert field_summary(live_form) == story_fields
  end

  @tag :phase178
  test "Phase 178 Preview authoring rows carry the full object shape and stay out of the axe selection" do
    retained = authoring_scenarios()
    assert retained != []

    required =
      ~w(id story_path theme_owner variation_id role_job source cohort
         state reason owning_requirements proof_boundary feedback_ids rendered projection)

    for scenario <- retained do
      for key <- required,
          do: assert(Map.has_key?(scenario, key), "#{scenario["id"]} lacks #{key}")

      assert scenario["story_path"] == "/dev/storybook/areas/preview_authoring"
      assert scenario["theme_owner"] == "preview-authoring-story"
      assert scenario["proof_boundary"] == "story-render-only"
      assert scenario["rendered"] == true
      assert scenario["cohort"] == "none"
      assert "STORY-07" in scenario["owning_requirements"]
    end

    ids = Enum.map(retained, & &1["id"])
    assert ids == Enum.uniq(ids)
    variation_ids = Enum.map(retained, & &1["variation_id"])
    assert variation_ids == Enum.uniq(variation_ids)

    axe = Jason.decode!(File.read!(manifest_path()))["axe_selection"]
    assert length(axe) == 20
    refute Enum.any?(axe, &String.starts_with?(&1["scenario_id"], "preview-authoring-"))
  end

  @tag :phase178
  test "Phase 178 Preview authoring builder raises for an unknown scenario" do
    assert_raise ArgumentError, ~r/unknown retained Preview authoring scenario/, fn ->
      QuickViewScenarios.preview_authoring(:no_such_scenario)
    end
  end

  @tag :phase178
  test "Phase 178 Preview authoring typed values menu renders the readable trigger" do
    html = preview_authoring_menu(:typed_values)
    assert html =~ ~s(data-testid="preview-email-menu-trigger")
    assert html =~ "Invite admin"
    assert html =~ "MailglassDemoWeb.Mailers.AccountMailer.invite_admin"
  end

  @tag :phase178
  test "Phase 178 Preview authoring manifest carries exactly the five retained variations in story order" do
    ids = ~w(
      preview-authoring-typed-values preview-authoring-no-editable
      preview-authoring-field-error preview-authoring-long-unicode
      preview-authoring-duplicate-label
    )

    assert Enum.map(authoring_scenarios(), & &1["id"]) == ids

    assert Enum.map(authoring_scenarios(), & &1["variation_id"]) ==
             ~w(typed_values no_editable field_error long_unicode duplicate_label)

    story = File.read!(story_path("areas/preview_authoring.story.exs"))
    assert story =~ "[:typed_values, :no_editable, :field_error, :long_unicode, :duplicate_label]"

    for scenario <- authoring_scenarios() do
      assert scenario["feedback_ids"] -- ["fb-preview-reset", "fb-preview-identity"] == []
      assert scenario["feedback_ids"] != []
    end
  end

  @tag :phase178
  test "Phase 178 Preview authoring no_editable renders the no-editable message and no note" do
    html = preview_authoring_form(:no_editable)
    assert html =~ ~s(data-testid="preview-no-editable-assigns")
    assert html =~ "There are no editable values here."
    refute html =~ "preview-assigns-readonly-note"
    assert html =~ "Restore defaults"
  end

  @tag :phase178
  test "Phase 178 Preview authoring field_error renders the specific error with an error-only describedby" do
    html = preview_authoring_form(:field_error)
    assert html =~ "Enter a whole number."

    [input] = html |> Floki.parse_fragment!() |> Floki.find("input#assigns-seats")
    assert Floki.attribute(input, "aria-invalid") == ["true"]
    assert Floki.attribute(input, "aria-describedby") == ["assigns-seats-error"]
    assert Floki.attribute(input, "value") == ["2.5"]

    [error] = html |> Floki.parse_fragment!() |> Floki.find("#assigns-seats-error")
    assert Floki.text(error) =~ "Enter a whole number."

    # A field without a parse error carries neither attribute.
    [label] = html |> Floki.parse_fragment!() |> Floki.find("input#assigns-inviter")
    assert Floki.attribute(label, "aria-invalid") == []
    assert Floki.attribute(label, "aria-describedby") == []
  end

  @tag :phase178
  test "Phase 178 Preview authoring long_unicode shows the raw atom in the technical line" do
    scenario = QuickViewScenarios.preview_authoring(:long_unicode)
    html = preview_authoring_menu(:long_unicode)
    doc = Floki.parse_fragment!(html)

    raw = Atom.to_string(scenario.menu.current_scenario)
    assert raw == "willkommen_für_geschäftskunden__zürich_jahresabonnement"

    technical =
      doc |> Floki.find(~s([data-testid="preview-email-menu-active-technical"])) |> Floki.text()

    assert technical =~ raw
    assert technical =~ "MailglassDemoWeb.Mailers.AccountMailer."

    primary =
      doc
      |> Floki.find(~s([data-testid="preview-email-menu-active-scenario"]))
      |> Floki.text()
      |> String.trim()

    assert primary == "Willkommen für geschäftskunden zürich jahresabonnement"
    refute primary =~ "  "
  end

  @tag :phase178
  test "Phase 178 Preview authoring duplicate_label opens the menu with distinct primaries and Mailable labels" do
    html = preview_authoring_menu(:duplicate_label)
    doc = Floki.parse_fragment!(html)

    [details] = Floki.find(doc, ~s(details[data-picker-variant="menu"]))
    assert Floki.attribute(details, "open") != []

    options =
      Floki.find(
        doc,
        ~s([data-testid="preview-email-menu-option"], [data-testid="preview-email-menu-active-option"])
      )

    unicode_primaries =
      for option <- options,
          label =
            option
            |> Floki.find(~s([data-testid="preview-email-menu-option-label"]))
            |> Floki.text()
            |> String.trim(),
          label =~ "geschäftskunden",
          do: label

    assert length(unicode_primaries) == 2
    assert unicode_primaries == Enum.uniq(unicode_primaries)

    groups =
      doc
      |> Floki.find(~s([data-testid="preview-email-menu-group-label"]))
      |> Enum.map(&(&1 |> Floki.text() |> String.trim()))

    assert length(groups) == 2
    assert groups == Enum.uniq(groups)
    assert Enum.any?(groups, &String.ends_with?(&1, "Northstar.Billing.ReceiptMailer"))
    assert Enum.any?(groups, &String.ends_with?(&1, "Fjordline.Billing.ReceiptMailer"))
  end

  describe "password reset flow" do
    test "the typo bounce reads Failed with the recorded cause, as the persisted row does" do
      flow = PasswordResetScenarios.flow(:detail_typo_bounce)
      html = render_component(&PasswordResetScenarios.screen/1, flow)
      document = Floki.parse_document!(html)

      assert [root] = Floki.find(document, "[data-testid=password-reset-flow]")
      assert Floki.attribute(root, "data-variation") == ["detail_typo_bounce"]

      assert [verdict] = Floki.find(document, "[data-testid=delivery-verdict]")
      assert Floki.attribute(verdict, "data-verdict-class") == ["failed"]

      assert verdict
             |> Floki.find("[data-testid=delivery-verdict-cause]")
             |> Floki.text()
             |> String.trim() == "The provider reported: invalid address."

      assert "Next step" in Enum.map(
               Floki.find(verdict, "h4"),
               &(&1 |> Floki.text() |> String.trim())
             )

      refute html =~ Copy.undetermined_sentence()

      %{tenant_id: tenant_id, ids: ids} = OperatorFixtures.seed_phase182_journey!()
      Tenancy.put_current(tenant_id)
      filters = %{tenant_id: tenant_id, delivery_id: ids.bounce}

      persisted_html =
        render_component(&DetailHeader.detail_header/1,
          delivery: Deliveries.get_delivery(filters, []),
          timeline_events: Timeline.list_delivery_events(filters, limit: 101),
          timeline_state: :ready,
          suppression_state: nil,
          suppression_read_state: :ready
        )

      assert verdict_block_text(html) == verdict_block_text(persisted_html)
    end

    test "the quick view flow says why, as the persisted row does" do
      flow = PasswordResetScenarios.flow(:quick_view_failed)
      html = render_component(&PasswordResetScenarios.screen/1, flow)

      %{tenant_id: tenant_id, ids: ids} = OperatorFixtures.seed_phase182_journey!()
      Tenancy.put_current(tenant_id)
      filters = %{tenant_id: tenant_id, delivery_id: ids.bounce}

      persisted_html =
        render_component(&DeliveryQuickView.quick_view/1,
          delivery: Deliveries.get_delivery(filters, []),
          timeline_events: Timeline.list_delivery_events(filters, limit: 101),
          timeline_state: :ready,
          suppression_state: nil,
          suppression_read_state: :ready,
          full_path: "/ops/mail?full=1",
          close_path: "/ops/mail"
        )

      assert quick_verdict_text(html) =~ "The provider reported: invalid address."
      assert quick_verdict_text(html) == quick_verdict_text(persisted_html)
    end

    test "every flow recipient is on a reserved domain and unknown ids raise" do
      ids = PasswordResetScenarios.variation_ids()
      assert :detail_typo_bounce in ids

      for id <- ids do
        recipient = PasswordResetScenarios.flow(id).delivery.recipient

        assert String.ends_with?(recipient, [".example", "@example.com"]),
               "#{id}: #{recipient} is not on a reserved domain"
      end

      assert_raise ArgumentError, ~r/unknown password reset flow variation/, fn ->
        PasswordResetScenarios.flow(:no_such_variation)
      end
    end

    test "variation_ids/0 lists the five states of the investigation in order" do
      assert PasswordResetScenarios.variation_ids() == [
               :search_results,
               :quick_view_failed,
               :detail_typo_bounce,
               :detail_sent_no_report,
               :detail_nil_reason_bounce
             ]
    end

    test "every flow state renders its own state and never an undetermined verdict" do
      for id <- PasswordResetScenarios.variation_ids() do
        document = flow_document(id)

        assert [root] = Floki.find(document, "[data-testid=password-reset-flow]")
        assert Floki.attribute(root, "data-variation") == [Atom.to_string(id)]
        refute squish(document) =~ Copy.undetermined_sentence(), "#{id}: verdict is undetermined"
        assert_flow_state(id, document)
      end
    end

    test "sent with no report and the no-reason bounce read as their persisted rows do" do
      %{tenant_id: tenant_id, ids: ids} = OperatorFixtures.seed_phase182_journey!()
      Tenancy.put_current(tenant_id)

      for {id, case_id} <- [
            detail_sent_no_report: :sent_no_report,
            detail_nil_reason_bounce: :nil_reason_bounce
          ] do
        html =
          render_component(&PasswordResetScenarios.screen/1, PasswordResetScenarios.flow(id))

        filters = %{tenant_id: tenant_id, delivery_id: Map.fetch!(ids, case_id)}

        persisted_html =
          render_component(&DetailHeader.detail_header/1,
            delivery: Deliveries.get_delivery(filters, []),
            timeline_events: Timeline.list_delivery_events(filters, limit: 101),
            timeline_state: :ready,
            suppression_state: nil,
            suppression_read_state: :ready
          )

        assert {id, verdict_block_text(html)} == {id, verdict_block_text(persisted_html)}
      end
    end

    test "no flow variation claims a retry, and the no-reason bounce shows only the fallback cause" do
      retry_claim = ~r/next try|will retry|retrying|retry window/i

      # The pattern has to recognise the wording it forbids.
      for claim <- ["Next try at 10:00", "We WILL RETRY", "Retrying now", "In the retry window"],
          do: assert(claim =~ retry_claim)

      for id <- PasswordResetScenarios.variation_ids() do
        refute squish(flow_document(id)) =~ retry_claim, "#{id} claims a retry"
      end

      document = flow_document(:detail_nil_reason_bounce)

      assert cause_texts(document) == [Copy.fallback_reason()]
      # Every cause sentence for a recorded reason starts this way.
      refute squish(document) =~ "The provider reported:"
    end
  end

  # The verdict class each retained history must read as, from its recorded last event.
  @retained_verdict_classes %{"delivered" => "delivered", "bounced" => "failed"}

  describe "retained delivery stories read a verdict" do
    test "every retained Delivery investigation variation reads its recorded outcome" do
      scenarios = retained_scenarios("delivery-investigation-")
      assert length(scenarios) == 9

      for scenario <- scenarios do
        id = scenario["variation_id"]
        story = QuickViewScenarios.delivery_investigation(String.to_atom(id))

        # The same assigns the retained story passes to the component.
        html =
          render_component(&DetailHeader.detail_header/1,
            delivery: story.delivery,
            account_labels: story.account_labels
          )

        assert_retained_verdict(html, scenario)
      end
    end

    test "every retained Delivery Quick view scenario reads its recorded outcome" do
      scenarios = retained_scenarios("qv-delivery-")
      assert length(scenarios) == 4

      for scenario <- scenarios do
        id = scenario["variation_id"]
        assigns = QuickViewScenarios.delivery(String.to_atom(id))

        html = render_component(&DeliveryQuickView.quick_view/1, assigns)

        assert_retained_verdict(html, scenario)
      end
    end

    test "each bounced Quick view story says no reason was recorded, as its facts record none" do
      causes =
        Map.new(retained_scenarios("qv-delivery-"), fn scenario ->
          id = scenario["variation_id"]
          assigns = QuickViewScenarios.delivery(String.to_atom(id))
          html = render_component(&DeliveryQuickView.quick_view/1, assigns)

          {id, html |> Floki.parse_document!() |> cause_texts()}
        end)

      assert causes == %{
               "northstar_normal" => [Copy.fallback_reason()],
               "northstar_first" => [Copy.fallback_reason()],
               "northstar_last" => [Copy.fallback_reason()],
               "fjordline_single_unicode" => []
             }
    end
  end

  defp retained_scenarios(prefix) do
    Enum.filter(
      QuickViewScenarios.scenarios(),
      &(&1["rendered"] == true and String.starts_with?(&1["id"], prefix))
    )
  end

  defp assert_retained_verdict(html, scenario) do
    id = scenario["variation_id"]
    last_event = scenario["projection"]["delivery"]["last_event_type"]
    expected = Map.fetch!(@retained_verdict_classes, last_event)

    classes =
      html
      |> Floki.parse_document!()
      |> Floki.find("[data-verdict-class]")
      |> Floki.attribute("data-verdict-class")

    assert {id, classes} == {id, [expected]}
    refute html =~ Copy.undetermined_sentence(), "#{id}: verdict is undetermined"
  end

  # Visible text of the full verdict block, whitespace collapsed.
  defp verdict_block_text(html) do
    [verdict] = html |> Floki.parse_document!() |> Floki.find("#delivery-detail-verdict")
    squish(verdict)
  end

  # Visible text of the Quick view verdict, whitespace collapsed.
  defp quick_verdict_text(html) do
    [verdict] = html |> Floki.parse_document!() |> Floki.find("#delivery-quick-verdict")
    squish(verdict)
  end

  defp flow_document(id) do
    html = render_component(&PasswordResetScenarios.screen/1, PasswordResetScenarios.flow(id))
    Floki.parse_document!(html)
  end

  # One expectation per flow state: an id without a clause fails the iteration.
  defp assert_flow_state(:search_results, document) do
    recipient = "priya.raman@northstar.example"

    assert [input] = Floki.find(document, ~s(input[name="filters[search]"]))
    assert Floki.attribute(input, "value") == [recipient]
    assert Floki.attribute(input, "data-committed") == [recipient]
    assert [control_id] = Floki.attribute(input, "id")
    assert document |> Floki.find(~s(label[for="#{control_id}"])) |> squish() == "Email address"

    assert [line] = Floki.find(document, "#delivery-summary-attention > p")
    assert squish(line) == "1 email needs attention"

    assert [row] = Floki.find(document, "tr[data-testid=operator-delivery-row]")
    assert squish(row) =~ recipient
    assert squish(row) =~ "Failed"
  end

  defp assert_flow_state(:quick_view_failed, document) do
    assert [line] = Floki.find(document, "[data-testid=delivery-verdict-line]")
    assert Floki.attribute(line, "data-verdict-class") == ["failed"]
    assert cause_texts(document) == ["The provider reported: invalid address."]
    assert "Next step" in (line |> Floki.find("h4") |> Enum.map(&squish/1))

    # A selected delivery shows its replay answer, not the "nothing selected" hint.
    assert squish(document) =~
             "Historical rows without exact webhook linkage cannot be replayed safely."
  end

  defp assert_flow_state(:detail_typo_bounce, document) do
    full_verdict(document, "failed")
    assert cause_texts(document) == ["The provider reported: invalid address."]
  end

  defp assert_flow_state(:detail_sent_no_report, document) do
    verdict = full_verdict(document, "sent")

    assert squish(verdict) =~ "Sent is not delivered"
    assert "Next step" in (verdict |> Floki.find("h4") |> Enum.map(&squish/1))
  end

  defp assert_flow_state(:detail_nil_reason_bounce, document) do
    full_verdict(document, "failed")
    assert cause_texts(document) == [Copy.fallback_reason()]
  end

  defp full_verdict(document, class) do
    assert [verdict] = Floki.find(document, "[data-testid=delivery-verdict]")
    assert Floki.attribute(verdict, "data-verdict-class") == [class]
    verdict
  end

  defp cause_texts(document) do
    document |> Floki.find("[data-testid=delivery-verdict-cause]") |> Enum.map(&squish/1)
  end

  defp squish(nodes), do: nodes |> Floki.text(sep: " ") |> String.split() |> Enum.join(" ")

  defp manifest_path,
    do: Path.expand("../../../reference/persona_spec/quick_view_scenarios.json", __DIR__)

  defp authoring_scenarios,
    do:
      Enum.filter(
        QuickViewScenarios.scenarios(),
        &String.starts_with?(&1["id"], "preview-authoring-")
      )

  defp preview_authoring_form(id) do
    scenario = QuickViewScenarios.preview_authoring(id)

    render_component(&AssignsForm.assigns_form/1,
      scenario_assigns: scenario.form.scenario_assigns,
      draft_assigns: scenario.form.draft_assigns,
      field_errors: scenario.form.field_errors
    )
  end

  defp preview_authoring_menu(id) do
    scenario = QuickViewScenarios.preview_authoring(id)

    render_component(&Sidebar.menu/1,
      mailables: scenario.menu.mailables,
      current_mailable: scenario.menu.current_mailable,
      current_scenario: scenario.menu.current_scenario,
      device_width: scenario.menu.device_width,
      mount_path: scenario.menu.mount_path,
      open: scenario.menu.open
    )
  end

  # One {visible label with type badge, control kind} per field, so the same
  # fact is compared whether it came from a story render or the live route.
  defp field_summary(nodes) do
    nodes
    |> Floki.find("div.form-control")
    |> Enum.map(fn control ->
      label =
        control |> Floki.find(".label-text") |> Floki.text() |> String.split() |> Enum.join(" ")

      kind =
        if Floki.find(control, "[data-readonly-display]") != [] do
          "readonly"
        else
          control |> Floki.find("input[id^='assigns-']") |> Floki.attribute("type") |> hd()
        end

      {label, kind}
    end)
    |> Enum.sort()
  end

  defp account_scope_html(s) do
    assigns = %{s: s}

    rendered_to_string(~H"""
    <SurfaceNav.nav
      active={@s.active}
      scope={:account}
      layout={@s.layout}
      preview_path={@s.preview_path}
      overview_path={@s.overview_path}
      deliveries_path={@s.deliveries_path}
      inbound_path={@s.inbound_path}
      inbound_available?={@s.inbound_available?}
    >
      <:scope_header>
        <Shell.account_context
          layout={@s.layout}
          selected_tenant_id={@s.selected_tenant_id}
          tenant_options={@s.tenant_options}
          tenant_state={@s.tenant_state}
          account_labels={@s.account_labels}
          page_uri={@s.page_uri}
        />
      </:scope_header>
    </SurfaceNav.nav>
    """)
  end

  defp preview_chrome_html(s) do
    assigns = %{s: s}

    rendered_to_string(~H"""
    <SurfaceNav.nav
      active={@s.active}
      scope={:preview}
      layout={@s.layout}
      preview_path={@s.preview_path}
      overview_path={@s.overview_path}
      deliveries_path={@s.deliveries_path}
      inbound_path={@s.inbound_path}
      inbound_available?={@s.inbound_available?}
      return_href={@s.return_href}
      return_label={@s.return_label}
    />
    """)
  end

  defp story_path(name),
    do: Path.expand("../../../reference/demo_app/storybook/#{name}", __DIR__)

  defp render_scenario(id) do
    scenario = QuickViewScenarios.inbound_evidence(id)

    %{
      header:
        render_component(&InboundDetailHeader.detail_header/1,
          detail: scenario.detail,
          account_labels: scenario.account_labels
        ),
      card:
        render_component(&EvidenceCard.evidence_card/1,
          evidence: scenario.evidence,
          reveal_state: scenario.reveal_state,
          received_at: scenario.received_at
        )
    }
  end

  defp scenario_header_text(id),
    do: id |> render_scenario() |> Map.fetch!(:header) |> rendered_text()

  defp count(text, needle), do: length(String.split(text, needle)) - 1

  # The value of one fact in the evidence card's <dl>, whitespace-collapsed.
  defp fact(card_html, label) do
    [_, value] =
      Regex.run(
        ~r/<dt[^>]*>\s*#{Regex.escape(label)}\s*<\/dt>\s*<dd[^>]*>(.*?)<\/dd>/s,
        card_html
      )

    value |> rendered_text() |> String.split() |> Enum.join(" ")
  end

  defp rendered_text(html), do: Regex.replace(~r/<[^>]*>/, html, "")
end
