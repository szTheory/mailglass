defmodule Mailglass.Scripts.CoreSuitePartitionRunnerTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Mutation controls for `scripts/run_core_suite_partitioned.sh`, the step that
  now stands behind the required `Core Deterministic Suite` check.

  The script runs the unfiltered root suite as N `mix test --partitions N`
  shards. Because ExUnit hands every test file to exactly one partition, the
  suite is only as strict as the script's exit status: if one shard could fail
  while the script exits 0, the required check would silently un-gate. Each
  test below puts a fake `mix` first on `PATH`, drives the REAL script, and
  proves the exit status for one shard failing, the merge failing, and the
  all-green path. It also pins that the fake is invoked once per partition
  with a distinct `MIX_TEST_PARTITION`, so a script that ran one shard twice
  (or none) is caught.
  """

  @script Path.expand("../../scripts/run_core_suite_partitioned.sh", __DIR__)

  @moduletag :tmp_dir

  # The fake logs every invocation as `<partition> <args>` and fails when
  # FAIL_TEST_PARTITION matches the shard, or when FAIL_MERGE is set and the
  # invocation is the `mix run ... merge_and_enforce!` call.
  @fake_mix """
  #!/usr/bin/env bash
  echo "${MIX_TEST_PARTITION:-none} $*" >> "$FAKE_MIX_LOG"
  case "$1" in
    ecto.create) exit 0 ;;
    test)
      if [ "${FAIL_TEST_PARTITION:-}" = "${MIX_TEST_PARTITION:-}" ]; then exit 1; fi
      exit 0 ;;
    run)
      if [ -n "${FAIL_MERGE:-}" ]; then exit 1; fi
      exit 0 ;;
  esac
  exit 0
  """

  defp run_script(dir, env) do
    bin = Path.join(dir, "bin")
    File.mkdir_p!(bin)
    File.write!(Path.join(bin, "mix"), @fake_mix)
    File.chmod!(Path.join(bin, "mix"), 0o755)
    log = Path.join(dir, "mix.log")
    File.write!(log, "")

    {out, status} =
      System.cmd("bash", [@script],
        cd: dir,
        stderr_to_stdout: true,
        env:
          [
            {"PATH", bin <> ":" <> System.get_env("PATH")},
            {"FAKE_MIX_LOG", log},
            {"CORE_SUITE_PARTITIONS", "3"},
            # The suite running this test may itself be a partition.
            {"MIX_TEST_PARTITION", nil}
          ] ++ env
      )

    {out, status, File.read!(log) |> String.split("\n", trim: true)}
  end

  test "all shards and the merge green: exit 0, every partition runs the full command once",
       %{tmp_dir: dir} do
    {_out, status, calls} = run_script(dir, [])
    assert status == 0

    test_calls = Enum.filter(calls, &String.contains?(&1, " test "))

    assert Enum.sort(test_calls) == [
             "1 test --warnings-as-errors --partitions 3",
             "2 test --warnings-as-errors --partitions 3",
             "3 test --warnings-as-errors --partitions 3"
           ]

    assert Enum.count(calls, &String.starts_with?(&1, "none run --no-start")) == 1
  end

  for failing <- ["1", "2", "3"] do
    test "mutation control: a failing shard #{failing} fails the script and skips the merge",
         %{tmp_dir: dir} do
      {out, status, calls} = run_script(dir, [{"FAIL_TEST_PARTITION", unquote(failing)}])

      assert status != 0
      assert out =~ "partition #{unquote(failing)} FAILED"
      refute Enum.any?(calls, &String.contains?(&1, " run --no-start"))
    end
  end

  test "mutation control: a failing merged floor check fails the script even when every shard passed",
       %{tmp_dir: dir} do
    {_out, status, calls} = run_script(dir, [{"FAIL_MERGE", "1"}])

    assert status != 0
    assert Enum.any?(calls, &String.contains?(&1, "merge_and_enforce!"))
  end

  test "mutation control: a failing database creation fails the script before any shard runs",
       %{tmp_dir: dir} do
    # `mix ecto.create` failing for any partition must stop the run, never be
    # swallowed into a smaller suite.
    bin = Path.join(dir, "bin")
    File.mkdir_p!(bin)

    File.write!(Path.join(bin, "mix"), """
    #!/usr/bin/env bash
    [ "$1" = "ecto.create" ] && exit 1
    echo "shard-ran" >> "#{dir}/ran"
    exit 0
    """)

    File.chmod!(Path.join(bin, "mix"), 0o755)

    {_out, status} =
      System.cmd("bash", [@script],
        cd: dir,
        stderr_to_stdout: true,
        env: [{"PATH", bin <> ":" <> System.get_env("PATH")}, {"MIX_TEST_PARTITION", nil}]
      )

    assert status != 0
    refute File.exists?(Path.join(dir, "ran"))
  end
end
