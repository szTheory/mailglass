defmodule Mailglass.Scripts.ReleasePolicyContractTest do
  # Wrapper tests invoke Mix in subprocesses, which contend for the shared build
  # directory when this module runs concurrently with the rest of the suite.
  use ExUnit.Case, async: false

  @repo_root Path.expand("../..", __DIR__)
  @expected_tags Path.join(@repo_root, "scripts/release_policy_expected_tags.sh")
  @content_digest Path.join(@repo_root, "scripts/release_policy_content_digest.sh")
  @validate_target Path.join(@repo_root, "scripts/release_policy_validate_target.sh")
  @release_please Path.join(@repo_root, ".github/workflows/release-please.yml")
  @release_please_config Path.join(@repo_root, "release-please-config.json")
  @publish Path.join(@repo_root, ".github/workflows/publish-hex.yml")

  test "release history uses the protected post-baseline boundary" do
    config = @release_please_config |> File.read!() |> Jason.decode!()
    boundary = config["last-release-sha"]

    refute Map.has_key?(config, "bootstrap-sha")
    assert boundary == "c72721f8c041b8419711267291d3d70a8a0ff1c2"
    assert boundary =~ ~r/^[0-9a-f]{40}$/
  end

  test "captured target deterministically selects the exact three-package candidate tags" do
    in_tmp(fn dir ->
      manifest = write_json(dir, "manifest.json", %{"." => "9.9.9", "mailglass_inbound" => "8.8.8"})

      target =
        write_json(dir, "target.json", %{
          "schema_version" => 1,
          "status" => "captured",
          "package_set" => ["mailglass", "mailglass_admin", "mailglass_inbound"],
          "baselines" => %{
            "mailglass" => "2.4.0",
            "mailglass_admin" => "2.4.0",
            "mailglass_inbound" => "2.1.1"
          },
          "candidate_versions" => %{
            "mailglass" => "2.5.0",
            "mailglass_admin" => "2.5.0",
            "mailglass_inbound" => "2.2.0"
          },
          "required_evidence_identifiers" => evidence("2.4.0", "2.4.0", "2.1.1"),
          "proposal_identity" => %{
            "head_sha" => String.duplicate("a", 40),
            "source_sha" => String.duplicate("b", 40)
          },
          "publishable_content" => %{
            "algorithm" => "sha256",
            "digest" => String.duplicate("c", 64),
            "excludes" => [".planning/release-target.json"]
          },
          "final_identity" => %{"tag_sha" => nil},
          "states" => %{
            "capture" => "captured",
            "authorization" => "unauthorized",
            "publication" => "not_started"
          }
        })

      assert {"mailglass-v2.5.0\nmailglass_admin-v2.5.0\nmailglass_inbound-v2.2.0\n", 0} =
               run(@expected_tags, [manifest, target])
    end)
  end

  test "manifest fallback is deterministic and invalid release inputs fail closed" do
    in_tmp(fn dir ->
      manifest =
        write_json(dir, "manifest.json", %{
          "." => "1.2.3",
          "mailglass_admin" => "1.2.3",
          "mailglass_inbound" => "4.5.6"
        })

      assert {"mailglass-v1.2.3\nmailglass_admin-v1.2.3\nmailglass_inbound-v4.5.6\n", 0} =
               run(@expected_tags, [manifest])

      for target <- [
            %{
              "schema_version" => 1,
              "status" => "captured",
              "package_set" => [],
              "baselines" => %{}
            },
            %{
              "schema_version" => 1,
              "status" => "captured",
              "package_set" => ["unknown"],
              "baselines" => %{}
            }
          ] do
        path = write_json(dir, "bad-target.json", target)
        assert {_output, status} = run(@expected_tags, [manifest, path])
        assert status != 0
      end

      empty = write_json(dir, "empty.json", %{})
      assert {_output, status} = run(@expected_tags, [empty])
      assert status != 0
    end)
  end

  test "manifest rejects divergent linked core and admin versions" do
    in_tmp(fn dir ->
      manifest =
        write_json(dir, "manifest.json", %{
          "." => "1.2.3",
          "mailglass_admin" => "1.2.4",
          "mailglass_inbound" => "4.5.6"
        })

      assert {_output, status} = run(@expected_tags, [manifest])
      assert status != 0
    end)
  end

  @tag timeout: 180_000
  test "target validation accepts only source-matching exact candidate tags" do
    in_tmp(fn dir ->
      File.mkdir_p!(Path.join(dir, "mailglass_admin"))
      File.mkdir_p!(Path.join(dir, "mailglass_inbound"))
      File.write!(Path.join(dir, "mix.exs"), "  @version \"2.4.0\"\n")
      File.write!(Path.join(dir, "mailglass_admin/mix.exs"), "  @version \"2.4.0\"\n")
      File.write!(Path.join(dir, "mailglass_inbound/mix.exs"), "  @version \"2.1.1\"\n")

      write_json(dir, ".release-please-manifest.json", %{
        "." => "2.4.0",
        "mailglass_admin" => "2.4.0",
        "mailglass_inbound" => "2.1.1"
      })

      target =
        write_json(dir, "target.json", %{
          "schema_version" => 1,
          "status" => "captured",
          "package_set" => ["mailglass", "mailglass_admin", "mailglass_inbound"],
          "baselines" => %{
            "mailglass" => "2.4.0",
            "mailglass_admin" => "2.4.0",
            "mailglass_inbound" => "2.1.1"
          },
          "candidate_versions" => %{
            "mailglass" => "2.5.0",
            "mailglass_admin" => "2.5.0",
            "mailglass_inbound" => "2.2.0"
          },
          "required_evidence_identifiers" => evidence("2.4.0", "2.4.0", "2.1.1"),
          "proposal_identity" => %{
            "head_sha" => String.duplicate("a", 40),
            "source_sha" => String.duplicate("b", 40)
          },
          "publishable_content" => %{
            "algorithm" => "sha256",
            "digest" => String.duplicate("c", 64),
            "excludes" => [".planning/release-target.json"]
          },
          "final_identity" => %{"tag_sha" => nil},
          "states" => %{
            "capture" => "captured",
            "authorization" => "unauthorized",
            "publication" => "not_started"
          }
        })

      File.write!(Path.join(dir, "mix.exs"), "  @version \"2.5.0\"\n")
      File.write!(Path.join(dir, "mailglass_admin/mix.exs"), "  @version \"2.5.0\"\n")
      File.write!(Path.join(dir, "mailglass_inbound/mix.exs"), "  @version \"2.2.0\"\n")

      write_json(dir, ".release-please-manifest.json", %{
        "." => "2.5.0",
        "mailglass_admin" => "2.5.0",
        "mailglass_inbound" => "2.2.0"
      })

      for tag <- ["mailglass-v2.5.0", "mailglass_admin-v2.5.0", "mailglass_inbound-v2.2.0"] do
        assert {output, 0} = run(@validate_target, [target, tag, dir])
        assert output =~ "active=true\ncore=2.5.0\nadmin=2.5.0\ninbound=2.2.0\n"
      end

      assert {output, status} = run(@validate_target, [target, "mailglass_inbound-v2.2.1", dir])
      assert status != 0
      refute output =~ "active=true"
      refute output =~ "core=2.5.0"

      File.write!(Path.join(dir, "mailglass_inbound/mix.exs"), "  @version \"2.1.0\"\n")
      assert {output, status} = run(@validate_target, [target, "mailglass-v2.5.0", dir])
      assert status != 0
      refute output =~ "active=true"
      refute output =~ "core=2.5.0"

      # Protected pre-merge validation consumes an authorized control target.
      # Even a structurally valid target cannot substitute forged versions for
      # the versions present in the exact proposal checkout.
      File.write!(Path.join(dir, "mailglass_inbound/mix.exs"), "  @version \"2.2.0\"\n")

      authorized =
        target
        |> File.read!()
        |> Jason.decode!()
        |> Map.put("status", "authorized")
        |> put_in(["states", "authorization"], "authorized")

      authorized_target = write_json(dir, "authorized-target.json", authorized)

      assert {_output, 0} =
               run(@validate_target, [authorized_target, "mailglass-v2.5.0", dir])

      forged =
        put_in(authorized["candidate_versions"], %{
          "mailglass" => "2.5.1",
          "mailglass_admin" => "2.5.1",
          "mailglass_inbound" => "2.2.1"
        })

      forged_target = write_json(dir, "forged-target.json", forged)

      assert {forged_output, forged_status} =
               run(@validate_target, [forged_target, "mailglass-v2.5.1", dir])

      assert forged_status != 0
      refute forged_output =~ "active=true"

      write_json(dir, ".release-please-manifest.json", %{
        "." => "99.0.0",
        "mailglass_admin" => "99.0.0",
        "mailglass_inbound" => "98.0.0"
      })

      assert {manifest_output, manifest_status} =
               run(@validate_target, [authorized_target, "mailglass-v2.5.0", dir])

      assert manifest_status != 0
      refute manifest_output =~ "active=true"
    end)
  end

  test "legacy recovery tag without the versioned validator uses the fail-closed inline contract" do
    step = extract_step_script!(File.read!(@publish), "Validate automated release target")

    in_tmp(fn dir ->
      File.mkdir_p!(Path.join(dir, ".planning"))
      File.mkdir_p!(Path.join(dir, "mailglass_admin"))
      File.mkdir_p!(Path.join(dir, "mailglass_inbound"))
      File.write!(Path.join(dir, "mix.exs"), "  @version \"2.4.0\"\n")
      File.write!(Path.join(dir, "mailglass_admin/mix.exs"), "  @version \"2.4.0\"\n")
      File.write!(Path.join(dir, "mailglass_inbound/mix.exs"), "  @version \"2.1.1\"\n")

      write_json(dir, ".planning/release-target.json", %{
        "status" => "active",
        "packages" => %{
          "mailglass" => "2.4.0",
          "mailglass_admin" => "2.4.0",
          "mailglass_inbound" => "2.1.1"
        }
      })

      refute File.exists?(Path.join(dir, "scripts/release_policy_validate_target.sh"))
      output = Path.join(dir, "github-output")

      assert {message, 0} =
               System.cmd("bash", ["-c", step],
                 cd: dir,
                 env: [{"RELEASE_REF", "mailglass-v2.4.0"}, {"GITHUB_OUTPUT", output}],
                 stderr_to_stdout: true
               )

      assert message == ""
      assert File.read!(output) =~ "authorized=false"

      assert {message, 0} =
               System.cmd("bash", ["-c", step],
                 cd: dir,
                 env: [
                   {"RELEASE_REF", "mailglass_inbound-v2.1.1"},
                   {"GITHUB_OUTPUT", Path.join(dir, "rejected-output")}
                 ],
                 stderr_to_stdout: true
               )

      assert message == ""
    end)
  end

  test "workflows delegate only pure decisions and preserve release effects inline" do
    release = File.read!(@release_please)
    publish = File.read!(@publish)

    assert release =~ "scripts/release_policy_expected_tags.sh"
    assert publish =~ "scripts/release_policy_validate_target.sh"
    refute release =~ "to_entries[]"

    assert publish =~ "release:\n    types: [published]"
    # Owner decision 2026-12-10: no manual publish approval, so no environment.
    refute publish =~ ~r/^\s+environment:/m
    assert publish =~ "HEX_API_KEY: ${{ secrets.HEX_API_KEY }}"
    assert publish =~ "mix hex.publish"
    assert release =~ "googleapis/release-please-action@"
    assert release =~ "RELEASE_PLEASE_PAT"

    for script <- [@expected_tags, @validate_target] do
      source = File.read!(script)
      refute source =~ ~r/\bgh\s/
      refute source =~ "secrets."
      refute source =~ "mix hex.publish"
      assert source =~ "Mailglass.ReleasePolicy.cli"
    end

    broken =
      String.replace(release, "scripts/release_policy_expected_tags.sh", "true", global: true)

    refute broken =~ "scripts/release_policy_expected_tags.sh"
  end

  test "release preparation is proposal-only and disarms ordinary auto-merge" do
    release = File.read!(@release_please)

    assert release =~ "skip-github-release: ${{ github.event.inputs.candidate_digest == '' }}"
    assert release =~ "steps.release.outputs.prs"
    assert release =~ "proposal/source identity"
    assert release =~ "publishable-content digest"
    assert release =~ "Disarmed ordinary auto-merge"
    refute release =~ "gh pr merge \"$number\" --auto --squash"

    assert step_precedes?(
             release,
             "Set up OTP + Elixir for policy",
             "Detect already-tagged release PR"
           )

    assert step_precedes?(release, "Install deps for policy", "Detect already-tagged release PR")
  end

  test "one deterministic digest binds exactly the three Hex package whitelists" do
    in_tmp(fn dir ->
      tracked = %{
        "mix.exs" => "core project",
        "lib/mailglass.ex" => "core lib v1",
        "guides/getting-started.md" => "core guide",
        "mailglass_admin/mix.exs" => "admin project",
        "mailglass_admin/lib/mailglass_admin.ex" => "admin lib v1",
        "mailglass_admin/priv/static/app.css" => "admin static v1",
        "mailglass_inbound/mix.exs" => "inbound project",
        "mailglass_inbound/lib/mailglass_inbound.ex" => "inbound lib v1",
        ".planning/release-target.json" => "planning v1",
        "test/release_test.exs" => "test v1",
        ".github/workflows/release.yml" => "workflow v1"
      }

      Enum.each(tracked, fn {path, body} ->
        full_path = Path.join(dir, path)
        File.mkdir_p!(Path.dirname(full_path))
        File.write!(full_path, body)
      end)

      git!(dir, ["init", "-q"])
      git!(dir, ["config", "user.email", "release-policy@example.test"])
      git!(dir, ["config", "user.name", "Release Policy Test"])
      git!(dir, ["add", "."])
      git!(dir, ["commit", "-qm", "baseline"])

      assert {baseline, 0} = run(@content_digest, ["--repo", dir])
      baseline = String.trim(baseline)
      assert baseline =~ ~r/^[0-9a-f]{64}$/
      assert {^baseline <> "\n", 0} = run(@content_digest, ["--repo", dir])

      included_paths = [
        "lib/mailglass.ex",
        "mailglass_admin/lib/mailglass_admin.ex",
        "mailglass_admin/priv/static/app.css",
        "mailglass_inbound/lib/mailglass_inbound.ex"
      ]

      last_digest =
        Enum.reduce(included_paths, baseline, fn path, previous_digest ->
          File.write!(Path.join(dir, path), "#{path} changed")
          git!(dir, ["add", path])
          git!(dir, ["commit", "-qm", "change #{path}"])
          assert {digest, 0} = run(@content_digest, ["--repo", dir])
          digest = String.trim(digest)
          refute digest == previous_digest
          digest
        end)

      for path <- [
            ".planning/release-target.json",
            "test/release_test.exs",
            ".github/workflows/release.yml"
          ] do
        File.write!(Path.join(dir, path), "#{path} changed")
      end

      git!(dir, ["add", "."])
      git!(dir, ["commit", "-qm", "change non-package files"])
      assert {excluded_digest, 0} = run(@content_digest, ["--repo", dir])
      assert String.trim(excluded_digest) == last_digest
    end)
  end

  test "proposal mode bypasses historical tag recovery while protected dispatch requires exact authorization" do
    release = File.read!(@release_please)
    protected = extract_step_script!(release, "Validate protected exact candidate dispatch")

    assert release =~ "candidate_digest:"
    assert release =~ "ref: refs/heads/main"
    assert release =~ "fetch-depth: 0"
    assert release =~ "Validate protected exact candidate dispatch"
    assert protected =~ "git fetch --no-tags origin main:refs/remotes/origin/main"
    assert protected =~ "current_main_sha=$(git rev-parse origin/main)"
    assert protected =~ "[ \"$(git rev-parse HEAD)\" = \"$current_main_sha\" ]"
    assert protected =~ "control_target=$(mktemp)"

    assert protected =~
             "cp \"$control_root/.planning/release-target.json\" \"$control_target\""

    assert protected =~ "validate-protected-dispatch \"$control_target\""

    assert release =~
             "candidate_digest=$(awk -F= '$1 == \"candidate_digest\" {print $2}' \"$policy\")"

    assert release =~ "content_digest=$(awk -F= '$1 == \"content_digest\" {print $2}' \"$policy\")"
    assert release =~ "[ \"$candidate_digest\" = \"$CANDIDATE_DIGEST\" ]"
    assert protected =~ "[ \"$base\" = \"$source_sha\" ]"
    refute protected =~ "[ \"$base\" = \"$current_main_sha\" ]"
    assert protected =~ "gh pr checks \"$number\" --required"
    assert protected =~ "git merge-base --is-ancestor \"$source_sha\" \"$current_main_sha\""
    assert protected =~ ~s(control_root="$GITHUB_WORKSPACE/trusted-control")
    assert protected =~ "git worktree add --detach \"$candidate_root\" \"$proposal_head\""

    assert protected =~
             "\"$control_root/scripts/release_policy_content_digest.sh\" --repo \"$candidate_root\""

    refute protected =~ "git checkout --detach \"$proposal_head\""
    assert release =~ "[ \"$actual_digest\" = \"$content_digest\" ]"
    assert release =~ "[ \"$(jq -er 'length' <<<\"$prs\")\" -eq 1 ]"
    assert release =~ "[ \"$merged_digest\" = \"$CONTENT_DIGEST\" ]"
    assert release =~ "echo \"merge_tree_verified=true\" >> \"$GITHUB_OUTPUT\""
    assert release =~ "--match-head-commit \"$PROPOSAL_HEAD\""

    assert release =~
             "validate-protected-dispatch .planning/release-target.json \"$CANDIDATE_DIGEST\" >/dev/null"

    assert release =~ "Compile policy runtime"
    refute release =~ "cat \"$policy\" >> \"$GITHUB_OUTPUT\""
    assert release =~ "Protected exact candidate dispatch may merge only the validated release PR"
    assert release =~ "GH_TOKEN: ${{ secrets.RELEASE_PLEASE_PAT }}"
    assert release =~ "gh pr merge \"$NUMBER\" --admin --squash"
    assert release =~ "steps.protected-dispatch.outputs.authorized == 'true'"
    assert release =~ "steps.protected-merge.outcome == 'success'"
    assert release =~ "steps.protected-merge.outputs.merge_tree_verified == 'true'"
    refute release =~ "gh pr merge \"$number\" --auto --squash"
    refute release =~ "gh pr merge \"$NUMBER\" --auto"
    assert release =~ "scripts/release_policy_content_digest.sh"
    assert protected =~ "authorized-versions \"$control_target\""

    assert protected =~
             "\"$control_root/scripts/release_policy_validate_target.sh\" \"$control_target\" \"mailglass-v${core}\" \"$candidate_root\""

    assert protected =~ "core=$core"
    assert protected =~ "admin=$admin"
    assert protected =~ "inbound=$inbound"
    refute protected =~ "validate-protected-dispatch .planning/release-target.json"
    refute protected =~ "branches/main/protection/required_status_checks"
    refute release =~ "git ls-files -z"
  end

  test "proposal capture runs after synchronization and is the sole release-target policy path" do
    release = File.read!(@release_please)

    capture =
      extract_step_script!(release, "Capture Release Please proposal identity without activation")

    assert step_precedes?(
             release,
             "Sync sibling package -> mailglass dep pin on release-please branch",
             "Capture Release Please proposal identity without activation"
           )

    assert release =~ "gh pr list --head release-please--branches--main"
    assert release =~ "proposal-candidate.json"
    assert release =~ "Upload sanitized release proposal candidate"
    assert release =~ "release-proposal-candidate-${{ github.run_id }}"
    assert release =~ "retention-days: 30"
    assert release =~ "id: capture-proposal"
    assert release =~ "captured=true"
    assert release =~ "steps.capture-proposal.outputs.captured == 'true'"
    assert capture =~ "git checkout --detach \"$source_sha\""
    assert capture =~ "mix deps.get"
    assert capture =~ "mix compile"
    assert capture =~ "git worktree add --detach \"$candidate_root\" \"$proposal_head\""

    assert capture =~
             "digest=$(scripts/release_policy_content_digest.sh --repo \"$candidate_root\")"

    assert capture =~ "source_target=$(mktemp)"
    assert capture =~ "git show \"$source_sha\":.planning/release-target.json > \"$source_target\""
    assert capture =~ "capture-candidate \"$inactive_target\" \"$candidate_root\""
    assert capture =~ "capture_from_inactive_target \"$source_target\""
    assert capture =~ "captured|authorized)"

    assert capture =~
             "recorded_source_sha=$(jq -er '.proposal_identity.source_sha' \"$source_target\")"

    assert capture =~ "git merge-base --is-ancestor \"$recorded_source_sha\" \"$source_sha\""
    assert capture =~ "[ \"$proposal_head\" = \"$recorded_head\" ]"

    assert capture =~
             "scripts/release_policy_validate_target.sh \"$source_target\" \"mailglass-v${core}\" \"$candidate_root\""

    assert capture =~ "jq -e '{candidate_versions, proposal_identity, publishable_content}'"

    assert appears_before?(
             capture,
             "git show \"$source_sha\":.planning/release-target.json",
             "git checkout --detach \"$source_sha\""
           )

    refute capture =~ "git checkout --detach \"$proposal_head\""
    assert appears_before?(capture, "mix compile", "capture-candidate")

    refute capture =~ "capture-candidate .planning/release-target.json"
    refute release =~ "release_packages=$(jq"
    refute release =~ "Phase 148 must publish exactly"
  end

  test "capture control self-heals a stranded ledger through the non-authorizing close-out wrapper" do
    release = File.read!(@release_please)

    capture =
      extract_step_script!(release, "Capture Release Please proposal identity without activation")

    assert capture =~
             "scripts/release_policy_close_out.sh --target \"$source_target\" --repo \"$GITHUB_WORKSPACE\""

    refute capture =~
             "release_policy_close_out.sh --target \"$source_target\" --repo \"$GITHUB_WORKSPACE\" --write"

    refute Regex.match?(~r/release_policy_close_out\.sh[^\n]*--write/, capture)

    assert capture =~ "release_target_closed_out"
    assert capture =~ "closed_out=false"
    assert capture =~ "closed_out=true"

    # The `completed)` branch is no longer an unconditional block: it must
    # attempt the self-heal before falling back to the existing dead end.
    [_before, completed_branch] = String.split(capture, "completed)\n", parts: 2)
    [completed_body | _] = String.split(completed_branch, "\n            *)", parts: 2)
    assert completed_body =~ "attempt_close_out"
    assert completed_body =~ "release_target_completed"

    # The two capture-candidate call sites (the natural inactive branch and
    # the self-heal) must share one function, not duplicate the invocation.
    assert capture =~ "capture_from_inactive_target() {"
    assert capture =~ "capture_from_inactive_target \"$source_target\""
    assert capture =~ "capture_from_inactive_target \"$healed_target\""

    refute capture =~ "git push"
    refute capture =~ "git commit"
  end

  test "publish workflow requires a protected exact-digest dispatch and keeps live jobs inert" do
    publish = File.read!(@publish)
    validation = extract_step_script!(publish, "Validate automated release target")

    assert publish =~ "candidate_digest:"
    assert publish =~ "Protected candidate digest"
    assert publish =~ "use_control_sha_for_ci_recovery:"
    assert publish =~ "needs.prepublish-summary.outputs.authorized == 'true'"
    assert publish =~ "github.event.inputs.candidate_digest"
    refute publish =~ "false &&"
    assert publish =~ "mailglass_inbound"
    assert validation =~ "[ \"${PACKAGE:-}\" != all ]"
    assert validation =~ "protected release validation requires package=all"
    assert validation =~ ~s([ "${RELEASE_REF}" = "mailglass-v${core}" ])

    {package_guard, _} = :binary.match(validation, ~s(if [ "${PACKAGE:-}" != all ]))
    {captured_dry_run, _} = :binary.match(validation, "# A pretag rehearsal accepts")
    assert package_guard < captured_dry_run
  end

  test "dry-run remains credential-free and outside every protected publish environment" do
    publish = File.read!(@publish)

    for job <- ["publish-core", "publish-admin", "publish-inbound"] do
      block = extract_job!(publish, job)
      assert block =~ "github.event.inputs.dry_run != 'true'"
      assert block =~ "needs.approve-release.result == 'success'"
      assert block =~ "HEX_API_KEY: ${{ secrets.HEX_API_KEY }}"
    end

    # The automated checkpoint is itself unreachable on a dry run and binds no
    # environment (no manual approval, owner decision 2026-12-10).
    approve = extract_job!(publish, "approve-release")
    assert approve =~ "github.event.inputs.dry_run != 'true'"
    refute approve =~ "environment:"
    refute approve =~ "HEX_API_KEY"

    prepublish = extract_job!(publish, "prepublish-summary")
    refute prepublish =~ "environment: hex-publish"
    refute prepublish =~ "HEX_API_KEY"
    assert prepublish =~ "Compile policy runtime"
    assert prepublish =~ "Pre-publish check for mailglass"
    assert prepublish =~ "Pre-publish check for mailglass_admin"
    assert prepublish =~ "Pre-publish check for mailglass_inbound"
    assert prepublish =~ "validate-captured-dispatch"
    assert prepublish =~ "git -C \"$control_root\" fetch --no-tags origin main"
    assert prepublish =~ ~s(control_target="$control_root/.planning/release-target.json")
    assert prepublish =~ "scripts/release_policy_content_digest.sh"
    assert prepublish =~ "pretag=true"

    assert prepublish =~
             "[ \"$(git -C \"$candidate_root\" rev-parse HEAD)\" = \"$proposal_head\" ]"

    assert prepublish =~ "[ \"$actual_digest\" = \"$content_digest\" ]"

    assert prepublish =~
             "\"$control_root/scripts/release_policy_validate_target.sh\" \"$captured_target\" \"mailglass-v${core}\" \"$candidate_root\""

    assert prepublish =~ "tag_sha=%s"
    assert prepublish =~ ~s("$proposal_head")
    refute prepublish =~ "git ls-files -z"
  end

  test "publish decisions execute only protected-main controls and require exactly three pinned tags" do
    publish = File.read!(@publish)
    prepublish = extract_job!(publish, "prepublish-summary")
    validation = extract_step_script!(publish, "Validate automated release target")

    assert prepublish =~ "- name: Checkout protected main release controls"
    assert prepublish =~ "ref: refs/heads/main"
    assert prepublish =~ "path: trusted-control"
    assert prepublish =~ "version-file: trusted-control/.tool-versions"
    assert prepublish =~ "working-directory: trusted-control"

    assert validation =~ ~s(control_root="$GITHUB_WORKSPACE/trusted-control")
    assert validation =~ ~s(candidate_root="$GITHUB_WORKSPACE")

    assert validation =~
             "[ \"$(git -C \"$control_root\" rev-parse HEAD)\" = \"$(git -C \"$control_root\" rev-parse origin/main)\" ]"

    assert validation =~ "$control_root/scripts/release_policy_content_digest.sh"
    assert validation =~ "$control_root/scripts/release_policy_validate_target.sh"
    assert validation =~ "$control_root/scripts/release_policy_expected_tags.sh"
    assert validation =~ "expected_tags_text=$("
    assert validation =~ "mapfile -t expected_tags <<<\"$expected_tags_text\""
    assert validation =~ "[ \"${#expected_tags[@]}\" -eq 3 ]"
    refute validation =~ "done < <("

    # The candidate checkout is data. It must never supply executable policy.
    refute Regex.match?(~r/^mix run .*scripts\/release_policy\.exs/m, validation)
    refute Regex.match?(~r/^scripts\/release_policy_/m, validation)
  end

  test "the read-only CI gate binds dry-run and live inspection to the validated immutable SHA" do
    publish = File.read!(@publish)
    validation = extract_step_script!(publish, "Validate automated release target")
    gate = extract_job!(publish, "gate-ci-green")

    assert gate =~ "EXPECTED_SHA: ${{ needs.prepublish-summary.outputs.ci_sha }}"
    assert gate =~ "RELEASE_REF: ${{ needs.prepublish-summary.outputs.ci_ref }}"
    assert gate =~ "!/^[0-9a-f]{40}$/.test(expected)"
    assert gate =~ "commit.data.sha !== expected"
    assert validation =~ ~s([ "${USE_CONTROL_SHA_FOR_CI_RECOVERY:-false}" = true ])

    assert validation =~
             "git -C \"$control_root\" merge-base --is-ancestor \"$tag_sha\" \"$ci_sha\""

    assert validation =~
             "release_policy_content_digest.sh\" --repo \"$control_root\" --ref \"$ci_sha\""

    assert validation =~ ~s([ "$recovery_digest" = "$content_digest" ])
    assert validation =~ "ci_sha=%s"
    assert validation =~ "ci_ref=%s"
    assert gate =~ "USE_CONTROL_SHA_FOR_CI_RECOVERY"
    assert gate =~ "RELEASE_TAG"
    refute gate =~ "EXPECTED_LIVE_SHA"
    refute gate =~ "DRY_RUN_INPUT"
    refute gate =~ "process.env.DRY_RUN_INPUT !== 'true'"
  end

  defp run(script, args), do: System.cmd("bash", [script | args], stderr_to_stdout: true)

  defp git!(dir, args) do
    assert {_output, 0} = System.cmd("git", ["-C", dir | args], stderr_to_stdout: true)
  end

  defp appears_before?(source, first, second) do
    with {first_at, _} <- :binary.match(source, first),
         {second_at, _} <- :binary.match(source, second) do
      first_at < second_at
    else
      :nomatch -> false
    end
  end

  defp extract_step_script!(source, name) do
    marker = "      - name: #{name}\n"
    [_before, rest] = String.split(source, marker, parts: 2)
    [block | _] = String.split(rest, ~r/\n      - name:/, parts: 2)
    [_before_run, script] = String.split(block, "        run: |\n", parts: 2)

    script
    |> String.split("\n")
    |> Enum.map_join("\n", &String.replace_prefix(&1, "          ", ""))
  end

  defp write_json(dir, name, value) do
    path = Path.join(dir, name)
    File.write!(path, Jason.encode!(value))
    path
  end

  defp evidence(core, admin, inbound) do
    packages = %{"mailglass" => core, "mailglass_admin" => admin, "mailglass_inbound" => inbound}

    %{
      "hex_package_endpoints" =>
        Map.new(packages, fn {package, _} -> {package, "https://hex.pm/api/packages/#{package}"} end),
      "hex_release_endpoints" =>
        Map.new(packages, fn {package, version} ->
          {package, "https://hex.pm/api/packages/#{package}/releases/#{version}"}
        end),
      "hex_release_checksums" =>
        Map.new(packages, fn {package, _} -> {package, String.duplicate("d", 64)} end),
      "historical_tag" => "mailglass-v#{core}",
      "historical_tag_sha" => String.duplicate("e", 40)
    }
  end

  defp in_tmp(fun) do
    dir = Path.join(System.tmp_dir!(), "release-policy-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)

    try do
      fun.(dir)
    after
      File.rm_rf!(dir)
    end
  end

  defp step_precedes?(source, first, second) do
    {first_index, _} = :binary.match(source, "- name: #{first}")
    {second_index, _} = :binary.match(source, "- name: #{second}")
    first_index < second_index
  end

  defp extract_job!(source, job_name) do
    marker = "  #{job_name}:\n"
    [_before, rest] = String.split(source, marker, parts: 2)
    [block | _] = String.split(rest, ~r/^  [a-z][a-z0-9-]*:$/m, parts: 2)
    block
  end
end
