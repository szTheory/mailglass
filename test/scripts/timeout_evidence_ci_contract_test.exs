defmodule Mailglass.Scripts.TimeoutEvidenceCIContractTest do
  use ExUnit.Case, async: true

  @repo_root Path.expand("../..", __DIR__)
  @ci_path Path.join(@repo_root, ".github/workflows/ci.yml")
  @playwright_path Path.join(@repo_root, "mailglass_admin/playwright.config.cjs")
  @gallery_path Path.join(@repo_root, "mailglass_admin/e2e/gallery-matrix.spec.js")
  @structural_path Path.join(@repo_root, "mailglass_admin/e2e/structural.spec.js")
  @server_path Path.join(
                 @repo_root,
                 "mailglass_admin/test/support/operator_browser_server.ex"
               )

  test "existing deterministic and browser lanes upload strict evidence only when their gate fails" do
    ci = File.read!(@ci_path)

    assert ci =~ "id: deterministic-core"
    assert ci =~ "MAILGLASS_TIMEOUT_EVIDENCE_PATH: tmp/timeout-evidence/database.ndjson"
    assert ci =~ "failure() && steps.deterministic-core.outcome == 'failure'"
    assert ci =~ "name: database-timeout-evidence-${{ github.run_id }}"

    assert ci =~
             ~r/name: database-timeout-evidence-.*?\n\s+if-no-files-found: error\n\s+retention-days: 90/s

    assert ci =~ "id: operator-browser"

    assert ci =~
             "MAILGLASS_BROWSER_SERVER_EVIDENCE_PATH: test-results/operator-browser-server.ndjson"

    assert ci =~ "failure() && steps.operator-browser.outcome == 'failure'"

    assert ci =~
             "name: operator-browser-timeout-evidence-${{ github.run_id }}-node-${{ matrix.node }}"

    assert ci =~
             ~r/name: operator-browser-timeout-evidence-.*?\n\s+if-no-files-found: error\n\s+retention-days: 90/s

    assert length(
             Regex.scan(~r/actions\/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9/, ci)
           ) >= 6

    assert ci =~ "name: Core Deterministic Suite (Elixir 1.18 / OTP 27)"
    assert ci =~ "name: Operator Browser Gate (Elixir 1.18 / OTP 27 / Node 22)"
    assert ci =~ "run: node --test test_js/ci-monitor.test.cjs"
    assert ci =~ "timeout-minutes: 30"
  end

  test "browser evidence retains first-attempt failures without widening execution policy" do
    config = File.read!(@playwright_path)

    assert config =~ "timeout: 30_000"
    assert config =~ "retries: process.env.CI ? 1 : 0"
    assert config =~ "trace: process.env.CI ? \"retain-on-failure\" : \"on-first-retry\""
    assert config =~ "timeout: 300_000"
    assert config =~ "timeout-evidence-reporter.cjs"
    assert config =~ "operator-browser-evidence.json"
  end

  test "reproduced browser timeouts are repaired only at their named matrix bodies" do
    gallery = File.read!(@gallery_path)
    structural = File.read!(@structural_path)
    server = File.read!(@server_path)

    assert gallery =~ "test.setTimeout(240_000)"
    assert gallery =~ "const MATRIX_WIDTHS = [320, 390, 768, 1440]"
    assert gallery =~ ~s(const MATRIX_THEMES = ["light", "dark", "system"])
    assert gallery =~ "expect(cells.length, \"gallery exposes specimen cells\").toBeGreaterThan(50)"

    assert structural =~
             ~r/Inbound: WCAG AA contrast matrix covers light\/dark themes at 390\/768\/1440[\s\S]{0,800}test\.setTimeout\(120_000\)/

    assert structural =~
             ~r/primitive cells render every planned state in light, dark, and system wrappers[\s\S]{0,800}test\.setTimeout\(60_000\)/

    assert structural =~
             ~r/interactive primitive hover, focus, disabled, and target-size contracts hold[\s\S]{0,800}test\.setTimeout\(60_000\)/

    assert structural =~
             ~r/stat_card shape, icon meaning, and overflow contracts hold at primitive widths[\s\S]{0,800}test\.setTimeout\(60_000\)/

    # The browser server no longer takes a sandbox owner: it runs on a regular
    # connection pool and resets per scenario, so Phase 163's failure mode (a
    # suite outliving its shared owner) cannot recur.
    assert server =~
             "AdminBootstrap.setup_all(port: port, server: true, pool: :connection, ensure_repo: true)"

    refute server =~ "start_server_owner!"
  end
end
