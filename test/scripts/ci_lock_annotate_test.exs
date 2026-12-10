defmodule Mailglass.Scripts.CILockAnnotateTest do
  use ExUnit.Case, async: true

  @repo_root Path.expand("../..", __DIR__)

  test "lock-check failures emit one annotation and keep the exit code" do
    {out, status} =
      System.cmd("bash", ["scripts/test_ci_lock_annotate.sh"],
        cd: @repo_root,
        stderr_to_stdout: true
      )

    assert status == 0, out
    assert out =~ "ci_lock_annotate: ok"
  end

  test "every locked-deps run in ci.yml goes through the annotator" do
    ci = File.read!(Path.join(@repo_root, ".github/workflows/ci.yml"))

    run_lines =
      ci
      |> String.split("\n")
      |> Enum.filter(&(&1 =~ ~r/^\s+run: .*deps\.get --check-locked/))

    assert length(run_lines) == 12

    for line <- run_lines do
      assert line =~
               "bash \"$GITHUB_WORKSPACE/scripts/ci_lock_annotate.sh\" mix deps.get --check-locked",
             "unwrapped locked-deps step: #{line}"
    end
  end
end
