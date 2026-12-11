---
phase: 186-read-model-core-and-truth-fixes
plan: 03
subsystem: operator-read-model
tags: [contract-test, tenant-isolation, read-only, moduledoc-truth]
requires: [186-01]
provides:
  - DeliveryAbsence isolation, guard, read-only contract tests
  - Outbound moduledoc pointing at the stuck-queued finding, pinned to callables
affects: [lib/mailglass/outbound.ex]
tech-stack:
  patterns: [AST-scan contract with teeth, moduledoc claim-to-callable contract]
key-files:
  created:
    - test/mailglass/operator/delivery_absence_contract_test.exs
    - test/mailglass/outbound_moduledoc_contract_test.exs
  modified:
    - test/mailglass/schema_isolation_integration_test.exs
    - lib/mailglass/outbound.ex
decisions:
  - Error-propagation behavioral test dropped; structural no-rescue scan is the proof (see deviations)
metrics:
  tasks: 2
  files: 4
status: complete
actuals:
  tasks: 2
  commits: 3
plan_head_before: 39d896c16141c0b3c60121347a0907846fa31564
plan_head_after: b84e5d24605e3135dc2afdac2aa8199ff4010823
commits: 3
requirements: [ABSM-04, TRUTH-01]
---

# Phase 186 Plan 03: Contract and isolation tests, Outbound moduledoc truth Summary

Two-tenant isolation, tenant guard, AST read-only scan (with teeth) and snapshot checks for `DeliveryAbsence`, plus a corrected `Outbound` moduledoc whose claims are pinned to real callables.

## Commits

- 5c4ae18c test: DeliveryAbsence contract test and schema-isolation describe
- fa971b08 fix: Outbound moduledoc names `DeliveryAbsence.read_tenant/1` as the detection mechanism; "not currently auto-reconciled" kept verbatim
- b84e5d24 test: Outbound moduledoc claim-to-callable contract with teeth

## Verification

- `mix test` contract + schema isolation (seed 0): 15 tests, 0 failures, also with `MAILGLASS_SCHEMA=mailglass`.
- `mix test` outbound moduledoc contract + stability + docs contract (seed 0): 82 tests, 0 failures.
- `mix format --check-formatted`, `mix credo --strict` on touched files, `mix compile --warnings-as-errors`: clean.
- `docs_contract_test.exs` byte-identical to PHASE_BASE; `outbound.ex` diff is moduledoc-only (3 insertions, 1 deletion).

## Deviations from Plan

**1. [Plan-permitted] Error-propagation test dropped.** `Ecto.Adapters.SQL.Sandbox` runs each query in a savepoint, so a failing `SELECT 1/0` does not abort the transaction and a later `read_tenant/1` succeeds. As the plan specified, the test was removed and the structural scan (no `rescue`/`try`/`catch` in `delivery_absence.ex`) is the remaining proof for T-186-10.

**2. [Rule 1 - Bug, test-only]** Scanner's Events-append match initially required `[:Events]` exactly and missed `Mailglass.Events.append`; changed to match on the last alias segment. Caught by the teeth test before commit.

No changes to `lib/mailglass/operator/delivery_absence.ex`.

## Known Stubs

None.

## Threat Flags

None.

## Self-Check: PASSED

All created files exist; commits 5c4ae18c, fa971b08, b84e5d24 are ancestors of HEAD.
