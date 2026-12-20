defmodule Mailglass.Explain187ArtifactContractTest do
  use ExUnit.Case, async: true

  @cleanup ~r/^Cleanup: dropped mailglass_test_explain_187; pg_database count after drop: 0$/m
  @queries ~w(confirmation_probe_horizon confirmation_probe_recent dispatch_baseline
              recent_dispatches judged_dispatches unconfirmed_count)

  @root Path.expand("../..", __DIR__)

  defp artifact_paths do
    Path.wildcard(Path.join(@root, ".planning/research/v2.12-delivery-absence/EXPLAIN-187.md")) ++
      Path.wildcard(Path.join(@root, ".planning/milestones/**/EXPLAIN-187.md"))
  end

  defp todo_exists?,
    do:
      Path.wildcard(Path.join(@root, ".planning/todos/**/2026-12-10-absence-verdict-index.md")) !=
        []

  # Pure checker: returns a list of problems (empty means the artifact is valid).
  defp check(text, todo_exists?) do
    decisions = Regex.scan(~r/^V07 decision: (skip|add)/m, text)

    [
      {length(decisions) == 1, "exactly one V07 decision line"},
      {text =~ ~r/^server_version:/m, "server_version line"},
      {tenant_rows_ok?(text), "tenant-a rows >= 1,000,000"},
      {text =~ ~r/(Bitmap|Index|Seq)/, "plan text with a scan node"},
      {text =~ ~r/warm p50 \(ms\): [\d.]+/, "p50 value"},
      {queries_ok?(text), "each query name in three scenarios"},
      {length(Regex.scan(~r/^### Scenario /m, text)) >= 3, "three scenarios"},
      {text =~ ~r/^- tenant-a delivered rows: 0$/m, "zero-delivered scenario"},
      {Regex.match?(@cleanup, text), "verified Cleanup line"},
      {decision_ok?(decisions, todo_exists?), "add decision requires the todo file"}
    ]
    |> Enum.reject(&elem(&1, 0))
    |> Enum.map(&elem(&1, 1))
  end

  defp tenant_rows_ok?(text) do
    case Regex.run(~r/- tenant-a rows: (\d+)/, text) do
      [_, n] -> String.to_integer(n) >= 1_000_000
      _ -> false
    end
  end

  defp queries_ok?(text) do
    Enum.all?(@queries, fn q ->
      length(Regex.scan(~r/^#### #{q}$/m, text)) >= 3
    end)
  end

  defp decision_ok?([[_, "add"]], todo_exists?), do: todo_exists?
  defp decision_ok?(_, _), do: true

  defp complete(decision) do
    scenario = fn label, delivered ->
      """
      ### Scenario #{label}
      - tenant-a rows: 1000040
      - tenant-a delivered rows: #{delivered}
      #{Enum.map_join(@queries, "\n", fn q -> "#### #{q}\n- warm p50 (ms): 1.5\nBitmap Heap Scan" end)}
      """
    end

    """
    server_version: 14.17
    V07 decision: #{decision} (rule)
    #{scenario.("A", 900)}
    #{scenario.("B", 600)}
    #{scenario.("C", 0)}
    Cleanup: dropped mailglass_test_explain_187; pg_database count after drop: 0
    """
  end

  test "the recorded artifact satisfies the contract" do
    path =
      case artifact_paths() do
        [path | _] ->
          path

        [] ->
          flunk(
            "EXPLAIN-187.md artifact missing under #{@root}/.planning (research/ or milestones/)"
          )
      end

    assert check(File.read!(path), todo_exists?()) == []
  end

  test "checker passes complete skip and add artifacts" do
    assert check(complete("skip"), false) == []
    assert check(complete("add"), true) == []
  end

  test "checker flags a missing decision line" do
    text = String.replace(complete("skip"), ~r/^V07 decision:.*\n/m, "")
    assert "exactly one V07 decision line" in check(text, false)
  end

  test "checker flags a missing or skipped Cleanup line" do
    text = String.replace(complete("skip"), ~r/^Cleanup:.*$/m, "Cleanup: skipped (--keep-db)")
    assert "verified Cleanup line" in check(text, false)

    assert "verified Cleanup line" in check(
             String.replace(complete("skip"), ~r/^Cleanup:.*\n/m, ""),
             false
           )
  end

  test "checker flags no zero-delivered scenario" do
    text = String.replace(complete("skip"), "delivered rows: 0", "delivered rows: 5")
    assert "zero-delivered scenario" in check(text, false)
  end

  test "checker flags a missing query name" do
    text = String.replace(complete("skip"), "#### dispatch_baseline", "#### other")
    assert "each query name in three scenarios" in check(text, false)
  end

  test "checker flags an add decision without the todo" do
    assert "add decision requires the todo file" in check(complete("add"), false)
  end
end
