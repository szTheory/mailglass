defmodule Mailglass.Scripts.DepDriftWorkflowContractTest do
  use ExUnit.Case, async: true

  @path Path.expand("../../.github/workflows/dep-drift.yml", __DIR__)
  @source File.read!(@path)

  test "runs nightly outside the release-please and advisory windows, plus on demand" do
    assert @source =~ ~s|cron: "17 3 * * *"|
    assert @source =~ "workflow_dispatch:"
    refute @source =~ "pull_request"
    refute @source =~ "push:"
    refute @source =~ ~s|"44 0 * * *"|
  end

  test "is least privilege: read-only by default, issues:write on the one job only" do
    [top, jobs] = String.split(@source, "\njobs:\n", parts: 2)
    assert top =~ "permissions:\n  contents: read\n"
    refute top =~ ": write"
    assert jobs =~ "    permissions:\n      contents: read\n      issues: write\n"
    assert length(Regex.scan(~r/: write/, @source)) == 1
    assert @source =~ "timeout-minutes: 30"
  end

  test "every action is pinned to a full commit SHA" do
    uses = Regex.scan(~r/^\s+uses: (\S+)/m, @source, capture: :all_but_first) |> List.flatten()
    assert uses != []
    for u <- uses, do: assert(u =~ ~r/@[0-9a-f]{40}$/, "#{u} is not SHA-pinned")
  end

  test "checks the hex audit and every lockfile directory" do
    assert @source =~ "mix mailglass.audit --kind hex"
    assert @source =~ "scripts/ci_audit_annotate.sh"
    assert @source =~ "mix deps.get --check-locked"

    assert @source =~
             "for dir in . mailglass_admin mailglass_inbound reference/host_app reference/demo_app; do"
  end

  test "keeps exactly one ci-drift issue and closes it when green" do
    assert @source =~ "const label = 'ci-drift'"
    assert @source =~ "createLabel"
    assert @source =~ "labels: label"
    assert @source =~ "state: 'closed'"
    assert @source =~ "if: always() && steps.drift.outputs.failed != ''"
    assert @source =~ "chore(deps)"
    assert @source =~ "advisory \\`${id}\\` affects \\`${pkg}\\` ${version}"
    # create only when no open ci-drift issue exists
    assert @source =~ "if (existing)"
  end
end
