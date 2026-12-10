defmodule Mailglass.Scripts.ReleasePrChurnContractTest do
  # The release-please PR is rebuilt daily. `scripts/release_pr_churn.sh` lets the
  # heavy PR lanes skip ONLY that churn. Publishing is unaffected because
  # `publish-hex.yml` gates on ci.yml / advisory-matrix.yml runs on the tagged
  # (merge) SHA, which are push or workflow_dispatch runs, never pull_request.
  use ExUnit.Case, async: true

  @root Path.expand("../..", __DIR__)
  @script Path.join(@root, "scripts/release_pr_churn.sh")
  @ci Path.join(@root, ".github/workflows/ci.yml")
  @advisory Path.join(@root, ".github/workflows/advisory-matrix.yml")
  @publish Path.join(@root, ".github/workflows/publish-hex.yml")
  @branch "release-please--branches--main"

  @moduletag :tmp_dir

  defp git!(dir, args) do
    {out, 0} = System.cmd("git", args, cd: dir, stderr_to_stdout: true)
    String.trim(out)
  end

  defp repo(dir) do
    git!(dir, ["init", "-q", "-b", "main"])
    git!(dir, ["config", "user.email", "t@example.com"])
    git!(dir, ["config", "user.name", "t"])
    File.mkdir_p!(Path.join(dir, "mailglass_admin"))

    File.write!(
      Path.join(dir, "mix.exs"),
      "defmodule M do\n  @version \"2.7.0\"\n  def v, do: @version\nend\n"
    )

    File.write!(Path.join(dir, "CHANGELOG.md"), "# Changelog\n")
    File.write!(Path.join(dir, "README.md"), "pin ~> 2.7\n")
    File.write!(Path.join(dir, ".release-please-manifest.json"), "{}\n")
    git!(dir, ["add", "-A"])
    git!(dir, ["commit", "-q", "-m", "base"])
    git!(dir, ["rev-parse", "HEAD"])
  end

  defp classify(dir, base, overrides \\ %{}) do
    head = git!(dir, ["rev-parse", "HEAD"])

    env =
      Map.merge(
        %{
          "EVENT_NAME" => "pull_request",
          "HEAD_REF" => @branch,
          "HEAD_REPO" => "o/r",
          "BASE_REPO" => "o/r",
          "BASE_SHA" => base,
          "HEAD_SHA" => head
        },
        overrides
      )

    {out, 0} = System.cmd("bash", [@script], cd: dir, env: Map.to_list(env))
    String.trim(out)
  end

  defp commit(dir, files) do
    for {path, content} <- files, do: File.write!(Path.join(dir, path), content)
    git!(dir, ["add", "-A"])
    git!(dir, ["commit", "-q", "-m", "change"])
  end

  test "changelog, manifest and @version churn is classified as churn-only", %{tmp_dir: dir} do
    base = repo(dir)

    commit(dir, [
      {"CHANGELOG.md", "# Changelog\n\n## 2.8.0 (2026-12-10)\n"},
      {".release-please-manifest.json", "{\"a\": 1}\n"},
      {"mix.exs", "defmodule M do\n  @version \"2.8.0\"\n  def v, do: @version\nend\n"}
    ])

    assert classify(dir, base) == "true"
  end

  test "fails closed for everything else", %{tmp_dir: dir} do
    base = repo(dir)
    assert classify(dir, base) == "false", "an empty diff must not be churn"

    commit(dir, [{"CHANGELOG.md", "# Changelog\nnew\n"}])
    assert classify(dir, base) == "true"
    assert classify(dir, base, %{"HEAD_REF" => "feature/x"}) == "false"
    assert classify(dir, base, %{"HEAD_REPO" => "fork/r"}) == "false"
    assert classify(dir, base, %{"EVENT_NAME" => "push"}) == "false"
    assert classify(dir, base, %{"EVENT_NAME" => "workflow_dispatch"}) == "false"
    assert classify(dir, base, %{"EVENT_NAME" => "schedule"}) == "false"
    assert classify(dir, "", %{}) == "false"
  end

  test "a code edit, a pin sync or a non-version mix.exs edit is never churn", %{tmp_dir: dir} do
    base = repo(dir)
    commit(dir, [{"CHANGELOG.md", "# Changelog\nnew\n"}, {"README.md", "pin ~> 2.8\n"}])
    assert classify(dir, base) == "false"

    base2 = git!(dir, ["rev-parse", "HEAD"])

    commit(dir, [
      {"mix.exs", "defmodule M do\n  @version \"2.7.0\"\n  def v, do: :changed\nend\n"}
    ])

    assert classify(dir, base2) == "false"

    base3 = git!(dir, ["rev-parse", "HEAD"])
    File.mkdir_p!(Path.join(dir, "lib"))
    commit(dir, [{"lib/a.ex", "defmodule A do\nend\n"}])
    assert classify(dir, base3) == "false"
  end

  test "ci.yml consults the classifier only for pull_request, after the dispatch branch" do
    ci = File.read!(@ci)
    assert length(String.split(ci, "release_pr_churn.sh")) - 1 >= 1

    [_, filter] = String.split(ci, "Compute changed-path gate", parts: 2)
    [filter, _] = String.split(filter, "Enforce append-only retained evidence", parts: 2)

    dispatch_at = :binary.match(filter, ~s|"workflow_dispatch" ]|) |> elem(0)
    churn_at = :binary.match(filter, "release_pr_churn.sh)") |> elem(0)
    push_at = :binary.match(filter, "# push event") |> elem(0)

    assert dispatch_at < churn_at and churn_at < push_at,
           "dispatch must stay first and the push (merge commit) branch must never see churn"

    assert filter =~
             ~s|"${{ github.event_name }}" = "pull_request" ] && [ "$(bash scripts/release_pr_churn.sh)"|

    {_, push_branch} = String.split(filter, "# push event", parts: 2) |> List.to_tuple()
    refute push_branch =~ "release_pr_churn"
  end

  test "advisory-matrix skips only on PR churn and keeps scheduled/push/dispatch runs full" do
    adv = File.read!(@advisory)
    # No new job: job names are registry-classified lanes (Mailglass.CILanes).
    refute adv =~ "release_churn:"

    for key <- [
          "core_full_suite:",
          "provider_compatibility_advisory:",
          "mailglass_inbound_dual_schema_advisory:"
        ] do
      [_, rest] = String.split(adv, "\n  #{key}\n", parts: 2)
      [block | _] = String.split(rest, ~r/\n  [a-z_]+:\n/, parts: 2)
      assert block =~ "id: churn"
      assert block =~ "bash scripts/release_pr_churn.sh"
      assert block =~ "fetch-depth: 0"

      [_, after_classify] = String.split(block, "bash scripts/release_pr_churn.sh", parts: 2)
      steps = String.split(after_classify, ~r/\n      - name: /) |> tl()
      assert steps != []

      for step <- steps do
        assert step =~ "steps.churn.outputs.churn_only != 'true'",
               "#{key} step after the classifier must be skippable: #{hd(String.split(step, "\n"))}"
      end
    end

    # The next-toolchain row is already excluded from pull_request entirely.
    assert adv =~ "if: github.event_name != 'pull_request'"
  end

  test "the publish gate still self-heals on the tagged SHA and reads full lanes" do
    publish = File.read!(@publish)
    assert publish =~ "ensure-live-ci-runs:"
    assert publish =~ "const WORKFLOWS = ['ci.yml'];"
    assert publish =~ "WORKFLOWS.push('advisory-matrix.yml')"
    assert publish =~ "job.conclusion === 'skipped'"
    assert publish =~ "createWorkflowDispatch"
    # The publish workflow itself never consults the PR-only classifier.
    refute publish =~ "release_pr_churn"
  end

  test "the classifier allowlist excludes pin syncs, publish summaries and workflows" do
    script = File.read!(@script)

    allow =
      script
      |> String.split("ALLOWED_FILES=(", parts: 2)
      |> List.last()
      |> String.split(")", parts: 2)
      |> hd()

    refute allow =~ "README"
    refute allow =~ ".planning"
    refute allow =~ ".github"
    refute allow =~ "docs/"
  end
end
