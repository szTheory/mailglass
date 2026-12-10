defmodule Mailglass.DocsContractTest do
  use ExUnit.Case, async: true

  # Completing milestone v2.7 moves the Phase 164 directory into
  # `.planning/milestones/v2.7-phases/`. These documents are byte-identical either
  # side of that move, so the guide contract follows it instead of going red when the
  # milestone it documents is archived.
  @phase_164_dir Mailglass.TestSupport.PhaseArtifacts.relative!(
                   File.cwd!(),
                   ".planning/phases/164-repository-truth-reconciliation-and-closeout"
                 )
  import Mailglass.DocsHelpers

  describe "README.md contract" do
    test "current package compatibility guidance is derived from every package manifest" do
      core_version = package_major_minor!("mix.exs")
      admin_version = package_major_minor!("mailglass_admin/mix.exs")
      inbound_version = package_major_minor!("mailglass_inbound/mix.exs")

      root_guidance = current_compatibility_section!(File.read!("README.md"), "README.md")

      assert dependency_constraint!(root_guidance, "mailglass", "README.md") == core_version
      assert dependency_constraint!(root_guidance, "mailglass_admin", "README.md") == admin_version

      assert dependency_constraint!(root_guidance, "mailglass_inbound", "README.md") ==
               inbound_version

      admin_guidance =
        current_compatibility_section!(
          File.read!("mailglass_admin/README.md"),
          "mailglass_admin/README.md"
        )

      assert dependency_constraint!(admin_guidance, "mailglass", "mailglass_admin/README.md") ==
               core_version

      assert dependency_constraint!(admin_guidance, "mailglass_admin", "mailglass_admin/README.md") ==
               admin_version

      inbound_guidance =
        current_compatibility_section!(
          File.read!("mailglass_inbound/README.md"),
          "mailglass_inbound/README.md"
        )

      assert dependency_constraint!(
               inbound_guidance,
               "mailglass_inbound",
               "mailglass_inbound/README.md"
             ) ==
               inbound_version

      assert dependency_constraint!(inbound_guidance, "mailglass", "mailglass_inbound/README.md") ==
               core_version
    end

    test "production operator guidance includes a production-capable admin dependency" do
      root = current_compatibility_section!(File.read!("README.md"), "README.md")
      admin = File.read!("mailglass_admin/README.md")
      admin_major_minor = package_major_minor!("mailglass_admin/mix.exs")

      assert root =~ ~s({:mailglass_admin, "~> #{admin_major_minor}"})
      refute root =~ ~s({:mailglass_admin, "~> #{admin_major_minor}", only:)

      assert admin =~ "Preview-only installation"
      assert admin =~ ~s({:mailglass_admin, "~> #{admin_major_minor}", only: :dev})
      assert admin =~ "Production operator installation"
      assert admin =~ ~s({:mailglass_admin, "~> #{admin_major_minor}"})
    end

    test "current contract labels track package manifest majors" do
      core_major = package_major_minor!("mix.exs") |> String.split(".") |> hd()
      admin_major = package_major_minor!("mailglass_admin/mix.exs") |> String.split(".") |> hd()
      inbound_major = package_major_minor!("mailglass_inbound/mix.exs") |> String.split(".") |> hd()
      readme = File.read!("README.md")
      admin = File.read!("mailglass_admin/README.md")
      maintaining = File.read!("MAINTAINING.md")

      assert readme =~ "canonical `v#{core_major}.x` contract"

      assert readme =~
               "current `v#{core_major}.x` compatibility, deprecation, and support-matrix policy with retained historical `1.x` promises"

      assert readme =~ "`mailglass`         | `v#{core_major}.x` contract"
      assert readme =~ "`mailglass_admin`   | Narrow `v#{admin_major}.x` admin contract"
      assert admin =~ "canonical `v#{admin_major}.x` admin surface"
      assert maintaining =~ "independent `#{inbound_major}.x` contract"
    end

    test "installation snippet targets the current stable surface" do
      blocks = extract_code_blocks("README.md")
      install_block = Enum.find(blocks, &(&1 =~ "mix mailglass.install"))

      assert install_block
      assert install_block =~ "mix ecto.migrate"
      refute Enum.any?(blocks, &String.contains?(&1, "mix verify.phase_07"))

      readme = File.read!("README.md")

      # The install snippet's `~> X.Y` pins must track the published version so a
      # copy-paste install always resolves. Dynamic (not hardcoded) so the pin
      # can never silently drift from @version — mirrors the inbound WR-01 test
      # at mailglass_inbound/test/mailglass_inbound/docs_contract_test.exs. core
      # + mailglass_admin are linked, so both pins match the core @version
      # major.minor. release-please's sed step bumps the README on the release PR.
      version = Mix.Project.config()[:version]
      [major, minor | _] = String.split(version, ".")
      expected_major_minor = "#{major}.#{minor}"

      for dep <- ["mailglass", "mailglass_admin"] do
        [_, major_minor] =
          Regex.run(~r/\{:#{dep},\s*"~>\s*(\d+\.\d+)/, readme) ||
            flunk("README is missing a `{:#{dep}, \"~> X.Y\"}` dep pin")

        assert major_minor == expected_major_minor,
               "README pins #{dep} to ~> #{major_minor} but the package version " <>
                 "is #{version} (expected ~> #{expected_major_minor})"
      end

      assert readme =~ "docs/api_stability.md"
      assert readme =~ "guides/compatibility-and-deprecations.md"
      assert readme =~ "guides/upgrading-to-v1_0.md"
      assert readme =~ "## Demo App"
      assert readme =~ "reference/demo_app"
      assert readme =~ "reference/host_app"
      assert readme =~ "maintained trust-proof baseline"
      assert readme =~ "**`mailglass_inbound`** (inbound routing; stable 2.0)"
      assert readme =~ "`mailglass_inbound` has its own stable `2.0` contract inventory"
      assert readme =~ "mailglass_inbound/docs/api_stability.md"
      assert readme =~ "independent package release line"
      assert readme =~ "`mailglass_inbound` | Stable `2.0` contract documented separately"
      refute readme =~ "v0.1 in development"
      refute readme =~ "v0.3 public surface"
      refute readme =~ "inbound routing; v0.5+"
      refute readme =~ "`mailglass_inbound` is outside the `v1.x` stability promise"
    end

    test "Quickstart snippet compiles" do
      blocks = extract_code_blocks("README.md")
      mailable_code = Enum.find(blocks, &(&1 =~ "defmodule MyApp.UserMailer"))

      assert mailable_code
      assert mailable_code =~ "|> to(user.email)"
      assert {:ok, _quoted} = Code.string_to_quoted(mailable_code)
    end

    test "Quickstart contains a config-first block before the deliver() example" do
      readme = File.read!("README.md")
      config_pos = :binary.match(readme, "config :mailglass")
      deliver_pos = :binary.match(readme, "Mailglass.deliver()")
      assert config_pos != :nomatch, "README Quickstart is missing a config :mailglass block"
      assert deliver_pos != :nomatch, "README Quickstart is missing a Mailglass.deliver() call"
      {config_offset, _} = config_pos
      {deliver_offset, _} = deliver_pos

      assert config_offset < deliver_offset,
             "config :mailglass block must appear before Mailglass.deliver() in the README"

      assert readme =~ "repo:"
      assert readme =~ "adapter:"
    end

    test "README mentions the shipped runtime routing terms without deferred-scope promises" do
      readme = File.read!("README.md")

      assert readme =~ "tenancy callbacks"
      assert readme =~ "adapter_ref"
      refute readme =~ "round-robin"
      refute readme =~ "failover"
    end

    test "admin README points to the canonical admin contract and excludes UI internals" do
      admin = File.read!("mailglass_admin/README.md")

      assert admin =~ "docs/operator-trust.md"
      assert admin =~ "docs/api_stability.md"
      assert admin =~ "docs/compatibility-and-deprecations.md"
      assert admin =~ "MailglassAdmin.Auth"
      assert admin =~ "Stable DOM/component/LiveView implementation APIs"
      assert admin =~ "does not fabricate new inbound messages"
      assert Regex.match?(~r/preview-pipeline confidence\s+only/i, admin)
      refute admin =~ "docker compose -f compose.demo.yml up demo"
      refute admin =~ "demo_browser_evidence.v1"
      refute admin =~ "{:mailglass, \"~> 0.1\"}"
      refute admin =~ "{:mailglass_admin, \"~> 0.1\"}"
      refute admin =~ "guaranteed client parity"
    end

    # Positive-only: the defect is an absence (an existing guide unlinked from
    # README.md), so there is no stale string to refute. Generalizing across
    # the wildcard means the next upgrade guide is covered automatically.
    test "every upgrade guide on disk is linked from README.md" do
      readme = File.read!("README.md")
      guides = Path.wildcard("guides/upgrading-*.md")

      refute guides == [],
             "Path.wildcard(\"guides/upgrading-*.md\") returned no upgrade guides — " <>
               "expected at least guides/upgrading-to-v1_0.md and guides/upgrading-to-v2_0.md"

      Enum.each(guides, fn path ->
        assert readme =~ path, "README.md does not link #{path}"
      end)
    end
  end

  describe "Task existence" do
    test "referenced tasks are available" do
      assert Mix.Task.get("mailglass.install")
      assert Mix.Task.get("mailglass.suppressions.resync")
      assert Mix.Task.get("mailglass.webhooks.prune")
      assert Mix.Task.get("mailglass.docs.check")
    end
  end

  describe "Guide contracts" do
    test "Phase 164 records installed-boundary proof without claiming terminal evidence" do
      validation =
        File.read!(Path.join(@phase_164_dir, "164-VALIDATION.md"))

      finalization =
        File.read!(Path.join(@phase_164_dir, "164-FINALIZATION.md"))

      for document <- [validation, finalization] do
        normalized = Regex.replace(~r/\s+/, document, " ")
        assert document =~ "/Users/jon/.local/bin/mailglass-finalize-phase"
        assert document =~ "7f57e1cd0aafe6d236624da98f7292e86e6de697"
        assert document =~ "ca760f78ab0901dbc537e20ec6c231314afffa7932dd8f1850f4935cabc8b7d9"
        assert document =~ "moving HEAD"
        assert document =~ "10, 20, and 24"
        assert document =~ "hostile retired extension"
        assert document =~ "Plans 164-21 through 164-24"
        assert normalized =~ "ordinary verification"
        assert normalized =~ "protected completion-metadata integration"
        assert normalized =~ "terminal finalization remains pending"
      end

      assert validation =~ "5 selected, 46 excluded, 0 failures"
      assert validation =~ "T-164-87"
      assert validation =~ "T-164-88"
      assert validation =~ "T-164-89"
      assert validation =~ "T-164-90"
      assert validation =~ "phase_164_installed_production_boundary"
    end

    @tag :phase_164_gap_reconciliation
    @tag :phase_164_ci_hermeticity
    test "Phase 164 validation maps every current finding to observed repair evidence" do
      validation =
        File.read!(Path.join(@phase_164_dir, "164-VALIDATION.md"))

      for token <- [
            "## Gap Reconciliation — Plans 164-29 through 164-34",
            "GR-29",
            "T-164-110",
            "T-164-113",
            "real installed tuple proof",
            "mix verify.phase_164.installed_boundary",
            "7 selected, 54 excluded, 0 failures",
            "GR-30",
            "T-164-114",
            "T-164-117",
            "phase_164_incomplete_authority_root",
            "3 selected, 25 excluded, 0 failures",
            "repository_truth: missing_ignore_subject",
            "GR-33",
            "T-164-125",
            "T-164-128",
            "exhaustive full-suite isolation",
            "mix verify.ci_lane_contract",
            "398 selected, 7 excluded, 0 failures",
            "1cfee7802de808f690fe5413b22a57e7ab802488",
            "f01859c551e6611d3bdd4dbae427cba3bc3d63e18fad7d74bbeeacf9953fffac",
            "Plan 164-27 prior provenance",
            "2c7cf25c4ac004df3f960a5e8cb37cf8aef68c97",
            "ca760f78ab0901dbc537e20ec6c231314afffa7932dd8f1850f4935cabc8b7d9"
          ] do
        assert validation =~ token,
               "164-VALIDATION.md is missing gap-reconciliation evidence #{inspect(token)}"
      end
    end

    @tag :phase_164_gap_reconciliation
    test "Phase 164 security supersedes the contradicted audit with observed mitigations" do
      security =
        File.read!(Path.join(@phase_164_dir, "164-SECURITY.md"))

      for token <- [
            "## Superseding Gap-Reconciliation Assessment",
            "T-164-110",
            "T-164-111",
            "T-164-112",
            "T-164-113",
            "T-164-114",
            "T-164-115",
            "T-164-116",
            "T-164-117",
            "T-164-118",
            "T-164-119",
            "T-164-120",
            "T-164-121",
            "T-164-122",
            "T-164-123",
            "T-164-124",
            "T-164-125",
            "T-164-126",
            "T-164-127",
            "T-164-128",
            "T-164-129",
            "T-164-130",
            "T-164-131",
            "T-164-132",
            "T-164-105",
            "required-CI host coupling",
            "T-164-106",
            "caller-selected repository authority",
            "T-164-107",
            "forged PATH/tools",
            "T-164-108",
            "unrelated installation OID",
            "T-164-109",
            "terminal no-later-write evidence",
            "phase_164_incomplete_authority_root",
            "phase_164_installed_production_boundary",
            "mix verify.ci_lane_contract",
            "repository-only CI",
            "controlled-host installation readiness",
            "T-164-SC",
            "accepted"
          ] do
        assert security =~ token,
               "164-SECURITY.md is missing superseding security evidence #{inspect(token)}"
      end
    end

    @tag :phase_164_gap_reconciliation
    test "Phase 164 validation and security keep terminal protected-main evidence pending" do
      documents =
        for name <- ["164-VALIDATION.md", "164-SECURITY.md"] do
          name
          |> then(
            &Path.join(
              @phase_164_dir,
              &1
            )
          )
          |> File.read!()
          |> then(&Regex.replace(~r/\s+/, &1, " "))
        end

      for document <- documents do
        assert document =~ "terminal protected-main evidence remains absent and pending"
        assert document =~ "ordinary verification"
        assert document =~ "protected completion metadata"
        refute document =~ "terminal finalization passed"
        refute document =~ "Phase 164 completed"
      end
    end

    @tag :phase_164_lifecycle_contract
    test "Phase 164 tracked authority authenticates exact history 01 through 44" do
      loader = File.read!("scripts/mailglass_finalize_phase_loader.mjs")
      shell = File.read!("scripts/finalize_phase_164.sh")

      records =
        for name <- ["164-VALIDATION.md", "164-FINALIZATION.md"] do
          File.read!(
            Path.join(
              @phase_164_dir,
              name
            )
          )
        end

      assert loader =~ "const TERMINAL_FIRST_PLAN = 1"
      assert loader =~ "const TERMINAL_LAST_PLAN = 44"
      assert shell =~ "terminal_first_plan=1"
      assert shell =~ "terminal_last_plan=44"

      for record <- records do
        assert record =~ "exact PLAN/SUMMARY pair set 01 through 44"
        refute record =~ "exact 01-24"
        refute record =~ "Plans 01-20 are the executed baseline"
      end
    end

    @tag :phase_164_lifecycle_contract
    test "Phase 164 records lock the terminal no-later-write lifecycle" do
      finalization =
        File.read!(Path.join(@phase_164_dir, "164-FINALIZATION.md"))
        |> then(&Regex.replace(~r/\s+/, &1, " "))

      for token <- [
            "164-44-SUMMARY.md exists before ordinary verification",
            "status: passed",
            "verified_implementation_sha",
            "only the four authorized completion metadata paths",
            "protected `main`",
            "attempt-1 normal push CI",
            "naturally produced attempt-1 scheduled evidence",
            "/Users/jon/.local/bin/mailglass-finalize-phase 164",
            "No summary, planning update, commit, push, merge, release, publication, dispatch, or rerun follows the capture"
          ] do
        assert finalization =~ token,
               "164-FINALIZATION.md is missing lifecycle contract #{inspect(token)}"
      end
    end

    @tag :phase_164_lifecycle_contract
    test "Plan 164-34 verification proves readiness without invoking either finalization mode" do
      plan =
        File.read!(Path.join(@phase_164_dir, "164-34-PLAN.md"))

      automated =
        Regex.scan(~r/<automated>([\s\S]*?)<\/automated>/, plan)
        |> Enum.map_join("\n", fn [_, command] -> command end)

      assert plan =~ "both distinct repository/controlled-host aliases"
      assert automated =~ "phase_164_gap_reconciliation"
      assert automated =~ "phase_164_lifecycle_contract"
      assert automated =~ "validate_repository_truth.exs"
      refute automated =~ "mailglass-finalize-phase 164"
      refute automated =~ "--pre-verification"
    end

    test "B2C first-adopter profile locks the safe consumer launch contract" do
      guide = File.read!("guides/b2c-first-adopter.md")
      blocks = extract_code_blocks("guides/b2c-first-adopter.md")

      assert guide =~ "Do not create `crosswake_mailglass`"
      assert guide =~ "operational or bulk unsubscribe therefore does not suppress"
      assert guide =~ "Hard bounces and complaints are intentionally address-wide"
      assert guide =~ "[:mailglass, :delivery, :feedback, :stop]"
      assert guide =~ "Sigra or the host validates magic-link GETs without consuming them"
      assert guide =~ "Production inbound processing uses Oban"
      assert "guides/b2c-first-adopter.md" in Mix.Project.config()[:docs][:extras]
      assert Enum.any?(blocks, &(&1 =~ "resolve_outbound_adapter_ref"))
      assert Enum.any?(blocks, &(&1 =~ "List-Unsubscribe-Post"))
      assert Enum.all?(blocks, &match?({:ok, _}, Code.string_to_quoted(&1)))
    end

    test "Getting Started compiles" do
      code = extract_block_after_heading("guides/getting-started.md", "4) Send your first message")
      assert code
      assert code =~ "|> to(user.email)"
      refute code =~ "Swoosh.Email.to"
      assert {:ok, _quoted} = Code.string_to_quoted(code)
    end

    test "rendered Mailable guides use the generated-plaintext contract" do
      canonical = File.read!("guides/authoring-mailables.md")

      assert canonical =~ "## Generated plaintext"

      assert canonical =~
               "Mailglass.Renderer.render/2` derives `text_body` from rendered `html_body`"

      assert canonical =~ "replaces any `text_body` already set on the message"
      assert canonical =~ "public `Mailglass.Message.text_body/2` setter remains available"
      assert canonical =~ "not an explicit-text override"

      examples = [
        {
          "guides/authoring-mailables.md",
          Enum.find(extract_code_blocks("guides/authoring-mailables.md"), fn block ->
            String.contains?(block, "defmodule MyApp.BillingMailer")
          end)
        },
        {
          "guides/getting-started.md",
          extract_block_after_heading("guides/getting-started.md", "4) Send your first message")
        },
        {
          "guides/migration-from-swoosh.md",
          Enum.find(extract_code_blocks("guides/migration-from-swoosh.md"), fn block ->
            String.contains?(block, "defmodule MyApp.UserMailer")
          end)
        },
        {
          "guides/jobs.md",
          Enum.find(extract_code_blocks("guides/jobs.md"), fn block ->
            String.contains?(block, "def password_reset")
          end)
        },
        {
          "guides/b2c-first-adopter.md",
          Enum.find(extract_code_blocks("guides/b2c-first-adopter.md"), fn block ->
            String.contains?(block, "defmodule MyApp.StudyReminder")
          end)
        }
      ]

      for {path, example} <- examples do
        assert example, "#{path} is missing its rendered Mailable example"
        assert example =~ "html_body", "#{path} must provide the renderer's HTML source"
        refute example =~ "text_body(", "#{path} presents caller text as the rendered companion"
        assert {:ok, _quoted} = Code.string_to_quoted(example)
      end

      for path <- [
            "guides/getting-started.md",
            "guides/migration-from-swoosh.md",
            "guides/jobs.md",
            "guides/b2c-first-adopter.md"
          ] do
        assert File.read!(path) =~ "authoring-mailables.md#generated-plaintext",
               "#{path} must link to the canonical generated-plaintext explanation"
      end
    end

    test "Config examples are valid" do
      code = extract_block_after_heading("guides/getting-started.md", "2) Configure mailglass")
      assert code
      assert code =~ "config :mailglass"
      assert code =~ "repo:"
      assert code =~ "adapter:"
    end

    test "Getting Started ends on a Next steps section" do
      getting_started = File.read!("guides/getting-started.md")
      # Collect all ## headings in document order
      headings = Regex.scan(~r/^## (.+)$/m, getting_started) |> Enum.map(fn [_, h] -> h end)
      assert headings != [], "getting-started.md has no ## headings"
      last_heading = List.last(headings)

      assert last_heading == "Next steps",
             "getting-started.md must end on '## Next steps' but last heading is '## #{last_heading}'"

      # Guide links to learning-path.md in the Next steps section
      assert getting_started =~ "learning-path.md",
             "getting-started.md Next steps must link to learning-path.md"

      # Updated troubleshooting entry reflects Phase 104 fail-closed behavior:
      # Mix.raise on the conflict, the --force escape hatch, and the doctor check.
      assert getting_started =~ "mix mailglass.doctor",
             "getting-started.md Troubleshooting must describe mix mailglass.doctor"

      assert getting_started =~ "--force",
             "getting-started.md Troubleshooting must describe the --force escape hatch"

      assert getting_started =~ "Mix.raise",
             "getting-started.md Troubleshooting must describe the Mix.raise fail-closed behavior"
    end

    test "admin asset docs no longer present deep-link styling as unresolved" do
      demo = File.read!("guides/run-the-demo.md")
      design_system = File.read!("mailglass_admin/docs/design-system.md")
      backlog = File.read!(".planning/backlog/admin-relative-asset-url-styling.md")

      assert demo =~
               "Hard refreshes and direct deep links should stay styled. If they do not, run the admin asset browser proof and treat it as a regression."

      assert design_system =~ "resolved and proven in v2.1 Phase 139"

      assert design_system =~
               "brandbook/v2/brand.json and brandbook/tokens.json define identity and voice"

      assert design_system =~ "brandbook/status-marks.json"
      assert design_system =~ "stylesheet responses, font responses"
      assert design_system =~ "token-backed computed styling"
      assert design_system =~ "admin asset hard load"

      assert backlog =~ "Resolved in v2.1 Phase 139"
      assert backlog =~ "Phase 139/GATE-03 evidence"

      for id <- ~w(AAU-01 AAU-02 AAU-03 AAU-04 AAU-05) do
        assert backlog =~ "- [x] **#{id}**",
               "admin-relative-asset-url-styling.md must mark #{id} complete"
      end

      stale_phrases = [
        "Navigate from the dashboard",
        "Tracked as GAP-22",
        "hard refresh on a deep URL can load unstyled",
        "direct loads unstyled"
      ]

      for phrase <- stale_phrases do
        refute demo =~ phrase, "run-the-demo.md still contains stale asset wording: #{phrase}"

        refute design_system =~ phrase,
               "design-system.md still contains stale asset wording: #{phrase}"

        refute backlog =~ phrase,
               "admin-relative-asset-url-styling.md still contains stale asset wording: #{phrase}"
      end
    end

    test "packaged Admin design guide links to the repository-only social checklist" do
      design_system = File.read!("mailglass_admin/docs/design-system.md")

      assert design_system =~
               "[repository-only social upload checklist](https://github.com/szTheory/mailglass/blob/main/.planning/research/brand-v2-adoption/SOCIAL-UPLOAD-CHECKLIST.md)"

      refute design_system =~
               "are documented in `.planning/research/brand-v2-adoption/SOCIAL-UPLOAD-CHECKLIST.md`"
    end

    test "learning-path is registered in both mix.exs docs lists" do
      mix_exs = File.read!("mix.exs")
      matches = Regex.scan(~r/"guides\/learning-path\.md"/, mix_exs)

      assert length(matches) >= 2,
             "expected \"guides/learning-path.md\" to appear in both extras: and " <>
               "groups_for_extras: [Guides: ...] in mix.exs, but found #{length(matches)} occurrence(s)"

      assert File.exists?("guides/learning-path.md"),
             "guides/learning-path.md does not exist on disk"
    end

    test "migration-from-swoosh opens with the value-prop pitch before subordinate framing" do
      migration = File.read!("guides/migration-from-swoosh.md")

      value_prop_keywords = [
        "transport",
        "framework layer",
        "preview",
        "webhooks",
        "audit",
        "suppressions",
        "multi-tenancy"
      ]

      for kw <- value_prop_keywords do
        assert migration =~ kw,
               "migration-from-swoosh.md is missing value-prop keyword: #{inspect(kw)}"
      end

      # Opener must appear before the subordinate-reference framing
      opener_pos = :binary.match(migration, "framework layer")
      subordinate_pos = :binary.match(migration, "subordinate")
      assert opener_pos != :nomatch, "migration-from-swoosh.md is missing 'framework layer' opener"

      assert subordinate_pos != :nomatch,
             "migration-from-swoosh.md is missing 'subordinate' reference"

      {opener_offset, _} = opener_pos
      {subordinate_offset, _} = subordinate_pos

      assert opener_offset < subordinate_offset,
             "value-prop opener must appear before 'subordinate' framing"

      # Stale pins are fixed and the current 2.x pin is present (positive assertion so
      # deleting the dep block or pinning to some other wrong version cannot pass).
      refute migration =~ "~> 0.3", "migration-from-swoosh.md still contains stale ~> 0.3 pin"

      refute migration =~ ~r/~>\s*1\.6/,
             "migration-from-swoosh.md still contains stale ~> 1.6 pin"

      # Derived comparison — no hardcoded version literal. The guide's pin is
      # generated at release time by release-please.yml's pin-resync step, so the
      # test must assert against the manifest, not a literal, or the two would
      # drift apart again on the next core release (the Phase 125 pin-drift shape).
      core_version = package_major_minor!("mix.exs")
      admin_version = package_major_minor!("mailglass_admin/mix.exs")

      assert dependency_constraint!(migration, "mailglass", "guides/migration-from-swoosh.md") ==
               core_version

      assert dependency_constraint!(
               migration,
               "mailglass_admin",
               "guides/migration-from-swoosh.md"
             ) == admin_version
    end

    test "Multi-tenancy routing example parses and documents the shipped adapter_ref surface" do
      blocks = extract_code_blocks("guides/multi-tenancy.md")
      tenancy_code = Enum.find(blocks, &String.contains?(&1, "resolve_outbound_adapter_ref"))

      assert tenancy_code
      assert tenancy_code =~ ":default"
      assert {:ok, _quoted} = Code.string_to_quoted(tenancy_code)

      guide = File.read!("guides/multi-tenancy.md")
      assert guide =~ "config :mailglass, adapters:"
      assert guide =~ "single-tenant"
      assert guide =~ "Different ESP per tenant"
      assert guide =~ "different credentials"
      assert guide =~ "different stream or domain routes"
      assert guide =~ "adapter_ref"
      refute guide =~ "round-robin"
      refute guide =~ "failover"
      refute guide =~ "registry process"
      refute guide =~ "cache invalidation"
    end

    test "Phase 33 support docs use the shipped telemetry and repair vocabulary" do
      telemetry = File.read!("guides/telemetry.md")
      troubleshooting = File.read!("guides/webhook-troubleshooting.md")
      webhooks = File.read!("guides/webhooks.md")
      admin = File.read!("mailglass_admin/README.md")
      stale_deliver = "[:mailglass, :" <> "deliver]"
      stale_reconcile = "[:mailglass, :" <> "reconcile]"
      stale_metadata_key = "metadata." <> "function"

      assert telemetry =~ "[:mailglass, :render, :message"
      assert telemetry =~ "[:mailglass, :outbound, :dispatch"
      assert telemetry =~ "[:mailglass, :webhook, :ingest"
      assert telemetry =~ "[:mailglass, :webhook, :reconcile"
      refute telemetry =~ stale_deliver
      refute telemetry =~ stale_reconcile
      refute telemetry =~ stale_metadata_key

      assert troubleshooting =~ "canonical incident guide"
      assert troubleshooting =~ "Exact webhook reference sections"
      assert troubleshooting =~ "provider lifecycle facts"
      assert troubleshooting =~ "replay facts"
      assert troubleshooting =~ "reconcile facts"

      assert webhooks =~ "provider lifecycle facts, replay facts, and reconcile facts"
      assert webhooks =~ "Replay acts on one exact stored webhook row"
      assert webhooks =~ "background-first sweep"

      assert admin =~ "provider lifecycle facts"
      assert admin =~ "replay facts"
      assert admin =~ "reconcile facts"
      assert admin =~ "mix mailglass.reconcile"
      assert admin =~ "exact stored webhook target"
    end

    test "MAINTAINING.md pins the required versus advisory verification contract" do
      maintaining = File.read!("MAINTAINING.md")

      assert maintaining =~ "scripts/verify_support_contract.sh"
      assert maintaining =~ "Support Contract Core"
      assert maintaining =~ "Support Contract Admin"
      assert maintaining =~ "Compile No Optional Deps"
      # The advisory-matrix lanes are pinned by their RUNTIME names, under their own
      # top-level section (Phase 143 / D-25). The gating leg's name deliberately
      # carries no "Advisory" suffix: a lane that gates a publish must not call
      # itself advisory (D-21), and the refute below keeps the old name from
      # creeping back in a future edit.
      assert maintaining =~ "## Advisory Matrix Lanes"
      assert maintaining =~ "Core Full Suite (Elixir 1.18 / OTP 27 / schema public)"
      assert maintaining =~ "Core Full Suite Next Toolchain Advisory"
      refute maintaining =~ "Core Full Suite Advisory ("
      assert maintaining =~ "Provider Compatibility Advisory"
      assert maintaining =~ "Inbound Full Suite Advisory"
      assert maintaining =~ "Provider Live Advisory"

      assert maintaining =~
               "Required inbound release proof is deterministic repo/package/workflow evidence"

      assert maintaining =~ "mix mailglass.publish.check --package mailglass_inbound"
      assert maintaining =~ "Provider-live checks and ecosystem canaries remain advisory"
      assert maintaining =~ "cron and `workflow_dispatch` canary"
      assert maintaining =~ "not a merge blocker"
      assert maintaining =~ ~s({:mailglass_inbound, "~> 1.0"})
      assert maintaining =~ "mailglass_inbound-v1.0.0"
      refute maintaining =~ ~s({:mailglass_inbound, "~> 0.3"})
      refute maintaining =~ "for `1.0.0`: `mailglass-v1.0.0`"
      assert maintaining =~ "guides/compatibility-and-deprecations.md"
      assert maintaining =~ "JTBD Docs Refresh Protocol"
      assert maintaining =~ "guides/jobs.md"
      assert maintaining =~ ".planning/research/JTBD-COVERAGE.md"
      assert maintaining =~ "Always refresh the internal map first"
      assert maintaining =~ "Rails Action Mailer"
      assert maintaining =~ "Action Mailbox"
      assert maintaining =~ "Anymail"
      assert maintaining =~ "Laravel Mail"
      assert maintaining =~ "Resend inbound docs"
      refute maintaining =~ "while it remains outside the `v1.x`"
      assert maintaining =~ "independent `2.x` contract"
    end

    test "preview docs stay within bounded preview-pipeline confidence language" do
      preview_guide = File.read!("guides/preview.md")
      admin = File.read!("mailglass_admin/README.md")

      assert Regex.match?(~r/preview-pipeline confidence\s+only/i, preview_guide)
      assert Regex.match?(~r/preview-pipeline confidence\s+only/i, admin)
      refute preview_guide =~ "guaranteed client parity"
      refute admin =~ "guaranteed client parity"

      assert Regex.match?(
               ~r/(?:does(?:\s+\*\*not\*\*|\s+not)\s+claim|not)\s+cross-client parity/i,
               preview_guide
             )

      assert Regex.match?(
               ~r/(?:does(?:\s+\*\*not\*\*|\s+not)\s+claim|not)\s+cross-client parity/i,
               admin
             )
    end

    test "compatibility and upgrade guides are wired into Tier 1 docs" do
      compatibility = File.read!("guides/compatibility-and-deprecations.md")
      upgrade = File.read!("guides/upgrading-to-v1_0.md")
      testing = File.read!("guides/testing.md")
      incident = File.read!("guides/operator-incident-support.md")
      trust_doc = File.read!("mailglass_admin/docs/operator-trust.md")
      docs_check = File.read!("lib/mix/tasks/mailglass.docs.check.ex")

      assert compatibility =~ "stable lane"
      assert compatibility =~ "support matrix"
      assert compatibility =~ "upgrading-to-v1_0.md"

      assert upgrade =~ "canonical latest-`0.x` to `1.0` upgrade guide"
      assert upgrade =~ "subordinate references"
      assert upgrade =~ "proof artifact"

      assert testing =~ "## deliver/2 baseline"
      assert testing =~ "Fake.allow/2"
      assert trust_doc =~ "## Stable seams"
      assert trust_doc =~ "new work"
      assert docs_check =~ "\"guides/testing.md\""
      assert docs_check =~ "\"guides/operator-incident-support.md\""
      assert docs_check =~ "mailglass can tell you this"
      assert incident =~ "mailglass cannot tell you this"
      assert docs_check =~ "\"mailglass_admin/docs/operator-trust.md\""
    end

    test "compatibility guide no longer claims an exact sibling-version pin" do
      compatibility = File.read!("guides/compatibility-and-deprecations.md")

      refute compatibility =~ "exact sibling version",
             "guides/compatibility-and-deprecations.md still claims an exact sibling pin — " <>
               "both mailglass_admin/mix.exs and mailglass_inbound/mix.exs declare a bare " <>
               "{:mailglass, \"~> 2.0\"} constraint, not an exact version"

      assert compatibility =~ ~r/published builds pin.*~>/,
             "guides/compatibility-and-deprecations.md must describe the real ~> pessimistic " <>
               "sibling constraint"
    end

    test "phase 38 prepublish proof bundle captures package, docs, and sibling release truth" do
      proof =
        File.read!(
          ".planning/milestones/v1.0-phases/38-release-rehearsal-and-proof-artifacts/38-01-PREPUBLISH-PROOF.md"
        )

      for heading <- [
            "## Tarball/package truth",
            "## HexDocs input truth",
            "## Sibling release truth",
            "## Release rehearsal evidence"
          ] do
        assert proof =~ heading
      end

      assert proof =~ ".release-please-manifest.json"
      assert proof =~ "mailglass_admin_publish_pin"
      assert proof =~ "mix docs --warnings-as-errors"
    end

    @tag :phase_164_lifecycle_contract
    test "tracked reconciliation cannot manufacture terminal evidence" do
      finalization =
        File.read!(Path.join(@phase_164_dir, "164-FINALIZATION.md"))
        |> then(&Regex.replace(~r/\s+/, &1, " "))

      assert finalization =~
               "164-44-SUMMARY.md → ordinary verifier → completion-only metadata → protected main → exact attempt-one normal CI → natural scheduled evidence → installed approval recheck → terminal capture → no later tracked write"

      assert finalization =~ "T-164-109 remains pending throughout the tracked reconciliation"
      assert finalization =~ "Repository tests and installed readiness are not terminal proof"
      refute finalization =~ "tracked reconciliation produced terminal evidence"
    end

    @tag :phase_164_gap_reconciliation
    test "Phase 164 final reconciliation binds the repaired executable and installed authority" do
      validation =
        File.read!(Path.join(@phase_164_dir, "164-VALIDATION.md"))

      for token <- [
            "## Gap Reconciliation — Plans 164-35 through 164-39",
            "physical Mix/Elixir/Erlang exact-child probe",
            "OID-handoff movement regression",
            "phase_164_runtime_closure",
            "phase_164_oid_handoff",
            "mix verify.phase_164.authority_closure",
            "mix verify.phase_164.installed_boundary",
            "mix verify.ci_lane_contract",
            "52c07a5051d269b307831a2210f53dec0dd1ff65",
            "34650810638",
            "e3687bf5a2afc69a79b2677c69daa3d533549d4b6f730a30a04e32cc6d13b7cd",
            "394a47effebe04d7aaa4e098775bedd194b6f00ce6efa63eea078aa79bb9f746",
            "ca3c43bd04c4e21e223f39561f294885ceca2633db65a72fa29b780bcef3975d",
            "repository-only CI",
            "controlled-host installation readiness",
            "stable failure direction"
          ] do
        assert validation =~ token,
               "164-VALIDATION.md is missing final reconciliation evidence #{inspect(token)}"
      end
    end

    @tag :phase_164_gap_reconciliation
    test "Phase 164 security records the final authority-chain threats without closing terminal proof" do
      security =
        File.read!(Path.join(@phase_164_dir, "164-SECURITY.md"))

      for threat_number <- 133..149 do
        assert security =~ "T-164-#{threat_number}",
               "164-SECURITY.md is missing final authority threat T-164-#{threat_number}"
      end

      for token <- [
            "physical Mix/Elixir/Erlang exact-child probe",
            "immutable OID handoff",
            "Plan 164-37 approval",
            "Plan 164-38 installed authority",
            "T-164-109 remains open and high"
          ] do
        assert security =~ token,
               "164-SECURITY.md is missing final authority mitigation #{inspect(token)}"
      end

      refute Regex.match?(~r/\| T-164-109 \|.*\| closed \|/, security)
    end

    test "production-go-live-checklist is registered in both mix.exs docs lists" do
      mix_exs = File.read!("mix.exs")
      matches = Regex.scan(~r/"guides\/production-go-live-checklist\.md"/, mix_exs)

      assert length(matches) >= 2,
             "expected \"guides/production-go-live-checklist.md\" to appear in both extras: and " <>
               "groups_for_extras: [Guides: ...] in mix.exs, but found #{length(matches)} occurrence(s)"

      assert File.exists?("guides/production-go-live-checklist.md"),
             "guides/production-go-live-checklist.md does not exist on disk"
    end

    test "errors-and-troubleshooting is registered in both mix.exs docs lists" do
      mix_exs = File.read!("mix.exs")
      matches = Regex.scan(~r/"guides\/errors-and-troubleshooting\.md"/, mix_exs)

      assert length(matches) >= 2,
             "expected \"guides/errors-and-troubleshooting.md\" to appear in both extras: and " <>
               "groups_for_extras: [Guides: ...] in mix.exs, but found #{length(matches)} occurrence(s)"

      assert File.exists?("guides/errors-and-troubleshooting.md"),
             "guides/errors-and-troubleshooting.md does not exist on disk"
    end

    test "production-go-live-checklist covers required go-live topics" do
      checklist = File.read!("guides/production-go-live-checklist.md")
      # Both distinct doctor commands must appear literally
      assert checklist =~ "mix mail.doctor"
      assert checklist =~ "mix mailglass.doctor"
      # Oban queue sizing section marker
      assert checklist =~ "Oban"
      # Suppression section marker
      assert checklist =~ "suppression"
      # Telemetry section marker
      assert checklist =~ "telemetry"
      # Webhook secret rotation section marker
      assert checklist =~ "rotation"
    end

    test "errors-and-troubleshooting covers all ten error structs and routes to api_stability.md" do
      guide = File.read!("guides/errors-and-troubleshooting.md")

      error_names = [
        "SendError",
        "TemplateError",
        "SignatureError",
        "SuppressedError",
        "RateLimitError",
        "ConfigError",
        "EventLedgerImmutableError",
        "TenancyError",
        "StreamPolicyError",
        "PublishError"
      ]

      for name <- error_names do
        assert guide =~ name,
               "errors-and-troubleshooting.md is missing error struct: #{name}"
      end

      # The guide must route canonical atom-set truth to api_stability.md (D-03)
      assert guide =~ "api_stability.md",
             "errors-and-troubleshooting.md must cross-link to docs/api_stability.md"
    end
  end

  describe "Phase 61 trust-entry docs contract" do
    test "trust-entry docs route guarantees to canonical stability lanes with non-contract framing" do
      maintaining = File.read!("MAINTAINING.md")
      webhooks = File.read!("guides/webhooks.md")
      troubleshooting = File.read!("guides/webhook-troubleshooting.md")
      operator_trust = File.read!("mailglass_admin/docs/operator-trust.md")

      for doc <- [maintaining, webhooks, troubleshooting, operator_trust] do
        assert doc =~ "api_stability.md"
        assert doc =~ "mix verify.stability_contract"
      end

      assert maintaining =~ "not API-contract truth"
      assert webhooks =~ "implementation detail"
      assert troubleshooting =~ "implementation detail"
      assert operator_trust =~ "implementation detail"
    end
  end

  describe "inbound doc contracts" do
    test "inbound install guide covers the canonical setup steps" do
      doc = File.read!("mailglass_inbound/docs/inbound-install.md")
      assert doc =~ "body_reader: {MailglassInbound.Ingress.CachingBodyReader, :read_body, []}"
      assert doc =~ "use MailglassInbound.Router"
      assert doc =~ "@behaviour MailglassInbound.Mailbox"
      assert doc =~ "mix ecto.migrate"
      assert doc =~ "async: false"
      refute doc =~ "mix mailglass.install"
    end

    test "inbound testing guide covers MailboxCase, assertions, and StreamData" do
      doc = File.read!("mailglass_inbound/docs/inbound-testing.md")
      assert doc =~ "use MailglassInbound.MailboxCase"
      assert doc =~ "assert_inbound_received"
      assert doc =~ "Test.Ingress.receive_inbound"
      assert doc =~ "async: false"
      assert doc =~ "StreamData"
    end

    test "inbound operator guide covers the three mix tasks and retention config" do
      doc = File.read!("mailglass_inbound/docs/inbound-operator.md")
      assert doc =~ "mix mailglass.inbound.doctor"
      assert doc =~ "mix mailglass.inbound.replay"
      assert doc =~ "mix mailglass.inbound.prune"
      assert doc =~ "--tenant"
      assert doc =~ "retention:"
    end

    test "inbound mailgun guide covers signing key and HMAC verification" do
      doc = File.read!("mailglass_inbound/docs/inbound-mailgun.md")
      assert doc =~ "signing_key"
      assert doc =~ "HMAC-SHA256"
      assert doc =~ "MailglassInbound.Ingress.CachingBodyReader"
    end

    test "inbound SES guide covers S3 fetcher, sweet_xml, and subscription confirmation" do
      doc = File.read!("mailglass_inbound/docs/inbound-ses.md")
      assert doc =~ "ex_aws_s3"
      assert doc =~ "S3Fetcher.ExAwsS3"
      assert doc =~ "sweet_xml"
      assert doc =~ "SubscribeURL"
      assert doc =~ "SubscriptionConfirmation"
    end

    test "inbound routing-debug guide covers the routing-trace card, CLI inspection, and envelope distinction" do
      doc = File.read!("mailglass_inbound/docs/inbound-routing-debug.md")
      assert doc =~ "routing-trace"
      assert doc =~ "__mailglass_inbound_routes__"
      assert doc =~ "mix mailglass.inbound.doctor"
      assert doc =~ "envelope"
    end
  end

  describe "v2.6 public documentation contract" do
    test "current snapshot owns every additive seam and keeps architecture internals private" do
      core = File.read!("docs/api_stability.md")
      compatibility = File.read!("guides/compatibility-and-deprecations.md")
      adopter = File.read!("guides/b2c-first-adopter.md")

      assert v26_contract_errors(core, compatibility, adopter) == []
      assert Mix.Task.get("mailglass.gen.migration")
      assert Code.ensure_loaded?(Mailglass.Migration)
      assert function_exported?(Mailglass.Migration, :up, 1)
      assert function_exported?(Mailglass.Migration, :down, 1)
      assert function_exported?(Mailglass.Migration, :migrated_version, 1)
      assert %Mailglass.MigrationVersionError{} = struct(Mailglass.MigrationVersionError)
      assert :dispatch_unavailable in Mailglass.SendError.__types__()
      assert Map.has_key?(struct(Mailglass.SendError), :retry_class)
    end

    test "negative controls reject missing inventory facts and unsafe claims" do
      core = File.read!("docs/api_stability.md")
      compatibility = File.read!("guides/compatibility-and-deprecations.md")
      adopter = File.read!("guides/b2c-first-adopter.md")

      for {kind, token} <- v26_required_contract_tokens() do
        {changed_core, changed_compatibility} =
          if String.contains?(core, token) do
            {String.replace(core, token, ""), compatibility}
          else
            {core, String.replace(compatibility, token, "")}
          end

        assert kind in v26_contract_errors(changed_core, changed_compatibility, adopter),
               "removing #{inspect(token)} did not trigger #{inspect(kind)}"
      end

      stale = compatibility <> "\nThe current stable line is v1.x.\n"
      assert :stale_version_claim in v26_contract_errors(core, stale, adopter)

      ui_promise = adopter <> "\nThe operator dashboard ships a live delivery console.\n"
      assert :admin_operator_behavior_claim in v26_contract_errors(core, compatibility, ui_promise)
    end
  end

  describe "docs/api_stability.md contract" do
    test "injected __using__ forms list matches mailable.ex" do
      doc = File.read!("docs/api_stability.md")
      mailable = File.read!("lib/mailglass/mailable.ex")

      refute doc =~ "Swoosh.Email, except",
             "docs/api_stability.md still names the non-existent Swoosh.Email import form"

      message_import =
        "import Mailglass.Message, only: [to: 2, from: 2, subject: 2, html_body: 2, text_body: 2, header: 3, attach: 2, put_tag: 2]"

      assert doc =~ message_import,
             "docs/api_stability.md is missing the actual injected Mailglass.Message import"

      # mailable.ex wraps the same import across multiple lines, so assert each
      # imported name individually against the source rather than the doc's
      # single-line rendering.
      for name <- ~w(to: from: subject: html_body: text_body: header: attach: put_tag:) do
        assert mailable =~ name,
               "lib/mailglass/mailable.ex no longer imports #{name} — " <>
                 "docs/api_stability.md's injected-forms list would drift from the source"
      end

      assert mailable =~ "import Mailglass.Message,",
             "lib/mailglass/mailable.ex no longer imports Mailglass.Message"

      defoverridable_form = "defoverridable new: 0, new: 1, render: 3, deliver: 2, deliver_later: 2"

      assert doc =~ defoverridable_form,
             "docs/api_stability.md's defoverridable item must name both new: 0 and new: 1"

      assert mailable =~ defoverridable_form,
             "lib/mailglass/mailable.ex's defoverridable list no longer matches docs/api_stability.md"
    end

    test "outbound moduledoc does not claim queued-delivery reconciliation" do
      outbound = File.read!("lib/mailglass/outbound.ex")

      refute outbound =~ ~r/reconcilable via.*Mailglass\.Events\.Reconciler/s,
             "lib/mailglass/outbound.ex still claims orphan :queued Delivery rows are " <>
               "reconcilable via Mailglass.Events.Reconciler — Reconciler.find_orphans/1 " <>
               "queries orphan webhook Event rows, a distinct failure class"

      assert outbound =~ "not currently auto-reconciled",
             "lib/mailglass/outbound.ex must state the orphan :queued Delivery gap explicitly"
    end
  end

  describe "jobs.md contract" do
    # guides/jobs.md is the public JTBD ramp-up guide. Its snippets are a
    # projection of the canonical surface, so they must keep parsing and keep
    # using the documented public API as the library evolves. See
    # .planning/research/JTBD-COVERAGE.md for the source-of-truth map.

    # Each job's code block, located by a stable marker. Keep in sync with the
    # <!-- JN --> markers in guides/jobs.md.
    @jobs_markers [
      "import Mailglass.Components",
      "mailglass_admin_routes",
      "password_reset",
      "Mailglass.deliver_later()",
      "Mailglass.PubSub.Topics.events",
      "import Mailglass.TestAssertions",
      "Mailglass.SuppressedError",
      "mailglass_webhook_routes",
      "mailglass_operator_routes",
      "resolve_outbound_adapter_ref"
    ]

    test "freshness stamp and inbound stability boundary are present" do
      jobs = File.read!("guides/jobs.md")

      assert jobs =~ "Current as of 2026-06-02"
      assert jobs =~ "mailglass` and `mailglass_admin`"
      assert jobs =~ "independent stable `1.0` contract"
      assert jobs =~ "mailglass_inbound/docs/api_stability.md"
      refute jobs =~ "outside the `v1.x` stability promise"
    end

    test "every documented job snippet parses to a valid quoted form" do
      blocks = extract_code_blocks("guides/jobs.md")

      for marker <- @jobs_markers do
        block = Enum.find(blocks, &String.contains?(&1, marker))
        assert block, "expected a jobs.md code block containing #{inspect(marker)}"
        assert {:ok, _quoted} = Code.string_to_quoted(block)
      end
    end

    test "jobs.md stays on the canonical path and never leaks Swoosh internals" do
      blocks = extract_code_blocks("guides/jobs.md")

      refute Enum.any?(blocks, &String.contains?(&1, "Swoosh.Email"))
      refute Enum.any?(blocks, &String.contains?(&1, "Swoosh.Mailer.deliver"))
    end

    test "the auth-send job uses the canonical Mailable + deliver surface" do
      blocks = extract_code_blocks("guides/jobs.md")
      send_block = Enum.find(blocks, &String.contains?(&1, "password_reset"))

      assert send_block
      assert send_block =~ "use Mailglass.Mailable"
      assert send_block =~ "|> to(user.email)"
      assert send_block =~ "Mailglass.deliver()"
      refute send_block =~ "Swoosh.Email.to"
    end
  end

  describe "MAINTAINING.md contract" do
    test "exclude-paths count in prose is derived from release-please-config.json" do
      maintaining = File.read!("MAINTAINING.md")

      config = Jason.decode!(File.read!("release-please-config.json"))
      count = length(get_in(config, ["packages", ".", "exclude-paths"]))
      word = count_word!(count)

      pattern = Regex.compile!("#{word}\\s+`exclude-paths`\\s+entries")

      assert maintaining =~ pattern,
             "MAINTAINING.md must state the derived exclude-paths count (#{count}/#{word}) " <>
               "immediately before the `exclude-paths` token"

      refute maintaining =~ "twelve `exclude-paths`",
             "MAINTAINING.md still contains the stale hardcoded exclude-paths count"
    end

    # Negative-first: the defect is a specific misleading phrase, and there are
    # many valid ways to phrase the correction, so a positive-only assertion
    # would over-constrain the prose. A positive backstop (required_reviewers +
    # approve-release) is added so that deleting the sentence outright cannot
    # pass either.
    test "publish fan-out is described as having no manual approval" do
      maintaining = File.read!("MAINTAINING.md")

      refute maintaining =~ "hands-free publish fan-out",
             "MAINTAINING.md still describes the publish fan-out as hands-free"

      refute maintaining =~ "hands-free path can never self-skip",
             "MAINTAINING.md still attributes the override guarantee to a hands-free path"

      assert maintaining =~ "no manual approval",
             "MAINTAINING.md must state there is no manual publish approval"

      assert maintaining =~ "2026-12-10",
             "MAINTAINING.md must cite the owner decision date"

      refute maintaining =~ "release_approve.sh <run-id>",
             "MAINTAINING.md still points at the retired approval script"

      refute maintaining =~ "approval per package",
             "MAINTAINING.md still describes one approval per package (pre-approve-release)"
    end

    # Positive-only: the defect here is an *absent* section, so there is no
    # stale string to refute — only presence and referential integrity of the
    # runbook can be asserted.
    test "close-out runbook names the ledger states and every script it tells the reader to run" do
      maintaining = File.read!("MAINTAINING.md")

      section =
        case Regex.run(~r/^## Release Close-Out\n([\s\S]*?)(?=^## |\z)/m, maintaining) do
          [_, body] -> body
          _ -> flunk("MAINTAINING.md is missing its ## Release Close-Out section")
        end

      assert section =~ "scripts/release_policy_close_out.sh",
             "Release Close-Out section must name scripts/release_policy_close_out.sh"

      assert section =~ "check_published_baseline_of_record.sh",
             "Release Close-Out section must name check_published_baseline_of_record.sh"

      for state <- ~w(inactive captured authorized published completed) do
        assert section =~ state,
               "Release Close-Out section must name the #{state} ledger state"
      end

      for path <-
            Regex.scan(~r{scripts/[a-z0-9_]+\.(?:sh|exs)}, section)
            |> Enum.map(&hd/1)
            |> Enum.uniq() do
        assert File.exists?(path),
               "Release Close-Out section names #{path}, which does not exist on disk"
      end
    end
  end

  describe "CONTRIBUTING.md contract" do
    # Narrowly scoped negative: a blanket refute on "fix(inbound):" would
    # false-positive on the legitimate, unrelated example commit message at
    # CONTRIBUTING.md:161 ("select CI by checkout SHA"). Scope the refute to
    # the specific stale sentence, and pair it with a positive assertion so the
    # paragraph cannot simply be deleted.
    test "sibling pin guidance describes the bare ~> constraint, not a floor bump" do
      contributing = File.read!("CONTRIBUTING.md")

      refute contributing =~ "requires a deliberate",
             "CONTRIBUTING.md still instructs a deliberate fix(inbound): floor-bump commit"

      assert contributing =~ "~> 2.0",
             "CONTRIBUTING.md must describe the current bare ~> 2.0 sibling constraint"

      assert contributing =~ "fix(inbound):",
             "CONTRIBUTING.md's legitimate unrelated fix(inbound): example must survive"
    end
  end

  # Negative-first for both tests: each defect is a specific wrong string, and
  # the corrected prose can legitimately be phrased many ways, so a
  # positive-only assertion would over-constrain a human-edited file. Each
  # refute is paired with a positive backstop so deleting the sentence
  # entirely cannot turn the test green.
  describe "CLAUDE.md contract" do
    test "sibling pin guidance matches the ~> convention the sibling mix files carry" do
      claude = File.read!("CLAUDE.md")

      sibling_bullet =
        String.split(claude, "\n")
        |> Enum.find(&String.starts_with?(&1, "- **Sibling packages"))

      refute is_nil(sibling_bullet),
             "CLAUDE.md is missing its '- **Sibling packages with linked-version releases.**' bullet"

      refute sibling_bullet =~ ~s({:mailglass, "== <version>"}),
             "CLAUDE.md's sibling-pin bullet still instructs an == exact pin"

      assert sibling_bullet =~ "~> ",
             "CLAUDE.md's sibling-pin bullet must describe the ~> convention"

      assert sibling_bullet =~ "linked-versions",
             "CLAUDE.md's sibling-pin bullet must name the linked-versions plugin"
    end

    test "release PR merge path is described as disarmed plus protected dispatch" do
      claude = File.read!("CLAUDE.md")

      refute claude =~ "auto-merges on green",
             "CLAUDE.md still claims the release PR auto-merges on green"

      assert claude =~ "disarmed" or claude =~ "Disarmed",
             "CLAUDE.md must describe ordinary auto-merge as disarmed"

      assert claude =~ "candidate-digest",
             "CLAUDE.md must name the protected exact candidate-digest dispatch"

      assert claude =~ "no manual publish approval",
             "CLAUDE.md must record the owner decision removing the manual approval"

      refute claude =~ "release_approve.sh <run-id>",
             "CLAUDE.md still points at the retired approval script"

      refute claude =~ "three approvals",
             "CLAUDE.md still states three approvals (one per package, pre-approve-release)"
    end
  end

  describe "CHANGELOG.md contract" do
    test "2.0.0 changelog entry names the schema-isolation breaking change" do
      changelog = File.read!("CHANGELOG.md")

      section =
        case Regex.run(~r/^## \[2\.0\.0\]([\s\S]*?)(?=^## \[|\z)/m, changelog) do
          [_, body] -> body
          _ -> flunk("CHANGELOG.md is missing its ## [2.0.0] section")
        end

      assert section =~ "schema",
             "CHANGELOG.md's 2.0.0 section must name the schema-isolation breaking change"

      assert section =~ "132",
             "CHANGELOG.md's 2.0.0 section must cite the Phases 132-137 schema-isolation work"

      # Additive-only proof: the original release-please-generated bullet must
      # survive verbatim, so this diff can never be the one that rewrote
      # release history.
      assert section =~
               "marker is banked in 132-136, so release-please would otherwise cut 1.12.0/1.12.0",
             "CHANGELOG.md's original release-please-generated 2.0.0 bullet must survive unedited"
    end
  end

  defp v26_contract_errors(core, compatibility, adopter) do
    combined = core <> "\n" <> compatibility

    missing =
      for {kind, token} <- v26_required_contract_tokens(),
          not String.contains?(combined, token),
          do: kind

    stale =
      if Regex.match?(~r/current stable line is v1\.x/i, combined),
        do: [:stale_version_claim],
        else: []

    ui_claim =
      if Regex.match?(
           ~r/(admin|operator) (dashboard|ui)[^\n]*(ships|provides|supports|visibly)/i,
           adopter
         ),
         do: [:admin_operator_behavior_claim],
         else: []

    Enum.uniq(missing ++ stale ++ ui_claim)
  end

  @count_words %{
    1 => "one",
    2 => "two",
    3 => "three",
    4 => "four",
    5 => "five",
    6 => "six",
    7 => "seven",
    8 => "eight",
    9 => "nine",
    10 => "ten",
    11 => "eleven",
    12 => "twelve",
    13 => "thirteen",
    14 => "fourteen",
    15 => "fifteen",
    16 => "sixteen",
    17 => "seventeen",
    18 => "eighteen",
    19 => "nineteen",
    20 => "twenty",
    21 => "twenty-one",
    22 => "twenty-two",
    23 => "twenty-three",
    24 => "twenty-four",
    25 => "twenty-five",
    26 => "twenty-six",
    27 => "twenty-seven",
    28 => "twenty-eight",
    29 => "twenty-nine",
    30 => "thirty"
  }

  defp count_word!(n) do
    Map.get(@count_words, n) ||
      flunk(
        "count_word!/1 has no English-word mapping for #{n} — extend @count_words " <>
          "in test/mailglass/docs_contract_test.exs"
      )
  end

  defp package_major_minor!(mixfile_path) do
    mixfile = File.read!(mixfile_path)

    [_, version] =
      Regex.run(~r/@version\s+"(\d+\.\d+\.\d+)"/, mixfile) ||
        flunk("#{mixfile_path} is missing an @version X.Y.Z manifest value")

    version
    |> String.split(".")
    |> Enum.take(2)
    |> Enum.join(".")
  end

  defp current_compatibility_section!(readme, path) do
    case Regex.run(~r/^## Current package compatibility\n\n([\s\S]*?)(?=^## |\z)/m, readme) do
      [_, section] -> section
      _ -> flunk("#{path} is missing its current package compatibility section")
    end
  end

  defp dependency_constraint!(section, dependency, path) do
    case Regex.run(~r/\{:#{dependency},\s*"~>\s*(\d+\.\d+)/, section) do
      [_, major_minor] -> major_minor
      _ -> flunk("#{path} is missing a current {:#{dependency}, \"~> X.Y\"} constraint")
    end
  end

  defp v26_required_contract_tokens do
    [
      {:package_owner, "Package owner: `mailglass`"},
      {:additive_interface, "mix mailglass.gen.migration --repo MyApp.Repo"},
      {:additive_interface, "Mailglass.Migration.up/1"},
      {:additive_interface, "Mailglass.Migration.down/1"},
      {:additive_interface, "Mailglass.Migration.migrated_version/1"},
      {:additive_interface, "Mailglass.MigrationVersionError"},
      {:additive_interface, "`:dispatch_unavailable`"},
      {:additive_interface, "`retry_class`"},
      {:deprecation_status, "Status: deprecated in v2"},
      {:replacement, "Replacement: `Mailglass.deliver/2`"},
      {:removal_target, "Removal target: v3.0"},
      {:additive_only, "No public v2 API is removed or renamed by v2.6."},
      {:internal_boundary, "runtime configuration owner remains internal"}
    ]
  end
end
