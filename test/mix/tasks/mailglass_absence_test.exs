defmodule Mix.Tasks.Mailglass.AbsenceTest do
  use Mailglass.DataCase, async: false

  import ExUnit.CaptureIO

  alias Mailglass.TestSupport.AbsenceFixtures
  alias Mix.Tasks.Mailglass.Absence, as: AbsenceTask

  @as_of_iso "2026-06-15T12:00:00Z"
  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @top_keys ~w(as_of evidence exit_code positive reason schema tenant_id verdict window)

  setup do
    on_exit(fn ->
      Mix.Task.reenable("mailglass.absence")
      Mix.Task.reenable("app.start")
    end)

    :ok
  end

  # Runs the task and returns {exit code, stdout}. A normal return is code 0.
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

  defp seed_getfluent!(tenant) do
    plan = [{0, 32, :unconfirmed} | for(d <- 1..13, do: {d, 36, :unconfirmed})]
    AbsenceFixtures.daily_traffic!(tenant, @as_of, plan)
  end

  describe "parse_args/1" do
    test "defaults and a full flag set" do
      assert {:ok, %{tenant: "acme", format: :text, window_hours: nil, as_of: nil}} =
               AbsenceTask.parse_args(["--tenant", "acme"])

      assert {:ok, parsed} =
               AbsenceTask.parse_args(
                 ~w(--tenant acme --window 72h --format json --as-of 2026-06-15T12:00:00Z)
               )

      assert parsed.window_hours == 72
      assert parsed.format == :json
      assert DateTime.compare(parsed.as_of, @as_of) == :eq
    end

    test "a non-UTC offset is converted to UTC" do
      assert {:ok, %{as_of: as_of}} =
               AbsenceTask.parse_args(~w(--tenant a --as-of 2026-06-15T14:00:00+02:00))

      assert DateTime.compare(as_of, @as_of) == :eq
    end

    test "a flag given twice is an error naming the flag; a single use still parses" do
      for {argv, flag} <- [
            {~w(--tenant a --tenant b), "--tenant"},
            {~w(--tenant a --window 72h --window 96h), "--window"},
            {~w(--tenant a --format json --format text), "--format"},
            {~w(--tenant a --as-of 2026-06-15T12:00:00Z --as-of 2026-06-16T12:00:00Z), "--as-of"}
          ] do
        assert {:error, message} = AbsenceTask.parse_args(argv)
        assert message =~ flag
      end

      assert {:ok, _} =
               AbsenceTask.parse_args(
                 ~w(--tenant a --window 72h --format json --as-of #{@as_of_iso})
               )
    end
  end

  describe "parse_window/1" do
    test "valid forms" do
      assert AbsenceTask.parse_window("49h") == {:ok, 49}
      assert AbsenceTask.parse_window("72h") == {:ok, 72}
      assert AbsenceTask.parse_window("3d") == {:ok, 72}
      assert AbsenceTask.parse_window("7d") == {:ok, 168}
      # Clamping happens in the verdict, not in the parser.
      assert AbsenceTask.parse_window("30d") == {:ok, 720}
    end

    test "48h or less is misuse with the minimum named" do
      for value <- ~w(12h 24h 48h 2d) do
        assert {:error, message} = AbsenceTask.parse_window(value)
        assert message =~ "--window must be greater than 48h"
      end
    end

    test "malformed values name the accepted forms" do
      for value <- ["0h", "-3h", "7", "7w", "1.5d", "h", "", "07h", "7D"] do
        assert {:error, message} = AbsenceTask.parse_window(value)
        assert message =~ "<n>h"
        assert message =~ "<n>d"
        refute message =~ "greater than 48h"
      end
    end
  end

  describe "JSON output" do
    test "a healthy tenant prints the documented object and exits 0" do
      seed_healthy!("abs-json-ok")
      {code, stdout} = run_task(~w(--tenant abs-json-ok --format json --as-of #{@as_of_iso}))

      assert code == 0
      decoded = stdout |> last_line() |> Jason.decode!()
      assert decoded |> Map.keys() |> Enum.sort() == @top_keys
      assert decoded["schema"] == 1
      assert decoded["verdict"] == "confirmed_flowing"
      assert decoded["positive"] == true
      assert decoded["exit_code"] == 0
      assert decoded["tenant_id"] == "abs-json-ok"
    end

    test "the GetFluent shape exits 2 as unconfirmable" do
      seed_getfluent!("abs-json-gf")
      {code, stdout} = run_task(~w(--tenant abs-json-gf --format json --as-of #{@as_of_iso}))

      assert code == 2
      decoded = stdout |> last_line() |> Jason.decode!()
      assert decoded["verdict"] == "unconfirmable"
      assert decoded["exit_code"] == 2
      assert decoded["positive"] == false
    end

    test "one line, last line, and every leaf is a plain value" do
      seed_getfluent!("abs-json-leaf")
      {_code, stdout} = run_task(~w(--tenant abs-json-leaf --format json --as-of #{@as_of_iso}))

      assert length(String.split(String.trim_trailing(stdout), "\n")) == 1
      decoded = stdout |> last_line() |> Jason.decode!()

      for {path, leaf} <- leaves(decoded) do
        assert is_integer(leaf) or is_boolean(leaf) or is_nil(leaf) or is_binary(leaf),
               "unexpected leaf at #{inspect(path)}: #{inspect(leaf)}"

        if is_binary(leaf) do
          assert leaf =~ ~r/\A([a-z_0-9]+|\d{4}-\d{2}-\d{2}(T[\d:.]+Z)?|abs-json-leaf)\z/,
                 "unexpected string leaf at #{inspect(path)}: #{inspect(leaf)}"
        end
      end
    end

    test "keys are sorted at every level in the raw printed order" do
      seed_healthy!("abs-json-sort")
      {_code, stdout} = run_task(~w(--tenant abs-json-sort --format json --as-of #{@as_of_iso}))
      line = last_line(stdout)

      assert sorted_violations(line) == []

      ordered = Jason.decode!(line, objects: :ordered_objects)
      assert Enum.map(ordered.values, &elem(&1, 0)) == @top_keys
    end

    test "the sorted-keys checker has teeth" do
      assert sorted_violations(~s({"b":1,"a":{"d":1,"c":2}})) != []
      assert sorted_violations(~s({"a":1,"b":{"c":1,"d":2}})) == []
    end
  end

  describe "text output" do
    test "shows the verdict, reason, exit code and the window used" do
      seed_getfluent!("abs-text")
      {code, stdout} = run_task(~w(--tenant abs-text --window 72h --as-of #{@as_of_iso}))

      assert code == 2
      assert stdout =~ "verdict: unconfirmable (no_delivered_in_horizon)"
      assert stdout =~ "exit code: 2"
      assert stdout =~ "window: 72 hours"
      refute stdout =~ "capped"
    end

    test "a window above the cap shows 168 hours and says it was capped" do
      seed_healthy!("abs-text-cap")
      {code, stdout} = run_task(~w(--tenant abs-text-cap --window 30d --as-of #{@as_of_iso}))

      assert code == 0
      assert stdout =~ "window: 168 hours (capped at 168 hours"
    end
  end

  describe "misuse" do
    for {name, argv, fragment} <- [
          {"no flags", [], "--tenant is required"},
          {"empty tenant", ["--tenant", ""], "must not be blank"},
          {"blank tenant", ["--tenant", "  "], "must not be blank"},
          {"tenant without value", ["--tenant"], "unknown or incomplete"},
          {"two tenants", ~w(--tenant a --tenant b), "more than once"},
          {"two windows", ~w(--tenant a --window 72h --window 96h), "more than once"},
          {"two formats", ~w(--tenant a --format json --format text), "more than once"},
          {"two as-of", ~w(--tenant a --as-of 2026-06-15T12:00:00Z --as-of 2026-06-16T12:00:00Z),
           "more than once"},
          {"format xml", ~w(--tenant a --format xml), "text or json"},
          {"window 0h", ~w(--tenant a --window 0h), "<n>h"},
          {"window 12h", ~w(--tenant a --window 12h), "greater than 48h"},
          {"window 24h", ~w(--tenant a --window 24h), "greater than 48h"},
          {"window 48h", ~w(--tenant a --window 48h), "greater than 48h"},
          {"window 2d", ~w(--tenant a --window 2d), "greater than 48h"},
          {"window 7", ~w(--tenant a --window 7), "<n>h"},
          {"window 7w", ~w(--tenant a --window 7w), "<n>h"},
          {"window -1h", ~w(--tenant a --window -1h), "<n>h"},
          {"as-of word", ~w(--tenant a --as-of yesterday), "ISO 8601"},
          {"as-of without offset", ~w(--tenant a --as-of 2026-06-15T12:00:00), "UTC offset"},
          {"unknown flag", ~w(--tenent acme), "unknown or incomplete"},
          {"positional argument", ~w(--tenant a extra), "positional"}
        ] do
      test "#{name} raises before any read" do
        Mix.Task.reenable("mailglass.absence")

        error = assert_raise Mix.Error, ~r/blocked/, fn -> AbsenceTask.run(unquote(argv)) end
        assert error.message =~ unquote(fragment)
      end
    end

    test "49h is the boundary and is accepted" do
      seed_healthy!("abs-49h")
      {code, stdout} = run_task(~w(--tenant abs-49h --window 49h --as-of #{@as_of_iso}))

      assert code == 0
      assert stdout =~ "window: 49 hours"
    end
  end

  describe "exit matrix" do
    # Literal expectation table, independent of lib.
    @expected [
      confirmed_flowing: 0,
      quiet: 0,
      stalled: 1,
      silent: 1,
      unconfirmable: 2,
      insufficient_data: 2,
      unavailable: 2
    ]

    defp tenant_for(_prefix, :unavailable), do: "tenant\0nul"
    defp tenant_for(prefix, verdict), do: "#{prefix}-#{verdict}"
    defp positive?(verdict), do: verdict in [:confirmed_flowing]

    defp daily_plan(zero_days, n, count, kind) do
      last = zero_days + 1
      for d <- last..(last + n - 1), do: {d, count, kind}
    end

    defp seed_for!(:confirmed_flowing, tenant), do: seed_healthy!(tenant)

    defp seed_for!(:quiet, tenant),
      do: AbsenceFixtures.daily_traffic!(tenant, @as_of, daily_plan(2, 30, 10, :confirmed))

    defp seed_for!(:stalled, tenant) do
      plan = for(d <- 4..33, do: {d, 10, :confirmed}) ++ for(d <- 0..3, do: {d, 100, :unconfirmed})
      AbsenceFixtures.daily_traffic!(tenant, @as_of, plan)
    end

    defp seed_for!(:silent, tenant),
      do: AbsenceFixtures.daily_traffic!(tenant, @as_of, daily_plan(12, 30, 10, :confirmed))

    defp seed_for!(:unconfirmable, tenant), do: seed_getfluent!(tenant)
    defp seed_for!(:insufficient_data, _tenant), do: :ok
    defp seed_for!(:unavailable, _tenant), do: :ok

    for {verdict, code} <- @expected do
      test "#{verdict} exits #{code} through the task" do
        verdict = unquote(verdict)
        expected_code = unquote(code)
        tenant = tenant_for("abs-matrix", verdict)
        seed_for!(verdict, tenant)

        # Non-vacuity: the fixture really produces the intended verdict.
        real =
          Mailglass.Operator.DeliveryAbsence.verdict(%{tenant_id: tenant, as_of: @as_of})

        assert real.verdict == verdict

        {code, stdout} = run_task(["--tenant", tenant, "--format", "json", "--as-of", @as_of_iso])
        decoded = stdout |> last_line() |> Jason.decode!()

        assert code == expected_code
        assert decoded["exit_code"] == expected_code
        assert decoded["verdict"] == Atom.to_string(verdict)

        assert Mailglass.Operator.DeliveryAbsence.exit_code(real.verdict) == expected_code
        assert decoded["positive"] == positive?(verdict)
      end
    end

    test "--tenant scopes the read: A stalled, B flowing" do
      seed_for!(:stalled, "abs-scope-a")
      seed_healthy!("abs-scope-b")

      assert {1, _} = run_task(~w(--tenant abs-scope-a --as-of #{@as_of_iso}))
      assert {0, _} = run_task(~w(--tenant abs-scope-b --as-of #{@as_of_iso}))
    end
  end

  describe "text prohibitions" do
    test "a non-positive verdict is never worded as healthy; the positive one names confirmed flowing" do
      for {verdict, _} <- @expected do
        tenant = tenant_for("abs-text", verdict)
        seed_for!(verdict, tenant)
        {_code, stdout} = run_task(["--tenant", tenant, "--as-of", @as_of_iso])

        if verdict == :confirmed_flowing do
          assert stdout =~ "confirmed flowing"
        else
          for banned <- [
                ~r/\bhealthy\b/i,
                ~r/\bok\b/i,
                ~r/\ball clear\b/i,
                ~r/\bno issues found\b/i
              ] do
            refute stdout =~ banned, "#{verdict} text matched #{inspect(banned)}"
          end
        end
      end
    end
  end

  describe "structural exit-code scan" do
    test "the real task has no integer exit literal and no System.halt" do
      source = File.read!("lib/mix/tasks/mailglass.absence.ex")
      assert exit_violations(source) == []
    end

    test "the scanner has teeth" do
      assert exit_violations("defmodule M do\n def run(_), do: exit({:shutdown, 2})\nend") != []
      assert exit_violations("defmodule M do\n def run(_), do: System.halt(1)\nend") != []
      assert exit_violations("defmodule M do\n def run(_), do: exit({:shutdown, code})\nend") == []
    end

    defp exit_violations(source) do
      {:ok, ast} = Code.string_to_quoted(source)

      {_ast, found} =
        Macro.prewalk(ast, [], fn
          {:shutdown, n} = node, acc when is_integer(n) ->
            {node, [{:shutdown, n} | acc]}

          {{:., _, [{:__aliases__, _, [:System]}, :halt]}, _, _} = node, acc ->
            {node, [:halt | acc]}

          node, acc ->
            {node, acc}
        end)

      found
    end
  end

  # ---- helpers ----

  defp leaves(value, path \\ [])

  defp leaves(map, path) when is_map(map),
    do: Enum.flat_map(map, fn {k, v} -> leaves(v, path ++ [k]) end)

  defp leaves(list, path) when is_list(list),
    do: list |> Enum.with_index() |> Enum.flat_map(fn {v, i} -> leaves(v, path ++ [i]) end)

  defp leaves(leaf, path), do: [{path, leaf}]

  # Reads the key order from the raw printed line, never from a plain map.
  defp sorted_violations(line) do
    line |> Jason.decode!(objects: :ordered_objects) |> violations([])
  end

  defp violations(%Jason.OrderedObject{values: values}, path) do
    keys = Enum.map(values, &elem(&1, 0))
    own = if keys == Enum.sort(keys), do: [], else: [{path, keys}]
    own ++ Enum.flat_map(values, fn {k, v} -> violations(v, path ++ [k]) end)
  end

  defp violations(list, path) when is_list(list),
    do: list |> Enum.with_index() |> Enum.flat_map(fn {v, i} -> violations(v, path ++ [i]) end)

  defp violations(_leaf, _path), do: []
end
