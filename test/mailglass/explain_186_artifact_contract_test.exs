defmodule Mailglass.Explain186ArtifactContractTest do
  use ExUnit.Case, async: true

  @cleanup ~r/^Cleanup: dropped mailglass_test_explain_\w+; pg_database count after drop: 0$/m

  @root Path.expand("../..", __DIR__)

  defp artifact_paths do
    Path.wildcard(Path.join(@root, ".planning/research/v2.12-delivery-absence/EXPLAIN-186.md")) ++
      Path.wildcard(Path.join(@root, ".planning/milestones/**/EXPLAIN-186.md"))
  end

  defp todo_exists?,
    do: Path.wildcard(Path.join(@root, ".planning/todos/**/2026-12-10-absence-v07-index.md")) != []

  # Pure checker: returns a list of problems (empty means the artifact is valid).
  defp check(text, todo_exists?) do
    decisions = Regex.scan(~r/^V07 decision: (skip|add)/m, text)

    [
      {length(decisions) == 1, "exactly one V07 decision line"},
      {text =~ ~r/^server_version:/m, "server_version line"},
      {tenant_rows_ok?(text), "tenant-a rows >= 1,000,000"},
      {text =~ ~r/(Bitmap|Index|Seq)/, "plan text with a scan node"},
      {text =~ ~r/warm p50 \(ms\): [\d.]+/, "candidate p50"},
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

  defp decision_ok?([[_, "add"]], todo_exists?), do: todo_exists?
  defp decision_ok?(_, _), do: true

  defp complete(decision) do
    """
    server_version: 14.17
    V07 decision: #{decision} (rule)
    - tenant-a rows: 1000040
    Bitmap Heap Scan
    - warm p50 (ms): 12.5
    Cleanup: dropped mailglass_test_explain_186; pg_database count after drop: 0
    """
  end

  test "the recorded artifact satisfies the contract" do
    path =
      case artifact_paths() do
        [path | _] ->
          path

        [] ->
          flunk(
            "EXPLAIN-186.md artifact missing under #{@root}/.planning (research/ or milestones/)"
          )
      end

    assert check(File.read!(path), todo_exists?()) == []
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

  test "checker flags an add decision without the todo" do
    assert "add decision requires the todo file" in check(complete("add"), false)
  end

  test "checker passes complete skip and add artifacts" do
    assert check(complete("skip"), false) == []
    assert check(complete("add"), true) == []
  end
end
