defmodule Mailglass.Scripts.AlignRunnerLockToHostTest do
  use ExUnit.Case, async: true

  @moduletag :requires_workspace

  @script Path.expand("../../scripts/align_runner_lock_to_host.exs", __DIR__)
  @workflow Path.expand("../../.github/workflows/post-publish-smoke.yml", __DIR__)

  @tag :tmp_dir
  test "host-resolved Hex versions replace the runner's for shared packages only", %{
    tmp_dir: dir
  } do
    host = Path.join(dir, "host.lock")
    runner = Path.join(dir, "runner.lock")

    File.write!(host, """
    %{
      "phoenix": {:hex, :phoenix, "1.8.17", "hostsum", [:mix], [], "hexpm", "hostouter"},
      "host_only": {:hex, :host_only, "1.0.0", "a", [:mix], [], "hexpm", "b"},
      "gitdep": {:git, "https://example.invalid/g.git", "abc", []},
    }
    """)

    File.write!(runner, """
    %{
      "phoenix": {:hex, :phoenix, "1.8.14", "runsum", [:mix], [], "hexpm", "runouter"},
      "credo": {:hex, :credo, "1.7.0", "c", [:mix], [], "hexpm", "d"},
      "gitdep": {:hex, :gitdep, "1.0.0", "e", [:mix], [], "hexpm", "f"},
    }
    """)

    {out, 0} = System.cmd("elixir", [@script, host, runner], stderr_to_stdout: true)
    assert out =~ "aligned phoenix 1.8.14 -> 1.8.17"
    refute out =~ "gitdep"

    {{lock, _binding}, _diag} = Code.with_diagnostics(fn -> Code.eval_file(runner) end)
    assert elem(lock.phoenix, 2) == "1.8.17"
    assert elem(lock.phoenix, 3) == "hostsum"
    assert elem(lock.credo, 2) == "1.7.0"
    refute Map.has_key?(lock, :host_only)
    assert elem(lock.gitdep, 0) == :hex

    before = File.read!(runner)
    {"", 0} = System.cmd("elixir", [@script, host, runner])
    assert File.read!(runner) == before
  end

  test "the published trust journey aligns the runner before it executes the proof" do
    workflow = File.read!(@workflow)
    [_, journey] = String.split(workflow, "\n  published-trust-journey:\n", parts: 2)
    [journey | _] = String.split(journey, "\n  retracted-check:\n", parts: 2)

    align = :binary.match(journey, "scripts/align_runner_lock_to_host.exs")
    boot = :binary.match(journey, "Boot disposable exact-Hex host")
    host_build = :binary.match(journey, "check_clean_baseline_hex_only.sh")

    assert align != :nomatch and boot != :nomatch and host_build != :nomatch
    assert elem(host_build, 0) < elem(align, 0)
    assert elem(align, 0) < elem(boot, 0)
  end

  test "the alignment helper comes from the workflow commit, not the release ref" do
    workflow = File.read!(@workflow)
    [_, journey] = String.split(workflow, "\n  published-trust-journey:\n", parts: 2)
    [journey | _] = String.split(journey, "\n  retracted-check:\n", parts: 2)

    assert journey =~ "ref: ${{ github.sha }}\n          path: workflow-src"
    assert journey =~ "elixir workflow-src/scripts/align_runner_lock_to_host.exs"
    refute journey =~ "elixir scripts/align_runner_lock_to_host.exs"
  end
end
