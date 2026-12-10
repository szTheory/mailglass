defmodule Mailglass.Scripts.CiBuildCacheContractTest do
  use ExUnit.Case, async: true

  @ci Path.expand("../../.github/workflows/ci.yml", __DIR__)

  @cached_jobs ~w(
    core_deterministic_suite
    support_contract_core
    mix_task_tests
    inbound_test
    support_contract_admin
  )

  # Jobs whose compile result IS the gate (cold compile, --warnings-as-errors /
  # --no-optional-deps) or whose cache isolation is separately contracted.
  @uncached_jobs ~w(
    compile_warnings
    compile_no_optional_deps
    inbound_compile_no_optional_deps
    trust_lane_repo_head
    trust_lane_clean_baseline
  )

  test "heavy Elixir test jobs cache compiled _build keyed on toolchain, env, locks and sources" do
    for job <- @cached_jobs do
      step = build_cache_step!(job)

      assert step =~ "uses: actions/cache@"
      assert step =~ "_build\n"
      assert step =~ "key: mix-build-#{job}-"
      assert step =~ "hashFiles('.tool-versions')"
      assert step =~ "env.MIX_ENV"
      assert step =~ "hashFiles('**/mix.lock')"
      assert step =~ "hashFiles('lib/**'"
      assert step =~ "'mix.exs'"
      assert step =~ "'config/**'"
      # Fallback restores an older build (incremental compile) without the source hash.
      assert step =~ "restore-keys: |"

      refute step =~
               "restore-keys: |\n            mix-build-#{job}-${{ runner.os }}-${{ hashFiles('.tool-versions') }}-${{ env.MIX_ENV }}-${{ hashFiles('**/mix.lock') }}-${{ hashFiles('lib/"
    end
  end

  test "build cache keys are job-namespaced so no two jobs share a _build cache" do
    keys = for job <- @cached_jobs, do: key_prefix!(job)
    assert length(Enum.uniq(keys)) == length(keys)
  end

  test "no-optional-deps, warnings-gate and trust-lane jobs never cache _build" do
    ci = File.read!(@ci)

    for job <- @uncached_jobs do
      body = job_body!(ci, job)
      refute body =~ "Cache compiled build", "#{job} must not restore a compiled _build"
      refute body =~ "mix-build-", "#{job} must not use a build-cache key"

      for [step] <- Regex.scan(~r/- name: Cache[^\n]*\n(?:(?!      - name:).*\n?)*/, body) do
        refute step =~ "_build", "#{job} cache step must not include _build"
      end
    end
  end

  defp key_prefix!(job) do
    [prefix] =
      Regex.run(~r/key: (mix-build-#{job}-)/, build_cache_step!(job), capture: :all_but_first)

    prefix
  end

  defp build_cache_step!(job) do
    body = job_body!(File.read!(@ci), job)
    [_, rest] = String.split(body, "      - name: Cache compiled build\n", parts: 2)
    hd(String.split(rest, "      - name:", parts: 2))
  end

  defp job_body!(ci, job) do
    [_, rest] = String.split(ci, "\n  #{job}:\n", parts: 2)
    hd(String.split(rest, ~r/\n  [a-z_]+:\n/, parts: 2))
  end
end
