defmodule MailglassAdmin.Operator.AbsenceScenariosTest do
  @moduledoc """
  The delivery-absence Storybook scenarios: one module feeds every state, the
  states are checked against the core verdict list, and each renders through the
  production components.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Mailglass.Operator.DeliveryAbsence
  alias MailglassAdmin.Operator.HealthOverview
  alias MailglassDemo.AbsenceScenarios

  @repo_root Path.expand("../../../..", __DIR__)
  @story_path Path.join(
                @repo_root,
                "reference/demo_app/storybook/areas/delivery_absence.story.exs"
              )
  @health_story_path Path.join(
                       @repo_root,
                       "reference/demo_app/storybook/areas/health_overview.story.exs"
                     )
  @index_path Path.join(@repo_root, "reference/demo_app/storybook/areas/_areas.index.exs")
  @scenario_path Path.join(@repo_root, "reference/persona_spec/absence_scenarios.ex")
  @manifest_path Path.join(@repo_root, "reference/persona_spec/quick_view_scenarios.json")

  @card_ids AbsenceScenarios.verdict_ids() ++ [:loading]
  @whole_screen_ids [:whole_screen_unconfirmable, :whole_screen_stalled_long_unicode]

  defp parse(html), do: Floki.parse_fragment!(html)

  defp text(html, selector),
    do: html |> parse() |> Floki.find(selector) |> Floki.text() |> String.trim()

  defp render_card(id),
    do: render_component(&HealthOverview.absence_card/1, AbsenceScenarios.card_assigns(id))

  defp render_overview(assigns), do: render_component(&HealthOverview.overview/1, assigns)

  # The Health story's northstar assigns with a chosen absence value.
  defp northstar_overview(absence) do
    :northstar_normal
    |> MailglassDemo.QuickViewScenarios.health_overview()
    |> MailglassDemo.QuickViewScenarios.component_assigns()
    |> Map.merge(%{absence: absence, absence_queued: %{count: 0, lookback_hours: 720}})
  end

  describe "the scenario set" do
    test "verdict ids equal the core verdict list, so a new verdict needs a state" do
      assert Enum.sort(AbsenceScenarios.verdict_ids()) == Enum.sort(DeliveryAbsence.verdicts())
    end

    test "ids are the verdicts, the loading state, then the two whole screens, without repeats" do
      ids = AbsenceScenarios.ids()

      assert ids ==
               AbsenceScenarios.verdict_ids() ++
                 [:loading, :whole_screen_unconfirmable, :whole_screen_stalled_long_unicode]

      assert ids == Enum.uniq(ids)
    end

    test "every verdict has a reason known to the core reason table" do
      for id <- AbsenceScenarios.verdict_ids() do
        %{absence: %{verdict: verdict, reason: reason}} = AbsenceScenarios.scenario(id)
        assert verdict == id
        assert reason in Map.fetch!(DeliveryAbsence.verdict_reasons(), verdict)
      end
    end

    test "unknown ids raise" do
      assert_raise ArgumentError, fn -> AbsenceScenarios.scenario(:nope) end
    end

    test "loading carries no result, so no state defaults to a flowing verdict" do
      assert %{absence: nil} = AbsenceScenarios.scenario(:loading)

      flowing =
        for id <- AbsenceScenarios.ids(),
            match?(%{verdict: :confirmed_flowing}, AbsenceScenarios.scenario(id).absence),
            do: id

      assert flowing == [:confirmed_flowing]
    end

    test "the module carries the sibling boundary guard" do
      source = File.read!(@scenario_path)
      assert source =~ "if Code.ensure_loaded?(Boundary) do"
      assert source =~ "use Boundary, top_level?: true, check: [in: false, out: false]"
    end

    test "demo data uses reserved domains only" do
      source = File.read!(@scenario_path)
      domains = Regex.scan(~r/[A-Za-z0-9._-]+@([A-Za-z0-9.-]+)/, source, capture: :all_but_first)
      assert Enum.all?(List.flatten(domains), &String.ends_with?(&1, "example.com"))
    end
  end

  describe "the tracer" do
    test "the unconfirmable card renders its heading, verdict and drill-in link" do
      html = render_card(:unconfirmable)

      assert text(html, "h2") == "Can't tell if emails are arriving"
      assert html =~ ~s(data-absence-verdict="unconfirmable")

      assert text(html, "[data-testid='operator-health-absence-link-awaiting-report']") ==
               "View emails with no delivery report"
    end
  end

  describe "every state renders through the production components" do
    test "the seven verdicts show their word heading and verdict marker" do
      for id <- AbsenceScenarios.verdict_ids() do
        html = render_card(id)
        assert html =~ ~s(data-absence-verdict="#{id}"), "verdict marker missing for #{id}"
        assert text(html, "h2") != "", "heading missing for #{id}"
      end
    end

    test "loading is a busy card that is not an all-clear" do
      html = render_card(:loading)
      assert text(html, "h2") == "Checking delivery reports"
      assert html =~ ~s(aria-busy="true")
      refute html =~ "No issues found"
    end

    test "only the flowing verdict earns the all-clear through the overview" do
      cleared =
        for id <- @card_ids,
            render_overview(northstar_overview(AbsenceScenarios.scenario(id).absence)) =~
              "No issues found",
            do: id

      assert cleared == [:confirmed_flowing]
    end

    test "the card states never show the all-clear on their own" do
      for id <- @card_ids, do: refute(render_card(id) =~ "No issues found")
    end

    test "the quiet state shows its queued sentence and link next to the verdict" do
      html = render_card(:quiet)
      assert html =~ "3 emails are still queued and were not handed to your provider."

      assert text(html, "[data-testid='operator-health-absence-link-queued']") ==
               "View queued emails"

      refute html =~ "operator-health-absence-link-awaiting-report"
    end

    test "states with no listable emails offer no link" do
      for id <- [:confirmed_flowing, :silent, :insufficient_data, :unavailable, :loading] do
        refute render_card(id) =~ "<a ", "unexpected link for #{id}"
      end
    end

    test "the unconfirmable whole screen replaces the all-clear and lists no issues" do
      html = render_overview(AbsenceScenarios.overview_assigns(:whole_screen_unconfirmable))

      assert text(html, "[data-testid='operator-health-absence'] h2") ==
               "Can't tell if emails are arriving"

      status = text(html, "[data-testid='operator-health-status']")
      assert status =~ "No failed emails recorded"
      refute html =~ "No issues found"
      assert AbsenceScenarios.overview_assigns(:whole_screen_unconfirmable).issues == []
    end

    test "the stalled whole screen keeps the card above all eight issue labels" do
      assigns = AbsenceScenarios.overview_assigns(:whole_screen_stalled_long_unicode)
      html = render_overview(assigns)

      assert length(assigns.issues) == 8
      assert html =~ ~s(data-absence-verdict="stalled")
      status = text(html, "[data-testid='operator-health-status']")
      for issue <- assigns.issues, do: assert(status =~ issue.label)

      {card_at, _} = :binary.match(html, "operator-health-absence")
      {status_at, _} = :binary.match(html, "operator-health-status")
      assert card_at < status_at
    end

    test "mode mismatches raise instead of rendering the wrong component" do
      assert_raise ArgumentError, fn ->
        AbsenceScenarios.card_assigns(:whole_screen_unconfirmable)
      end

      assert_raise ArgumentError, fn -> AbsenceScenarios.overview_assigns(:stalled) end
    end
  end

  describe "mobile first, structurally" do
    test "no state has an inline fixed width, the card can shrink and every link is 44px high" do
      htmls =
        Enum.map(@card_ids, &render_card/1) ++
          Enum.map(@whole_screen_ids, &render_overview(AbsenceScenarios.overview_assigns(&1)))

      for html <- htmls do
        refute html =~ ~r/style="[^"]*width\s*:/

        assert [section | _] =
                 html |> parse() |> Floki.find("[data-testid='operator-health-absence']")

        assert section |> Floki.attribute("class") |> hd() =~ "min-w-0"

        for link <- html |> parse() |> Floki.find("[data-testid^='operator-health-absence-link']") do
          assert link |> Floki.attribute("class") |> hd() =~ "min-h-11"
        end
      end
    end
  end

  describe "the story files" do
    test "the story parses, is an iframe, is generated from the scenario ids and frames 375px" do
      source = File.read!(@story_path)
      assert {:defmodule, _, _} = Code.string_to_quoted!(source)

      assert source =~ "def container, do: :iframe"
      assert source =~ "AbsenceScenarios.ids()"
      assert source =~ "max-width: 375px"

      for id <- AbsenceScenarios.verdict_ids() ++ [:loading] do
        refute source =~ ":#{id}", "story must not list :#{id} itself"
      end
    end

    test "test hooks sit on the frame and never inside the attributes" do
      source = File.read!(@story_path)
      assert source =~ ~s|data-testid="delivery-absence-story"|
      assert source =~ "data-scenario-id"
      assert source =~ "data-state"
      refute source =~ ~r/attributes:[^\n]*testid/
    end

    test "the Areas index lists the story before delivery investigation" do
      source = File.read!(@index_path)
      assert {:defmodule, _, _} = Code.string_to_quoted!(source)
      assert source =~ ~s|def entry("delivery_absence"), do: [name: "Delivery reports"]|

      assert :binary.match(source, ~s|entry("delivery_absence")|) <
               :binary.match(source, ~s|entry("delivery_investigation")|)
    end

    test "the Health story passes the absence assigns to the production overview" do
      source = File.read!(@health_story_path)
      assert {:defmodule, _, _} = Code.string_to_quoted!(source)
      assert source =~ "absence={@absence}"
      assert source =~ "absence_queued={@absence_queued}"
    end

    test "only the northstar Health scenario can render the all-clear" do
      cleared =
        for id <- [
              :northstar_normal,
              :helios_empty,
              :stale,
              :unavailable,
              :fjordline_long_unicode
            ],
            assigns =
              id
              |> MailglassDemo.QuickViewScenarios.health_overview()
              |> MailglassDemo.QuickViewScenarios.component_assigns(),
            render_overview(assigns) =~ "No issues found",
            do: id

      assert cleared == [:northstar_normal]
    end
  end

  describe "pinned inventories" do
    test "the scenario manifest keeps its retained Health, Account and Preview chrome ids and has no absence id" do
      ids =
        @manifest_path
        |> File.read!()
        |> Jason.decode!()
        |> Map.fetch!("scenarios")
        |> Enum.map(& &1["id"])

      retained =
        Enum.filter(
          ids,
          &String.starts_with?(&1, ["health-overview-", "account-scope-", "preview-chrome-"])
        )

      assert length(retained) == 11
      refute Enum.any?(ids, &String.contains?(&1, "delivery-absence"))
    end
  end
end
