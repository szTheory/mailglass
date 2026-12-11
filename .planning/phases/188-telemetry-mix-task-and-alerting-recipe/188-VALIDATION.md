---
phase: "188"
slug: telemetry-mix-task-and-alerting-recipe
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-11"
requirements: [ABSS-01, ABSS-02, ABSS-05]
---

# Phase 188 — Validation Strategy

> Per-phase validation contract. Sources: `188-CONTEXT.md` (locked D-01..D-08), the Phase 187 verdict contract (`docs/api_stability.md`), ROADMAP Phase 188 success criteria. No RESEARCH.md is written for this phase; the code scout (doctor and reconcile tasks, `Mailglass.Telemetry`, `NoPiiInTelemetryMeta`, `guides/telemetry.md`, mix.exs docs extras, docs checks) is recorded in the plans.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (Elixir 1.18.4-otp-27), `Mailglass.DataCase` for database tests, plain `ExUnit.Case` for pure parser, scanner and docs tests |
| **Config file** | `test/test_helper.exs`, `config/test.exs` (Postgres 14 locally; CI uses 16) |
| **Environment** | `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27` before every mix command; `--seed 0` on every test run |
| **Quick run command** | `mix test test/mailglass/operator test/mix/tasks/mailglass_absence_test.exs --seed 0` |
| **Docs run command** | `mix test test/mailglass/docs test/mailglass/absence_signals_docs_contract_test.exs test/mailglass/delivery_absence_verdict_docs_contract_test.exs --seed 0 && mix docs --warnings-as-errors && mix mailglass.docs.check` |
| **Full suite command** | `mix test --warnings-as-errors --exclude flaky --exclude migration_roundtrip` |
| **Estimated runtime** | quick ~20 s; docs ~15 s; full per `verify.cold_start` |
| **PHASE_BASE** | `57856eb073bd2036f156648f976ca83ed18a2f25` (the phase 188 context commit; guards diff against it, never HEAD) |

## Sampling Rate

- **After every task commit:** the touched test file, `mix format --check-formatted`, `mix credo --strict <changed lib files>`
- **After every plan wave:** the quick run command, the docs run command, `mix mailglass.stability.check`, `mix compile --warnings-as-errors`
- **Before `/gsd-verify-work`:** full suite green with `--warnings-as-errors`, `mix credo --strict`, `mix compile --warnings-as-errors` (dev and `MIX_ENV=test`), `mix docs --warnings-as-errors`; no "pre-existing failures" excuse
- **Max feedback latency:** 60 seconds for the quick command

## Per-Task Verification Map

| Requirement | Behavior | Plan / Task | Test Type | Automated Command | File Exists |
|-------------|----------|-------------|-----------|-------------------|-------------|
| ABSS-01 | opt-in `[:mailglass, :delivery, :absence, :stop]` carries counts, ages and the verdict; off by default; exactly one event per call | 01 / T1, T2 | integration (Postgres to a real handler) | `mix test test/mailglass/operator/delivery_absence_telemetry_test.exs --seed 0` | W0 |
| ABSS-01 | no PII in the event: sentinel recipient, subject, headers and mailable never appear; metadata keys equal the whitelist; scanner has teeth; recorded mutants M1, M2 | 01 / T3 | integration + mutation run | `mix test test/mailglass/operator/delivery_absence_telemetry_pii_test.exs test/mailglass/telemetry_test.exs test/mailglass/credo/no_pii_in_telemetry_meta_test.exs --seed 0` | W0 / extend |
| ABSS-01 | event and exit-code tables in `docs/api_stability.md` equal a real emitted event and `exit_codes/0` | 02 / T3 | docs contract with teeth | `mix test test/mailglass/absence_signals_docs_contract_test.exs --seed 0` | W0 |
| ABSS-02 | `exit_code/1` maps all seven verdicts (0,0,1,1,2,2,2), unknown atom 2, `:unavailable` never 0; drift test against `verdicts/0`; mutants M1 to M3 | 01 / T1, T2 | pure matrix + drift | `mix test test/mailglass/operator/delivery_absence_exit_code_test.exs --seed 0` | W0 |
| ABSS-02 | `mix mailglass.absence` flags, window forms, misuse raises (21 cases incl. duplicate flags and windows of 48h or less), clamped window shown | 02 / T1, T2 | unit + integration | `mix test test/mix/tasks/mailglass_absence_test.exs --seed 0` | W0 |
| ABSS-02 | JSON object: nine keys, sorted at every level, single last line, schema 1, evidence leaves are counts/dates/booleans/leg names | 02 / T1, T3 | captured-output contract | `mix test test/mix/tasks/mailglass_absence_test.exs test/mailglass/absence_signals_docs_contract_test.exs --seed 0` | W0 |
| ABSS-02 | exit status of the task for all seven verdicts through Postgres equals `exit_code/1`; no integer exit literal, no `System.halt`; text never says healthy for non-positive; mutants M1 to M4 | 02 / T2 | integration + structural scan + mutation run | `mix test test/mix/tasks/mailglass_absence_test.exs --seed 0` | W0 |
| ABSS-05 | guide with three recipes, the exact sentence "mailglass sends no alert itself", exit-code table equal to `exit_codes/0`, code blocks parse, no internal ids, registered in `mix.exs` | 03 / T1 | docs contract with teeth | `mix test test/mailglass/docs/delivery_absence_alerting_guide_test.exs --seed 0 && mix docs --warnings-as-errors` | W0 |
| ABSS-05 | cross-links from telemetry, webhooks and incident guides; telemetry guide event row equals the stability tables | 03 / T2 | docs contract with teeth | `mix test test/mailglass/docs/delivery_absence_alerting_guide_test.exs test/mailglass/docs/operator_incident_support_guide_test.exs --seed 0 && mix mailglass.docs.check` | W0 / extend |
| ABSS-05 | mailglass ships no notifier: no Oban, timer, process spawn, HTTP client, mailer or Application child in the absence modules and the task; mutants M1 to M3 | 03 / T3 | AST prohibition with teeth | `mix test test/mailglass/operator/delivery_absence_no_notifier_contract_test.exs --seed 0` | W0 |

## Wave 0 Requirements

- [ ] `test/mailglass/operator/delivery_absence_telemetry_test.exs` (tracer, plan 01)
- [ ] `test/mailglass/operator/delivery_absence_exit_code_test.exs`
- [ ] `test/mailglass/operator/delivery_absence_telemetry_pii_test.exs`
- [ ] `test/mix/tasks/mailglass_absence_test.exs`
- [ ] `test/mailglass/absence_signals_docs_contract_test.exs`
- [ ] `test/mailglass/docs/delivery_absence_alerting_guide_test.exs`
- [ ] `test/mailglass/operator/delivery_absence_no_notifier_contract_test.exs`
- [ ] extended: `test/mailglass/telemetry_test.exs` (whitelist keys), `test/mailglass/credo/no_pii_in_telemetry_meta_test.exs`
- [ ] reuse `test/support/absence_fixtures.ex` (no new fixture module); no new ExUnit exclusion tag; `test/support/suite_floor.ex`, `test/test_helper.exs`, `lib/mailglass/migrations`, `priv/repo/migrations` and `lib/mailglass/application.ex` unchanged since PHASE_BASE `57856eb073bd2036f156648f976ca83ed18a2f25`

## Manual-Only Verifications

All phase behaviors have automated verification (D-52): the event, the exit codes, the JSON contract, the text prohibitions, the guide contract and the no-notifier prohibition are tests. The recorded mutation runs (exit-code mapping M1 to M3 in plan 01, PII M1 to M2 in plan 01, task M1 to M4 in plan 02, no-notifier M1 to M3 in plan 03) are executor evidence in the SUMMARYs and are backed by the durable matrix, scanner-teeth and docs-teeth tests.

## Source Coverage Audit (all four source types)

| Source | Item | Covered by |
|--------|------|-----------|
| GOAL | a host consumes the verdict from a script, CI job or telemetry handler and wires it to its own alerting, mailglass ships no notifier | 01 (event), 02 (task), 03 (guide, prohibition) |
| REQ | ABSS-01 opt-in PII-free event | 01 T1-T3, 02 T3 (docs), 03 T2 (guide table) |
| REQ | ABSS-02 `mix mailglass.absence` with `--tenant`, `--window`, `--format json`, exits 0/1/2 | 01 T1-T2 (`exit_code/1`), 02 T1-T3 |
| REQ | ABSS-05 recipe for exit code or telemetry, no notifier | 03 T1-T3 |
| SC1 | event with counts, ages, verdict; sentinel-recipient PII test | 01 T1, T3 |
| SC2 | `--tenant <id> --window <w> --format json` prints documented JSON and exits 0/1/2 per the verdict table | 02 T1-T3 |
| SC3 | recipe wires exit code or event to host alerting and states mailglass sends no alert itself | 03 T1, T2 |
| CONTEXT | D-01 event path, one-shot, opt-in default false, five measurements, three metadata keys, no `:exception`, whitelist docs (credo check has a block-list only: pinned by test, no edit) | 01 T1-T3 |
| CONTEXT | D-02 sentinel PII test, mutation-proven | 01 T3 |
| CONTEXT | D-03 flags, `Mix.raise` only for misuse, `<n>h`/`<n>d` clamped and shown, app start like reconcile | 02 T1-T2 |
| CONTEXT | D-04 one `exit_code/1`, exhaustive vs `verdicts/0`, drift test, `:unavailable` is 2 | 01 T1-T2, 02 T2-T3, 03 T1 |
| CONTEXT | D-05 JSON contract, sorted keys, `api_stability.md` subsection, contract test, text not a contract, no PII | 02 T1-T3 |
| CONTEXT | D-06 guide, three recipes, no-notifier sentence, cross-links, `mix.exs` extras, docs.check, docs contract test | 03 T1-T2 |
| CONTEXT | D-07 no Oban job, Application child or timer; emission and `exit_code/1` in `DeliveryAbsence`; thin task | 01 (placement), 02 T2 (structural scan), 03 T3 (AST prohibition) |
| CONTEXT | D-08 unit tests for parsing, exit matrix, JSON capture, telemetry handler, PII sentinel, `AbsenceFixtures`, no new exclusion tag | 01, 02, 03 |
| RESEARCH | none written; scout findings: no allow-list in the credo check, `stuck_queued_count` and oldest age need an extra bounded read when telemetry is on, `--window` maps to `stall_lookback_hours` | recorded as interpretations in plans 01 and 02 |

No item is MISSING. Deferred and excluded (not gaps): admin health card and Storybook (Phase 189), sender preflight (Phase 190), any notifier or scheduler (out of scope for the milestone).

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
