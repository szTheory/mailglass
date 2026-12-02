defmodule MailglassAdmin.DeliveryOutcomeExplanationTest do
  @moduledoc """
  The explanation behind each Activity row's Outcome cell.

  Two layers. The wording table pins one exact sentence set per combination an operator
  can meet. The matrix walks every status, every latest event and every combination of the
  lifecycle fields the projection carries, and holds the claims a sentence may make: it
  names the badge word, it explains the "Latest: ..." line when one is shown, it states no
  recorded reason, it never speaks of a later send, and it claims a bounce, a rejection, a
  failed handoff, an accepted email or a complaint only when the row establishes it.

  Lane: required (`mix verify.support_contract.admin`).
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Mailglass.Events.Event
  alias Mailglass.Outbound.Delivery
  alias MailglassAdmin.{Components, Copy, StatusMap}
  alias MailglassAdmin.Operator.DeliveriesList

  @at ~U[2026-11-15 12:00:00Z]
  @statuses Ecto.Enum.values(Delivery, :status)
  @latest_events [nil | Delivery.__event_types__()]
  @flags [:bounced_at, :delivered_at, :complained_at, :suppressed_at]

  @next "Select the row to see what was recorded and what to do next."
  @rule "Open and click reports are not delivery reports."

  @sent "Sent: handed to the provider, with no delivery report recorded. Sent is not delivered."
  @delivered "Delivered: the receiving server accepted this email. This does not confirm it reached the inbox or was read."
  @delayed "Delayed: the provider reported a temporary delivery delay. Delivery has not been confirmed."
  @not_sent "Not sent: sending to this recipient was blocked by a suppression rule."
  @bounced "Failed: it bounced. The provider reported it couldn't deliver this email."
  @rejected "Failed: it was rejected. The provider rejected this email."
  @send_failed "Failed: sending failed before a successful handoff to the provider."
  @provider_failed "Failed: the provider reported a failure. The email did not get through."
  @unspecified "Failed: the email did not get through. Sending failed, or the provider reported a failure."
  @queued "Queued: not handed to the provider yet. Queued is not sent, and sent is not delivered."

  @complaint "The provider reported a spam complaint for this email."
  @opened "The provider recorded an open. " <> @rule
  @clicked "The provider recorded a link click. " <> @rule

  # {name, row fields over a bare sent row, sentences before the closing one}
  @wording [
    {"queued", %{status: :queued, last_event_type: :queued}, [@queued]},
    {"queued with no event", %{status: :queued, last_event_type: nil}, [@queued]},
    {"sent, dispatched", %{last_event_type: :dispatched}, [@sent]},
    {"sent, sent", %{last_event_type: :sent}, [@sent]},
    {"sent, opened", %{last_event_type: :opened}, [@sent, @opened]},
    {"sent, clicked", %{last_event_type: :clicked}, [@sent, @clicked]},
    {"sent, complained", %{last_event_type: :complained, complained_at: @at, terminal: true},
     [@sent, @complaint]},
    {"sent, complaint then open", %{last_event_type: :opened, complained_at: @at, terminal: true},
     [@sent, @complaint, @opened]},
    {"sent, unsubscribed", %{last_event_type: :unsubscribed},
     [@sent, "The provider recorded an unsubscribe for this recipient."]},
    {"sent, auto reply", %{last_event_type: :autoresponded},
     [
       @sent,
       "The provider reported an automatic reply, such as an out-of-office response. This does not confirm that a person read the email."
     ]},
    {"sent, unknown", %{last_event_type: :unknown},
     [@sent, "The latest event is one mailglass does not recognise."]},
    {"sent, subscribed", %{last_event_type: :subscribed},
     [@sent, "The latest recorded event is a subscribe."]},
    {"sent, latest queued", %{last_event_type: :queued},
     [@sent, "The latest recorded event is Queued."]},
    {"delivered", %{last_event_type: :delivered, delivered_at: @at, terminal: true},
     [@delivered]},
    {"delivered, opened", %{last_event_type: :opened, delivered_at: @at, terminal: true},
     [@delivered, @opened]},
    {"delivered, clicked", %{last_event_type: :clicked, delivered_at: @at, terminal: true},
     [@delivered, @clicked]},
    {"delivered, complained",
     %{last_event_type: :complained, delivered_at: @at, complained_at: @at, terminal: true},
     [@delivered, @complaint]},
    {"delivered, deferred", %{last_event_type: :deferred, delivered_at: @at, terminal: true},
     [@delivered, "The latest report is a temporary delivery delay."]},
    {"delivered, dispatched stamped later",
     %{last_event_type: :dispatched, delivered_at: @at, terminal: true},
     [@delivered, "The latest recorded event is the handoff to the provider."]},
    {"delayed", %{last_event_type: :deferred}, [@delayed]},
    {"delayed after a complaint", %{last_event_type: :deferred, complained_at: @at},
     [@delayed, @complaint]},
    {"failed, bounced", %{last_event_type: :bounced, bounced_at: @at, terminal: true},
     [@bounced]},
    {"failed, bounce then open", %{last_event_type: :opened, bounced_at: @at, terminal: true},
     [@bounced, @opened]},
    {"failed, bounce then delivery report",
     %{last_event_type: :delivered, bounced_at: @at, delivered_at: @at, terminal: true},
     [@bounced, "A delivery was reported too, but the recorded bounce keeps this email Failed."]},
    {"failed, bounce then complaint",
     %{last_event_type: :complained, bounced_at: @at, complained_at: @at, terminal: true},
     [@bounced, @complaint]},
    {"failed, bounce then bare failure",
     %{last_event_type: :failed, bounced_at: @at, terminal: true}, [@bounced]},
    {"failed, rejected", %{last_event_type: :rejected, terminal: true}, [@rejected]},
    {"failed, send-time", %{status: :failed, last_event_type: :failed, terminal: true},
     [@send_failed]},
    {"failed, reported by the provider", %{last_event_type: :failed, terminal: true},
     [@provider_failed]},
    {"failed, terminal report then open", %{last_event_type: :opened, terminal: true},
     [@unspecified, @opened]},
    {"not sent", %{status: :suppressed, last_event_type: :suppressed, suppressed_at: @at},
     [@not_sent]},
    {"not sent, then open", %{last_event_type: :opened, suppressed_at: @at}, [@not_sent, @opened]}
  ]

  # How the explanation speaks about the event named on the "Latest: ..." line.
  @latest_markers %{
    queued: ~r/\bQueued\b/,
    dispatched: ~r/handed to the provider|handoff to the provider/,
    sent: ~r/handed to the provider|handoff to the provider/,
    rejected: ~r/it was rejected/,
    failed: ~r/fail/i,
    bounced: ~r/it bounced/,
    deferred: ~r/delay/,
    delivered: ~r/A delivery was reported/,
    autoresponded: ~r/automatic reply/,
    opened: ~r/recorded an open/,
    clicked: ~r/recorded a link click/,
    complained: ~r/spam complaint/,
    unsubscribed: ~r/unsubscribe/,
    subscribed: ~r/subscribe/,
    unknown: ~r/does not recognise|event is Unknown/,
    suppressed: ~r/suppression rule/
  }

  # A claim about a later send, in any form. The autoresponder sentence is the provider's
  # own "automatic reply" and says nothing about delivery.
  @later_send ~r/\bwill\b|\bretr(y|ies|ied|ying)\b|try(ing)? again|next try|automatically/i

  defp row(fields) do
    Map.merge(
      %{
        id: "row-1",
        tenant_id: "t1",
        recipient: "someone@example.com",
        provider: "postmark",
        provider_message_id: "pm-1",
        status: :sent,
        last_event_type: :dispatched,
        last_event_at: @at,
        delivery_confirmed: false,
        delivered_at: nil,
        bounced_at: nil,
        terminal: false,
        complained_at: nil,
        suppressed_at: nil
      },
      Map.new(fields)
    )
  end

  defp every_row do
    flag_sets =
      Enum.reduce(@flags, [%{}], fn flag, sets ->
        for set <- sets, value <- [nil, @at], do: Map.put(set, flag, value)
      end)

    for status <- @statuses,
        latest <- @latest_events,
        flags <- flag_sets,
        terminal <- [false, true] do
      flags
      |> Map.merge(%{status: status, last_event_type: latest, terminal: terminal})
      |> Map.put(:delivery_confirmed, flags.delivered_at != nil)
      |> row()
    end
  end

  describe "the wording, one combination at a time" do
    for {name, fields, sentences} <- @wording do
      test name do
        expected = Enum.join(unquote(sentences) ++ [@next], " ")

        assert Copy.outcome_explanation(row(unquote(Macro.escape(fields)))) == expected
      end
    end

    test "a row from a core without the lifecycle fields says why it has no class" do
      old = %{status: :sent, last_event_type: :bounced}

      assert Copy.outcome_explanation(old) ==
               "Unknown: status cannot be fully determined with this mailglass version. " <>
                 "The latest recorded event is Bounced. Select the row to see what was recorded."

      assert Copy.outcome_explanation(%{old | last_event_type: nil}) ==
               "Unknown: status cannot be fully determined with this mailglass version. " <>
                 "Select the row to see what was recorded."
    end

    test "the table reaches every delivery class and every latest event" do
      rows = Enum.map(@wording, fn {_name, fields, _sentences} -> row(fields) end)

      assert rows |> Enum.map(&StatusMap.delivery_class/1) |> Enum.uniq() |> Enum.sort() ==
               Enum.sort(StatusMap.classes() -- [:not_a_delivery_status])

      assert rows |> Enum.map(& &1.last_event_type) |> Enum.uniq() |> Enum.sort() ==
               Enum.sort(@latest_events)
    end
  end

  describe "every status, latest event and lifecycle combination" do
    test "the matrix is the whole product, and every latest event has a marker" do
      assert length(every_row()) == length(@statuses) * length(@latest_events) * 32
      assert Enum.sort(Map.keys(@latest_markers)) == Enum.sort(Delivery.__event_types__())
    end

    test "names the badge word first and ends by pointing at the row" do
      for row <- every_row() do
        text = Copy.outcome_explanation(row)

        assert String.starts_with?(text, Copy.delivery_class_word(row) <> ": "), inspect(row)
        assert String.ends_with?(text, " " <> @next), inspect(row)
        refute text =~ "  ", text
        assert String.length(text) <= 360, "#{String.length(text)}: #{text}"
      end
    end

    test "explains the latest event whenever the row shows a Latest line" do
      shown = Enum.filter(every_row(), &Components.latest_event_differs?/1)
      assert length(shown) > 1000

      for row <- shown do
        text = Copy.outcome_explanation(row)

        assert text =~ Map.fetch!(@latest_markers, row.last_event_type),
               "#{inspect(row)}\n#{text}"
      end
    end

    test "claims only what the row establishes" do
      for row <- every_row() do
        text = Copy.outcome_explanation(row)
        class = StatusMap.delivery_class(row)
        context = "#{inspect(row)}\n#{text}"

        if text =~ "it bounced",
          do: assert(row.last_event_type == :bounced or row.bounced_at, context)

        if text =~ "it was rejected", do: assert(row.last_event_type == :rejected, context)

        if text =~ "sending failed before",
          do: assert(row.status == :failed and row.bounced_at == nil, context)

        if text =~ "accepted this email", do: assert(class == :delivered, context)

        if class == :sent, do: assert(text =~ ~r/ent is not delivered/, context)

        assert text =~ "spam complaint" ==
                 (row.last_event_type == :complained or row.complained_at != nil),
               context
      end
    end

    test "states no recorded reason and makes no claim about a later send" do
      reasons =
        Enum.map(Event.__reject_reasons__(), &Copy.cause_sentence({:reject_reason, &1})) ++
          [Copy.fallback_reason()]

      for row <- every_row() do
        text = Copy.outcome_explanation(row)

        refute text =~ @later_send, text
        refute text =~ "Reason:", text
        for reason <- reasons, do: refute(text =~ reason, text)
        refute text =~ ~r/\bmessages?\b/i, text
      end
    end

    test "a row without the lifecycle fields is total too" do
      for status <- @statuses, latest <- @latest_events do
        text = Copy.outcome_explanation(%{status: status, last_event_type: latest})

        assert String.starts_with?(text, "Unknown: "), text
        assert String.ends_with?(text, "Select the row to see what was recorded."), text
        refute text =~ @later_send, text
      end
    end

    test "the later-send detector has teeth" do
      for planted <- [
            "The provider will retry.",
            "It is retried tonight.",
            "We try again soon.",
            "Next try at 2 PM.",
            "It resends automatically."
          ] do
        assert planted =~ @later_send, planted
      end
    end
  end

  describe "the Activity list" do
    setup do
      rows = [
        row(%{id: "bounced", last_event_type: :bounced, bounced_at: @at, terminal: true}),
        row(%{id: "quiet", last_event_type: :delivered, delivered_at: @at, terminal: true})
      ]

      html =
        render_component(&DeliveriesList.deliveries_list/1,
          deliveries: rows,
          page_meta: %{total_count: 2, total_pages: 1, has_previous?: false, has_next?: false}
        )

      %{rows: rows, document: Floki.parse_document!(html)}
    end

    test "one trigger per cell in both layouts, covering the badge and the Latest line", %{
      rows: rows,
      document: document
    } do
      for row <- rows, surface <- ["desktop", "mobile"] do
        id = "delivery-outcome-#{surface}-#{row.id}"

        assert [trigger] = Floki.find(document, "button##{id}-trigger")
        assert Floki.attribute(trigger, "type") == ["button"]
        assert Floki.attribute(trigger, "aria-describedby") == [id]
        assert [_badge] = Floki.find(trigger, ".badge")

        assert [tooltip] = Floki.find(document, "##{id}-tooltip[role=tooltip]")
        assert squish(tooltip) == Copy.outcome_explanation(row)
        assert squish(Floki.find(document, "span##{id}")) == Copy.outcome_explanation(row)
      end

      for surface <- ["desktop", "mobile"] do
        bounced = Floki.find(document, "#delivery-outcome-#{surface}-bounced-trigger")
        assert squish(bounced) == "Failed Latest: Bounced"
        assert Floki.attribute(bounced, "aria-label") == ["Failed. Latest: Bounced"]

        quiet = Floki.find(document, "#delivery-outcome-#{surface}-quiet-trigger")
        assert squish(quiet) == "Delivered"
        assert Floki.attribute(quiet, "aria-label") == ["Delivered"]
      end

      assert length(Floki.find(document, "[data-testid=operator-delivery-outcome]")) == 4

      # Only the table cells sit inside a selectable row, so only they pass a mouse click on.
      assert length(Floki.find(document, "td > [data-help-in-row]")) == 2
      assert length(Floki.find(document, "[data-help-in-row]")) == 2
    end

    test "no control sits inside another control, and the row still selects", %{
      document: document
    } do
      assert Floki.find(document, "button button, button a, a button, a a") == []

      assert length(Floki.find(document, "tr[phx-click=select_delivery]")) == 2
      assert length(Floki.find(document, "button[phx-click=select_delivery]")) == 4

      # The help trigger never selects: its own binding is the toggle.
      for trigger <- Floki.find(document, "[data-testid=operator-delivery-outcome] button") do
        assert [command] = Floki.attribute(trigger, "phx-click")
        refute command =~ "select_delivery"
      end
    end

    test "a second list on the page keeps its ids apart" do
      html =
        render_component(&DeliveriesList.deliveries_list/1,
          id_prefix: "second",
          deliveries: [row(%{id: "a"})],
          page_meta: %{total_count: 1, total_pages: 1, has_previous?: false, has_next?: false}
        )

      assert html =~ ~s(id="second-delivery-outcome-desktop-a-trigger")
      assert html =~ ~s(id="second-delivery-outcome-mobile-a-trigger")
    end
  end

  describe "the event help that Full detail and the timeline read" do
    test "no sentence sends the reader to a reason that may not be there" do
      for event <- Delivery.__event_types__() do
        text = Components.outcome_description(:delivery, event)

        assert text == Copy.event_description(event)
        refute text =~ "Full detail shows", text
        refute text =~ "when the provider sent one", text
      end

      assert Copy.event_description(:bounced) ==
               "The provider reported that this email could not be delivered."
    end
  end

  defp squish(nodes),
    do: nodes |> Floki.text(sep: " ") |> String.replace(~r/\s+/, " ") |> String.trim()
end
