defmodule Mailglass.AbsenceSignalsDocsContractTest do
  # docs/api_stability.md CLI and telemetry sections, parsed and compared with
  # exit_codes/0, a real task run and a real emitted event.
  use Mailglass.DataCase, async: false

  import ExUnit.CaptureIO

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures
  alias Mix.Tasks.Mailglass.Absence, as: AbsenceTask

  @cli_heading "## Absence CLI Contract"
  @telemetry_heading "## Absence Telemetry Contract"
  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @as_of_iso "2026-06-15T12:00:00Z"
  @event [:mailglass, :delivery, :absence, :stop]

  setup do
    on_exit(fn ->
      Mix.Task.reenable("mailglass.absence")
      Mix.Task.reenable("app.start")
    end)

    :ok
  end

  describe "CLI contract" do
    test "the section exists once and its exit table equals exit_codes/0" do
      doc = File.read!("docs/api_stability.md")
      assert length(String.split(doc, "\n" <> @cli_heading <> "\n")) == 2

      section = section(@cli_heading)
      assert check_exit_table(section, DeliveryAbsence.exit_codes()) == []
      assert length(DeliveryAbsence.verdicts()) == 7
      assert section =~ "unknown future verdict exits 2"
      assert section =~ "`:unavailable` is never 0"
    end

    test "the JSON key table equals the keys of a real task run" do
      seed_healthy!("docs-cli-json")
      {_code, stdout} = run_task(~w(--tenant docs-cli-json --format json --as-of #{@as_of_iso}))
      real = stdout |> last_line() |> Jason.decode!()

      section = section(@cli_heading)
      assert check_keys(section, "Key", Map.keys(real)) == []
      assert real["schema"] == 1
      assert section =~ "Currently 1"
    end

    test "documents the flags, window forms, minimum and cap, and the output rules" do
      section = section(@cli_heading)

      for flag <- ~w(--tenant --window --format --as-of), do: assert(section =~ "`#{flag}")
      assert section =~ "<n>h"
      assert section =~ "<n>d"
      assert section =~ "greater than 48h"
      assert section =~ "unconfirmed-after threshold is 24h"
      assert section =~ "capped at 168"
      assert section =~ "is not a stable contract"
      assert section =~ "single line"
      assert section =~ "last line of stdout"
    end

    test "teeth: the exit and key checkers flag each kind of drift" do
      section = section(@cli_heading)
      codes = DeliveryAbsence.exit_codes()

      dropped = drop_line(section, "| `:silent` | 1 |")
      assert dropped != section
      assert Enum.any?(check_exit_table(dropped, codes))

      extra =
        String.replace(
          section,
          "| `:unavailable` | 2 |",
          "| `:healthy` | 0 |\n| `:unavailable` | 2 |"
        )

      assert extra != section
      assert Enum.any?(check_exit_table(extra, codes))

      changed = String.replace(section, "| `:unavailable` | 2 |", "| `:unavailable` | 0 |")
      assert changed != section
      assert Enum.any?(check_exit_table(changed, codes))

      keys = ~w(as_of evidence exit_code positive reason schema tenant_id verdict window)

      dropped_key = drop_line(section, "| `reason` |")
      assert dropped_key != section
      assert Enum.any?(check_keys(dropped_key, "Key", keys))

      extra_key =
        String.replace(section, "| `schema` |", "| `extra` | string | x |\n| `schema` |")

      assert extra_key != section
      assert Enum.any?(check_keys(extra_key, "Key", keys))
    end
  end

  describe "telemetry contract" do
    test "the section exists once and the path equals the real event path" do
      doc = File.read!("docs/api_stability.md")
      assert length(String.split(doc, "\n" <> @telemetry_heading <> "\n")) == 2

      section = section(@telemetry_heading)
      assert documented_path(section) == @event
    end

    test "measurement and metadata tables equal a real emitted event" do
      seed_healthy!("docs-tel")
      {measurements, metadata} = real_event("docs-tel")

      section = section(@telemetry_heading)
      assert check_keys(section, "Measurement", Map.keys(measurements)) == []
      assert check_keys(section, "Metadata", Map.keys(metadata)) == []

      assert section =~ "`telemetry: true`"
      assert section =~ "defaults to off"
      assert section =~ "no `:start` and no `:exception` event"
      assert section =~ "counts are 0"
    end

    test "teeth: the checkers flag a changed path and a dropped measurement" do
      section = section(@telemetry_heading)

      changed_path =
        String.replace(
          section,
          "[:mailglass, :delivery, :absence, :stop]",
          "[:mailglass, :delivery, :absence, :done]"
        )

      assert changed_path != section
      assert documented_path(changed_path) != @event

      keys =
        ~w(duration dispatched_unconfirmed_count oldest_unconfirmed_age_seconds stuck_queued_count zero_days_now)

      dropped = drop_line(section, "| `zero_days_now` |")
      assert dropped != section
      assert Enum.any?(check_keys(dropped, "Measurement", keys))
    end
  end

  describe "stable lists" do
    test "both Mix task lists and the telemetry families list name the new surfaces" do
      doc = File.read!("docs/api_stability.md")
      [stable_tasks] = Regex.run(~r/- Stable Mix tasks:.*?\n- Stable errors/s, doc)
      assert stable_tasks =~ "`mix mailglass.absence`"

      [_, mix_tasks] = String.split(doc, "#### Mix tasks\n", parts: 2)
      [mix_tasks | _] = String.split(mix_tasks, "\n#### ", parts: 2)
      assert mix_tasks =~ "- `mix mailglass.absence`"

      [_, families] = String.split(doc, "#### Telemetry families\n", parts: 2)
      [families | _] = String.split(families, "\n#### ", parts: 2)
      assert families =~ "[:mailglass, :delivery, :absence, :stop]"
    end
  end

  # -- real output -----------------------------------------------------------

  defp run_task(argv) do
    Mix.Task.reenable("mailglass.absence")
    Mix.Task.reenable("app.start")
    parent = self()

    stdout =
      capture_io(fn ->
        code =
          try do
            AbsenceTask.run(argv)
            0
          catch
            :exit, {:shutdown, n} -> n
          end

        send(parent, {:code, code})
      end)

    assert_received {:code, code}
    {code, stdout}
  end

  defp last_line(stdout), do: stdout |> String.trim_trailing() |> String.split("\n") |> List.last()

  defp seed_healthy!(tenant),
    do: AbsenceFixtures.daily_traffic!(tenant, @as_of, for(d <- 0..29, do: {d, 10, :confirmed}))

  defp real_event(tenant) do
    id = "absence-docs-#{System.unique_integer([:positive])}"
    parent = self()

    :telemetry.attach(
      id,
      @event,
      fn _event, measurements, metadata, _config ->
        send(parent, {:event, measurements, metadata})
      end,
      nil
    )

    try do
      DeliveryAbsence.verdict(%{tenant_id: tenant, as_of: @as_of}, telemetry: true)
      assert_receive {:event, measurements, metadata}
      {measurements, metadata}
    after
      :telemetry.detach(id)
    end
  end

  # -- docs parsing ----------------------------------------------------------

  defp section(heading) do
    doc = File.read!("docs/api_stability.md")
    [_, rest] = String.split(doc, heading <> "\n", parts: 2)
    [section | _] = String.split(rest, "\n## ", parts: 2)
    section
  end

  defp drop_line(text, prefix) do
    text
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(&1, prefix))
    |> Enum.join("\n")
  end

  # Rows of the table whose header's first cell is `first`: [[cell, ...], ...].
  defp table_rows(section, first) do
    lines = String.split(section, "\n")

    case Enum.drop_while(lines, &(not String.starts_with?(&1, "| #{first} |"))) do
      [] ->
        []

      [_header, _separator | rest] ->
        rest
        |> Enum.take_while(&String.starts_with?(&1, "|"))
        |> Enum.map(fn line ->
          line |> String.trim("|") |> String.split(" | ") |> Enum.map(&String.trim/1)
        end)
    end
  end

  defp first_cell(row), do: row |> hd() |> String.trim("`") |> String.trim_leading(":")

  defp check_exit_table(section, exit_codes) do
    rows =
      section |> table_rows("Verdict") |> Enum.map(fn [v, code | _] -> {first_cell([v]), code} end)

    documented = Map.new(rows)

    expected =
      Map.new(exit_codes, fn {verdict, code} ->
        {Atom.to_string(verdict), Integer.to_string(code)}
      end)

    missing = Map.keys(expected) -- Map.keys(documented)
    extra = Map.keys(documented) -- Map.keys(expected)

    changed =
      for {verdict, code} <- expected,
          Map.has_key?(documented, verdict),
          documented[verdict] != code,
          do: verdict

    Enum.map(missing, &{:missing, &1}) ++
      Enum.map(extra, &{:extra, &1}) ++
      Enum.map(changed, &{:changed, &1}) ++
      if(length(rows) == length(Enum.uniq(rows)), do: [], else: [:duplicate_rows])
  end

  defp check_keys(section, first, real_keys) do
    documented = section |> table_rows(first) |> Enum.map(&first_cell/1) |> Enum.sort()
    real = real_keys |> Enum.map(&to_string/1) |> Enum.sort()

    Enum.map(real -- documented, &{:missing, &1}) ++ Enum.map(documented -- real, &{:extra, &1})
  end

  defp documented_path(section) do
    case Regex.run(~r/`(\[:mailglass[^`]*\])`/, section) do
      [_, path] -> path |> Code.eval_string() |> elem(0)
      _ -> nil
    end
  end
end
