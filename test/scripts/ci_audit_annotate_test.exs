defmodule Mailglass.Scripts.CIAuditAnnotateTest do
  use ExUnit.Case, async: true

  @repo_root Path.expand("../..", __DIR__)

  test "audit failures emit one annotation and keep the exit code" do
    {out, status} =
      System.cmd("bash", ["scripts/test_ci_audit_annotate.sh"],
        cd: @repo_root,
        stderr_to_stdout: true
      )

    assert status == 0, out
    assert out =~ "ci_audit_annotate: ok"
  end

  test "Hex Audit and Deps Audit steps run through the annotator" do
    ci = File.read!(Path.join(@repo_root, ".github/workflows/ci.yml"))

    assert ci =~
             ~s(run: bash scripts/ci_audit_annotate.sh "Hex Audit" mix mailglass.audit --kind hex)

    assert ci =~
             ~s(run: bash scripts/ci_audit_annotate.sh "Deps Audit" mix mailglass.audit --kind deps)
  end
end
