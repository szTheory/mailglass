defmodule Mailglass.DeliveryAbsenceAlertingGuideTest do
  use ExUnit.Case, async: true

  alias Mailglass.Operator.DeliveryAbsence

  @guide_path "guides/delivery-absence-alerting.md"
  @guide_file "delivery-absence-alerting.md"

  @headings [
    "# Delivery absence alerting",
    "## What mailglass does and does not do",
    "## Exit codes",
    "## Recipe 1: exit code from cron or CI",
    "## Recipe 2: a scheduled job that calls verdict/2",
    "## Recipe 3: a telemetry handler that routes to your pager",
    "## Reading each verdict",
    "## What this guide does not promise"
  ]

  @sentence_alert "mailglass sends no alert itself"
  @sentence_notifier "mailglass ships no notifier, scheduler or alert sender"

  # ------------------------------------------------------------------
  # Pure checker: returns a list of violations for a guide string.
  # ------------------------------------------------------------------

  defp check(guide, exit_codes, verdicts, extras, groups) do
    heading_violations(guide) ++
      sentence_violations(guide) ++
      table_violations(guide, exit_codes, verdicts) ++
      block_violations(guide) ++
      id_violations(guide) ++
      healthy_violations(guide) ++
      registration_violations(extras, groups)
  end

  defp heading_violations(guide) do
    found = headings(guide)

    for h <- @headings, Enum.count(found, &(&1 == h)) != 1, do: {:heading, h}
  end

  defp headings(guide) do
    guide
    |> String.replace(~r/```.*?```/s, "")
    |> String.split("\n")
    |> Enum.filter(&String.match?(&1, ~r/^(#|##) /))
  end

  defp sentence_violations(guide) do
    for s <- [@sentence_alert, @sentence_notifier],
        not String.contains?(guide, s),
        do: {:sentence, s}
  end

  defp exit_section(guide) do
    case String.split(guide, "\n## Exit codes\n", parts: 2) do
      [_, rest] -> rest |> String.split("\n## ", parts: 2) |> hd()
      _ -> ""
    end
  end

  defp table_rows(section) do
    for line <- String.split(section, "\n"),
        [_, verdict, code] <- [Regex.run(~r/^\| `:(\w+)` \| (\d+) \|/, line)],
        do: {String.to_atom(verdict), String.to_integer(code)}
  end

  defp table_violations(guide, exit_codes, verdicts) do
    section = exit_section(guide)
    rows = table_rows(section)
    row_verdicts = Enum.map(rows, &elem(&1, 0))

    missing = for v <- verdicts, v not in row_verdicts, do: {:missing_row, v}
    extra = for v <- row_verdicts, v not in verdicts, do: {:extra_row, v}
    dupes = for {v, n} <- Enum.frequencies(row_verdicts), n > 1, do: {:duplicate_row, v}

    wrong =
      for {v, code} <- rows,
          Map.has_key?(exit_codes, v),
          exit_codes[v] != code,
          do: {:wrong_code, v}

    prose =
      for s <- ["Only `:confirmed_flowing` is positive", "`:unavailable` is never 0"],
          not String.contains?(section, s),
          do: {:exit_prose, s}

    missing ++ extra ++ dupes ++ wrong ++ prose
  end

  defp elixir_blocks(guide) do
    Regex.scan(~r/```elixir\n(.*?)```/s, guide, capture: :all_but_first) |> List.flatten()
  end

  defp block_violations(guide) do
    blocks = elixir_blocks(guide)

    parse =
      for b <- blocks, match?({:error, _}, Code.string_to_quoted(b)), do: {:unparsable_block, b}

    needs =
      for {needle, kind} <- [
            {"mix mailglass.absence", :recipe1},
            {"--format json", :recipe1},
            {"Mailglass.Operator.DeliveryAbsence", :recipe2},
            {"DeliveryAbsence.verdict(", :recipe2},
            {"telemetry: true", :recipe2},
            {"[:mailglass, :delivery, :absence, :stop]", :recipe3},
            {"&MyApp.Absence.handle/4", :recipe3}
          ],
          not String.contains?(guide, needle),
          do: {:recipe_missing, kind, needle}

    parse ++ needs
  end

  defp id_violations(guide) do
    for {name, re} <- [
          {:decision, ~r/\bD-\d{2,3}\b/},
          {:lint, ~r/\bLINT-\d{2}\b/},
          {:requirement, ~r/ABSS-/},
          {:phase, ~r/Phase 18\d/}
        ],
        Regex.match?(re, guide),
        do: {:internal_id, name}
  end

  defp healthy_violations(guide) do
    down = String.downcase(guide)

    bad =
      for p <- ["quiet is healthy", "quiet means healthy", "unavailable means healthy"],
          String.contains?(down, p),
          do: {:healthy_claim, p}

    counts =
      if String.contains?(guide, "the counts are 0"), do: [], else: [{:missing, :counts_are_zero}]

    bad ++ counts
  end

  defp registration_violations(extras, groups) do
    for {name, list} <- [extras: extras, groups: groups],
        "guides/#{@guide_file}" not in list,
        do: {:unregistered, name}
  end

  defp real_check(guide \\ File.read!(@guide_path)) do
    docs = Mix.Project.config()[:docs]

    check(
      guide,
      DeliveryAbsence.exit_codes(),
      DeliveryAbsence.verdicts(),
      docs[:extras],
      docs[:groups_for_extras][:Guides]
    )
  end

  describe "guide contract" do
    test "the real guide passes every check" do
      assert real_check() == []
    end

    test "has the H1 and seven H2 headings, each once, in order" do
      guide = File.read!(@guide_path)

      found = headings(guide)

      assert found == @headings
      assert length(found) == 8
    end

    test "states the no-notifier sentences, in the guide and the task moduledoc" do
      guide = File.read!(@guide_path)
      assert guide =~ @sentence_alert
      assert guide =~ @sentence_notifier

      {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} =
        Code.fetch_docs(Mix.Tasks.Mailglass.Absence)

      assert moduledoc =~ @sentence_alert
    end

    test "the exit-code table has seven rows equal to exit_codes/0" do
      rows = "guides/delivery-absence-alerting.md" |> File.read!() |> exit_section() |> table_rows()

      assert Enum.map(rows, &elem(&1, 0)) == DeliveryAbsence.verdicts()
      assert Map.new(rows) == DeliveryAbsence.exit_codes()
      assert length(rows) == 7
    end

    test "every elixir block parses and each recipe names its real surface" do
      guide = File.read!(@guide_path)
      blocks = elixir_blocks(guide)
      assert length(blocks) >= 3

      for b <- blocks, do: assert({:ok, _} = Code.string_to_quoted(b))

      assert guide =~ "mix mailglass.absence"
      assert guide =~ "--format json"
      assert guide =~ "Mailglass.Operator.DeliveryAbsence.verdict("
      assert guide =~ "telemetry: true"
      assert guide =~ "[:mailglass, :delivery, :absence, :stop]"
      assert guide =~ "&MyApp.Absence.handle/4"
    end

    test "carries no internal id and never calls quiet or unavailable healthy" do
      guide = File.read!(@guide_path)
      assert id_violations(guide) == []
      assert healthy_violations(guide) == []
      assert guide =~ "the counts are 0"
    end

    test "is registered in the docs extras and the Guides group" do
      docs = Mix.Project.config()[:docs]
      assert "guides/delivery-absence-alerting.md" in docs[:extras]
      assert "guides/delivery-absence-alerting.md" in docs[:groups_for_extras][:Guides]
    end

    test "teeth: each kind of drift is flagged" do
      guide = File.read!(@guide_path)
      assert real_check(guide) == []

      mutations = [
        {"alert sentence removed", &String.replace(&1, @sentence_alert, "mailglass tells you")},
        {"notifier sentence removed", &String.replace(&1, @sentence_notifier, "x")},
        {"exit code changed",
         &String.replace(&1, "| `:unavailable` | 2 |", "| `:unavailable` | 0 |")},
        {"verdict row dropped", &drop_line(&1, "| `:silent` | 1 |")},
        {"heading removed", &String.replace(&1, "## Reading each verdict\n", "")},
        {"syntax error in block",
         &String.replace(&1, "```elixir\n", "```elixir\n(((\n", global: false)},
        {"internal id added", &(&1 <> "\nSee D-06 for details.\n")},
        {"healthy claim added", &(&1 <> "\nQuiet is healthy.\n")}
      ]

      for {label, mutate} <- mutations do
        mutated = mutate.(guide)
        assert mutated != guide, "mutation did not change the guide: #{label}"
        assert real_check(mutated) != [], "not flagged: #{label}"
      end

      docs = Mix.Project.config()[:docs]

      assert check(
               guide,
               DeliveryAbsence.exit_codes(),
               DeliveryAbsence.verdicts(),
               List.delete(docs[:extras], "guides/delivery-absence-alerting.md"),
               docs[:groups_for_extras][:Guides]
             ) != []
    end
  end

  # ------------------------------------------------------------------
  # Recipe behaviour: the handler recipe is evaluated, not just pinned.
  # ------------------------------------------------------------------

  @stubs """
  defmodule MyApp.Pager do
    def trigger(tenant, verdict), do: send(self(), {:alert, :page, tenant, verdict})
  end

  defmodule MyApp.Tickets do
    def open(tenant, verdict), do: send(self(), {:alert, :ticket, tenant, verdict})
  end

  defmodule MyApp.Alerts do
    def pipeline_problem(tenant), do: send(self(), {:alert, :pipeline, tenant, :unavailable})
  end
  """

  defp handler_block(guide) do
    Enum.find(elixir_blocks(guide), &String.contains?(&1, "defmodule MyApp.Absence"))
  end

  # Compiles stubs and the guide's handler module, calls handle/4 once per
  # verdict and returns %{verdict => alerts received}.
  defp route_all(guide) do
    block = handler_block(guide) || flunk("no handler recipe block")
    modules = compile_quietly(@stubs) ++ compile_quietly(block)

    try do
      for v <- DeliveryAbsence.verdicts(), into: %{} do
        apply(MyApp.Absence, :handle, [
          [:mailglass, :delivery, :absence, :stop],
          %{},
          %{tenant_id: "t1", verdict: v},
          nil
        ])

        {v, drain([])}
      end
    after
      for {mod, _} <- modules do
        :code.purge(mod)
        :code.delete(mod)
      end
    end
  end

  defp drain(acc) do
    receive do
      {:alert, kind, _t, _v} -> drain([kind | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  defp recipe1_violations(guide) do
    [_, rest] = String.split(guide, "\n## Recipe 1:", parts: 2)
    [recipe | _] = String.split(rest, "\n## Recipe 2:", parts: 2)
    parse_at = with {at, _} <- :binary.match(recipe, "jq -er"), do: at
    {case_at, _} = :binary.match(recipe, ~s(case "$STATUS"))

    for {ok?, label} <- [
          {is_integer(parse_at) and parse_at < case_at, :verdict_parsed_before_case},
          {String.contains?(recipe, "Mix also exits 1"), :exit_one_ambiguity_stated},
          {String.contains?(recipe, "confirm `verdict` is present"), :verdict_presence_required}
        ],
        not ok?,
        do: label
  end

  describe "recipe behaviour" do
    test "every recipe code block parses" do
      blocks = elixir_blocks(File.read!(@guide_path))
      assert length(blocks) >= 4
      for b <- blocks, do: assert({:ok, _} = Code.string_to_quoted(b))
    end

    test "the handler never alerts on :confirmed_flowing or :quiet, and alerts on the rest" do
      result = route_all(File.read!(@guide_path))

      assert result[:confirmed_flowing] == []
      assert result[:quiet] == []
      assert result[:stalled] == [:page]
      assert result[:silent] == [:page]
      assert result[:unconfirmable] == [:ticket]
      assert result[:insufficient_data] == [:ticket]
      assert result[:unavailable] == [:pipeline]
      assert map_size(result) == 7
    end

    test "the handler is attached as a named capture, not an anonymous function" do
      guide = File.read!(@guide_path)
      attach = Enum.find(elixir_blocks(guide), &String.contains?(&1, ":telemetry.attach("))
      assert attach =~ "&MyApp.Absence.handle/4"
      refute attach =~ "fn "
    end

    test "teeth: a catch-all handler that alerts on healthy readings is detected" do
      guide = File.read!(@guide_path)

      mutated =
        String.replace(
          guide,
          "  defp route(_tenant_id, :confirmed_flowing, 0), do: :ok\n",
          "  defp route(t, v, _), do: MyApp.Tickets.open(t, v)\n  defp route(_tenant_id, :confirmed_flowing, 0), do: :ok\n"
        )

      assert mutated != guide
      assert route_all(mutated)[:confirmed_flowing] != []
    end

    test "recipe 1 requires a parsed verdict before treating exit 1 as a stall" do
      guide = File.read!(@guide_path)
      assert recipe1_violations(guide) == []

      for {label, from, to} <- [
            {"parse moved after case", "jq -er", "jq -r"},
            {"ambiguity prose removed", "Mix also exits 1", "Mix exits"},
            {"presence prose removed", "confirm `verdict` is present", "check it"}
          ] do
        mutated = String.replace(guide, from, to)
        assert mutated != guide, label
        assert recipe1_violations(mutated) != [], "not flagged: #{label}"
      end
    end

    test "mix.exs lists the guide exactly once in extras and in the Guides group" do
      docs = Mix.Project.config()[:docs]
      path = "guides/#{@guide_file}"

      assert Enum.count(docs[:extras], &(&1 == path)) == 1
      assert Enum.count(docs[:groups_for_extras][:Guides], &(&1 == path)) == 1
    end
  end

  # ------------------------------------------------------------------
  # Cross-links and the telemetry guide row.
  # ------------------------------------------------------------------

  @event "[:mailglass, :delivery, :absence, :stop]"
  @linking_guides ~w(guides/telemetry.md guides/webhooks.md guides/operator-incident-support.md)

  defp backticked_list(cell) do
    cell
    |> String.replace("`", "")
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> MapSet.new()
  end

  defp telemetry_row(guide) do
    guide
    |> String.split("\n")
    |> Enum.find(&String.contains?(&1, "| `" <> @event <> "`"))
  end

  defp stability_keys(doc, first_column) do
    [_, rest] = String.split(doc, "\n## Absence Telemetry Contract\n", parts: 2)
    [section | _] = String.split(rest, "\n## ", parts: 2)

    for line <- String.split(section, "\n"),
        [_, key] <- [Regex.run(~r/^\| `(\w+)` \|/, line)],
        in_table?(section, line, first_column),
        into: MapSet.new(),
        do: key
  end

  # A key row belongs to the table whose header row starts with first_column.
  defp in_table?(section, line, first_column) do
    section
    |> String.split("\n\n")
    |> Enum.any?(fn block ->
      String.starts_with?(block, "| #{first_column} |") and String.contains?(block, line)
    end)
  end

  # The teeth test deliberately compiles a catch-all-first recipe; capture its
  # diagnostics so `--warnings-as-errors` does not abort an otherwise green run.
  defp compile_quietly(source) do
    {modules, _diagnostics} = Code.with_diagnostics(fn -> Code.compile_string(source) end)
    modules
  end

  defp telemetry_violations(guide, doc) do
    key_violations =
      case telemetry_row(guide) do
        nil ->
          [{:no_row, @event}]

        row ->
          cells = row |> String.split("|") |> Enum.map(&String.trim/1)
          measurements = backticked_list(Enum.at(cells, 3, ""))
          metadata = backticked_list(Enum.at(cells, 4, ""))

          for {name, got, want} <- [
                {:measurements, measurements, stability_keys(doc, "Measurement")},
                {:metadata, metadata, stability_keys(doc, "Metadata")}
              ],
              got != want,
              do: {:key_mismatch, name}
      end

    key_violations ++
      for s <- ["`telemetry: true`", "defaults to off", "the counts are 0", "branch on the verdict"],
          not String.contains?(guide, s),
          do: {:missing_text, s}
  end

  defp link_violations(guides) do
    for {path, text} <- guides,
        not String.contains?(text, "](./#{@guide_file})"),
        do: {:no_link, path}
  end

  defp whitelist_violations(guide) do
    for k <- ["- `verdict`", "- `reason`"], not String.contains?(guide, k), do: {:no_bullet, k}
  end

  describe "cross-links and the telemetry guide" do
    test "telemetry, webhooks and incident guides each link to the guide, which exists" do
      guides = for path <- @linking_guides, do: {path, File.read!(path)}
      assert link_violations(guides) == []
      assert File.exists?("guides/#{@guide_file}")
    end

    test "the telemetry guide row key sets equal the stability tables" do
      guide = File.read!("guides/telemetry.md")
      doc = File.read!("docs/api_stability.md")

      assert telemetry_violations(guide, doc) == []
      assert whitelist_violations(guide) == []
      assert MapSet.size(stability_keys(doc, "Measurement")) == 5
      assert MapSet.size(stability_keys(doc, "Metadata")) == 3
    end

    test "the new webhooks link sits in the telemetry recipes section" do
      webhooks = File.read!("guides/webhooks.md")
      [before_section, section] = String.split(webhooks, "\n## 3. Telemetry recipes\n", parts: 2)

      assert section =~ "](./#{@guide_file})"
      refute before_section =~ "](./#{@guide_file})"

      assert length(String.split(before_section, "### Delivered events must be enabled")) == 2
      [pre, _] = String.split(before_section, "## 2. Multi-tenant patterns")
      assert pre =~ "### Delivered events must be enabled"
    end

    test "teeth: each drift kind is flagged" do
      guide = File.read!("guides/telemetry.md")
      doc = File.read!("docs/api_stability.md")
      assert telemetry_violations(guide, doc) == []

      drops_measurement = String.replace(guide, "`duration, ", "`")

      extra_metadata =
        String.replace(guide, "`tenant_id, verdict, reason`", "`tenant_id, verdict, reason, to`")

      no_opt_in = String.replace(guide, "`telemetry: true`", "an option")

      for {label, mutated} <- [
            {"missing measurement key", drops_measurement},
            {"extra metadata key", extra_metadata},
            {"missing opt-in sentence", no_opt_in}
          ] do
        assert mutated != guide, label
        assert telemetry_violations(mutated, doc) != [], "not flagged: #{label}"
      end

      for path <- @linking_guides do
        text = File.read!(path)
        stripped = String.replace(text, "](./#{@guide_file})", "](./other.md)")
        assert link_violations([{path, stripped}]) != [], "link drop not flagged: #{path}"
        assert link_violations([{path, text}]) == []
      end

      assert whitelist_violations(String.replace(guide, "- `reason`", "- `why`")) != []
    end
  end

  defp drop_line(text, prefix) do
    text
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(&1, prefix))
    |> Enum.join("\n")
  end
end
