---
phase: "187"
slug: verdict-semantics-and-baseline
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-11"
---

# Phase 187 — Validation Strategy

> Per-phase validation contract. Sources: `187-CONTEXT.md` (D-01..D-12), `P187-THRESHOLDS.md` (truth table, fixtures F1-F17), `P187-PROVIDERS.md`. No RESEARCH.md is written for this phase; the two research files are the phase research.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (Elixir 1.18.4-otp-27), `Mailglass.DataCase` for database tests, plain `ExUnit.Case` for the pure decision and docs tests |
| **Config file** | `test/test_helper.exs`, `config/test.exs` (Postgres 14 locally; CI uses 16) |
| **Quick run command** | `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27; mix test test/mailglass/operator --seed 0` |
| **Full suite command** | `mix test --warnings-as-errors --exclude flaky --exclude migration_roundtrip` |
| **EXPLAIN gate (not a test)** | `MIX_ENV=test MIX_TEST_PARTITION=_explain_187 mix mailglass.dev.explain_absence --target verdict --rows 1000000 --runs 5` |
| **Estimated runtime** | quick ~15 s; EXPLAIN gate several minutes, local only |

## Sampling Rate

- **After every task commit:** the touched test file, `mix format --check-formatted`, `mix credo --strict <changed lib/dev files>`
- **After every plan wave:** `mix test test/mailglass/operator test/mailglass/dev test/mailglass/outbound_moduledoc_contract_test.exs test/mailglass/stability_contract_test.exs test/mailglass/schema_isolation_integration_test.exs test/mailglass/explain_186_artifact_contract_test.exs test/mailglass/explain_187_artifact_contract_test.exs test/mailglass/delivery_absence_verdict_docs_contract_test.exs --seed 0`, `mix mailglass.stability.check`, `mix mailglass.docs.check`
- **Before `/gsd-verify-work`:** full suite green with `--warnings-as-errors`, `mix credo --strict`, `mix compile --warnings-as-errors` (dev and `MIX_ENV=test`); no "pre-existing failures" excuse
- **Max feedback latency:** 60 seconds for the quick command

## Per-Task Verification Map

| Requirement | Behavior | Test Type | Automated Command | File Exists |
|-------------|----------|-----------|-------------------|-------------|
| ABSV-01 | closed set of seven verdicts documented, only `:confirmed_flowing` positive; docs equal `verdicts/0`, `verdict_reasons/0`, `verdict_defaults/0`; moduledoc names every verdict; grid proves membership and reachability | contract + pure grid | `mix test test/mailglass/delivery_absence_verdict_docs_contract_test.exs test/mailglass/operator/delivery_absence_verdict_decision_test.exs --seed 0` | W0 |
| ABSV-02 | 500 `:sent`, no delivered ever observed, is `:unconfirmable` never `:stalled`; confirmation guard mutant turns it red | integration + mutation run | `mix test test/mailglass/operator/delivery_absence_verdict_test.exs test/mailglass/operator/delivery_absence_verdict_scenarios_test.exs --seed 0` | W0 |
| ABSV-03 | below the sample floor is `:insufficient_data` never `:silent`; silence judged against the tenant's own gaps; every threshold has a sensitivity case | pure matrix + integration | `mix test test/mailglass/operator/delivery_absence_verdict_decision_test.exs test/mailglass/operator/delivery_absence_reads_test.exs --seed 0` | W0 |
| ABSV-04 | twelve zero days after normal traffic is `:silent`, never `:confirmed_flowing`; prior outage cannot teach silence; open run never enters the baseline; cap and gap-drop mutants red | integration + mutation run | `mix test test/mailglass/operator/delivery_absence_verdict_scenarios_test.exs --seed 0` plus the recorded mutation table in the 187-02 summary | W0 |
| ABSV-05 | every leg times six failure modes maps to `:unavailable` with `reason: :read_failed`; a swallowed failure would read healthy (control); rescue lives only in `verdict.ex` | integration + contract | `mix test test/mailglass/operator/delivery_absence_unavailable_test.exs test/mailglass/operator/delivery_absence_contract_test.exs --seed 0` | W0 / extend |
| D-10 (cost) | EXPLAIN evidence at 1M rows for the new queries incl. a never-confirmed tenant; `EXPLAIN-187.md` exists with one `V07 decision:` line and a verified `Cleanup:` line | script + contract | dev Mix task `mailglass.dev.explain_absence --target verdict`; `mix test test/mailglass/explain_187_artifact_contract_test.exs test/mailglass/dev --seed 0` | W0 |
| D-12 (docs) | webhooks guide subsection names the five delivered events and states provider enablement is a host check | contract | `mix test test/mailglass/delivery_absence_verdict_docs_contract_test.exs --seed 0` and `mix mailglass.docs.check` | W0 |

## Wave 0 Requirements

- [ ] `test/mailglass/operator/delivery_absence_verdict_test.exs` (tracer)
- [ ] `test/mailglass/operator/delivery_absence_reads_test.exs`
- [ ] `test/mailglass/operator/delivery_absence_unavailable_test.exs`
- [ ] `test/mailglass/operator/delivery_absence_verdict_decision_test.exs`
- [ ] `test/mailglass/operator/delivery_absence_verdict_scenarios_test.exs`
- [ ] `test/support/absence_fixtures.ex` extended with `insert_many!/2` and `daily_traffic!/3` (builds on the Phase 186 fixture module)
- [ ] `test/mailglass/dev/explain_absence_verdict_decision_test.exs`
- [ ] `test/mailglass/explain_187_artifact_contract_test.exs`
- [ ] `test/mailglass/delivery_absence_verdict_docs_contract_test.exs`
- [ ] no new ExUnit exclusion tag; `test/support/suite_floor.ex` and `test/test_helper.exs` unchanged since PHASE_BASE `a817c9bfb5c8493c515b5b0441951c8909e40275`

## Manual-Only Verifications

All phase behaviors have automated verification (D-52). The EXPLAIN gate is a local dev task whose `Cleanup:` line is self-attested local evidence, pinned by a contract test; the recorded mutation run is evidence in the 187-02 summary and is backed by the durable boundary, sensitivity and grid tests.

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
