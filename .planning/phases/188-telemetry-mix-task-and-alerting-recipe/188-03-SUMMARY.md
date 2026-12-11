---
phase: 188-telemetry-mix-task-and-alerting-recipe
plan: 03
subsystem: docs-and-guards
tags: [guide, alerting, docs-contract, ast-scan, package-allowlist]
requires: [188-01, 188-02]
provides:
  - "guides/delivery-absence-alerting.md: three host-owned recipes, exit-code table, reading rules, no-notifier statement"
  - "Cross-links from the telemetry, webhooks and incident support guides; absence event documented in the telemetry guide"
  - "AST prohibition test: no notifier machinery in the absence modules or the task"
  - "Package allowlist refreshed with the absence modules, the task and the guide"
affects: []
status: complete
actuals:
  tokens: 28000
  tasks: 3
  commits: 6
plan_head_before: ef0c1c1e8a8dd5ef2072a7f2f95fa3a431d48aaa
plan_head_after: 4ad345b4ccfae60955a9126929d3c6e3650e3364
tech-stack:
  added: []
  patterns: [pure checker functions with mutation "teeth" tests, AST prewalk scan over alias nodes and remote calls, per-module Oban worker cross-check]
key-files:
  created:
    - guides/delivery-absence-alerting.md
    - test/mailglass/docs/delivery_absence_alerting_guide_test.exs
    - test/mailglass/operator/delivery_absence_no_notifier_contract_test.exs
  modified:
    - guides/telemetry.md
    - guides/webhooks.md
    - guides/operator-incident-support.md
    - mix.exs
    - .planning/publish/mailglass-files.expected
decisions:
  - "The guide links the incident runbook as plain code text, not a link: that file is not a docs extra, so a relative link fails mix docs --warnings-as-errors."
---

# Phase 188 Plan 03: The host-owned alerting recipe, cross-links and the no-notifier guard Summary

A host can now copy one of three recipes (cron or CI exit code, a scheduled job calling `verdict/2` with `telemetry: true`, a telemetry handler) to route the absence verdict to its own pager, and a contract test fails the day notifier machinery is added to the absence code.

## Tasks and commits

| Task | Commit | Notes |
|---|---|---|
| 1 | 490131fc `docs`, cc6c36aa `test`, 065886a4 `chore` | guide plus `mix.exs` registration; 8-test guide contract with 8 drift mutations; allowlist gained exactly the four planned lines |
| 2 | 05cd21fd `docs`, 148de67d `test` | telemetry guide event row and `verdict`/`reason` whitelist bullets, webhooks and incident links; key sets compared with the stability tables |
| 3 | 4ad345b4 `test` | 8-test AST prohibition scan with teeth |

## Tests

- Guide test file: 12 tests, 0 failures. With the incident guide, 187 verdict docs, 188-02 docs contract and `docs_contract_test`: 93 tests, 0 failures.
- No-notifier test plus the 186 contract test: 24 tests, 0 failures.
- `mix docs --warnings-as-errors` (0 warnings), `mix mailglass.docs.check`, `mix mailglass.stability.check`, `mix format --check-formatted`, `mix compile --warnings-as-errors`, `mix credo --strict` on both new test files (no issues), `mix mailglass.publish.check --allowlist-only` (conflict=0 for all three packages), internal-id leak gate and PHASE_BASE guard all pass.
- Full gate `mix test test/mailglass test/mix --seed 0 --exclude flaky --exclude migration_roundtrip`: 23 properties, 2101 tests, 5 failures, all environmental and unrelated (see Deferred Issues).

## Mutation proofs (all reverted with `git checkout`, files `touch`ed, nothing committed)

- M1 `Process.send_after(self(), :tick, 1_000)` added to `lib/mix/tasks/mailglass.absence.ex`: red, "the real files have zero violations, including the Delivery schema alias".
- M2 `Oban.insert(%{})` added to `lib/mailglass/operator/delivery_absence/verdict.ex`: red, same test.
- M3 a comment mentioning `Mailglass.Operator.DeliveryAbsence` added to `lib/mailglass/application.ex`: red, "the Application supervision tree has no absence child".
- Guide teeth (in-test mutations): sentence removed, exit code changed, verdict row dropped, heading removed, syntax error in a block, internal id added, healthy claim added, registration dropped, telemetry key dropped or added, opt-in sentence removed, link dropped from each of the three guides: each flagged.

## Deviations from Plan

None to scope. Process notes:

1. Commits were made on `main` as the orchestrator instructed, so the pre-commit protected-branch assertion was not applied.
2. The commit ledger `.git/gsd-plan-head-before-188-03` was created at the start; the count of 6 is the measured `rev-list` count.
3. The incident guide is referenced in the new guide as plain text (see decisions) after `mix docs --warnings-as-errors` flagged the relative link.

## Deferred Issues

Five failures in the full core gate, none touching files of this plan (docs and test-only changes):

- `Mailglass.DemoDataTest` "demo app fixture suite passes from repo root": the reference demo app has no fetched deps in this checkout (the test's own comment says it needs `--exclude requires_workspace` and is covered in CI). The plan forbids new exclusion tags, so it was not excluded.
- Four `Mailglass.Outbound.DeliveryIdempotencyKeyTest` migration tests: the local `mailglass_test` database holds `mailglass_deliveries` in both the `mailglass` and `public` schemas (verified with `information_schema`), so the test's unqualified `length(rows) == 1` sees 2. This is local database pollution, not code; I did not alter the database.

## Known Stubs

None.

## Threat Flags

None. The guide and tests add no endpoint, schema or trust boundary.

## Self-Check: PASSED

All six commits are ancestors of HEAD; the guide, both test files and this SUMMARY exist.
