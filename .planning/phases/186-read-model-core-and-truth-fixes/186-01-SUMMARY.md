---
phase: 186-read-model-core-and-truth-fixes
plan: 01
subsystem: operator-read-model
tags: [ecto, postgres, read-model, absence, tenancy]
requires: []
provides:
  - Mailglass.Operator.DeliveryAbsence.read_tenant/1 and @doc false explain_queries/1
  - Mailglass.TestSupport.AbsenceFixtures (insert_delivery!/1 with :prefix, getfluent_shape!/3)
affects: [186-02, 186-03, 186-04]
status: complete
actuals:
  tokens: 9000
  tasks: 3
  commits: 4
plan_head_before: 87a6d6d3
plan_head_after: 32347031
tech-stack:
  added: []
  patterns: [single private query builder per finding, Tenancy.scope inside builder]
key-files:
  created:
    - lib/mailglass/operator/delivery_absence.ex
    - test/support/absence_fixtures.ex
    - test/mailglass/operator/delivery_absence_test.exs
  modified:
    - lib/mailglass.ex
key-decisions:
  - "Dispatched lookback hard cap 168h, stuck-queued lookback hard cap 720h, sample hard cap 100"
requirements-completed: [ABSM-02, ABSM-03, ABSM-04]
---

# Phase 186 Plan 01: Read model (DeliveryAbsence) Summary

Tenant-scoped, read-only `Mailglass.Operator.DeliveryAbsence.read_tenant/1` reporting dispatched-unconfirmed and stuck-queued deliveries separately, proven against an independent oracle matrix and a GetFluent-shape fixture.

## Tasks

| Task | Commit(s) |
|---|---|
| 1 Tracer (module, Boundary export, fixtures, tracer test) | 1c1568ed (feat), 80e1fd81 (test) |
| 2 Stuck-queued, options, explain helper | 3492747a (test) |
| 3 Oracle matrix | 32347031 (test) |

## Verification

- `mix test test/mailglass/operator/delivery_absence_test.exs --seed 0`: 16 tests, 0 failures.
- Wave check (operator, components, credo, stability contract): 320 tests, 0 failures, 1 skipped (pre-existing).
- `mix format --check-formatted`, `mix compile --warnings-as-errors`, `mix credo --strict` on touched lib/support files: clean.

## Deviations from Plan

**1. [Ordering] Full module landed in Task 1's feat commit.** The stuck-queued builder, option normalization and `explain_queries/1` were written together with the tracer rather than as a stub replaced in Task 2. Task 2's tests were then committed as `test:` and passed immediately. No behavior difference.

**2. [Process] Plan ledger file (protocol 0c) was not created before the first commit.** `plan_head_before` is the commit preceding the first task commit (87a6d6d3); `commits: 4` is measured from it.

No other deviations. No ExUnit exclusion tags added. `.planning/state.json` left unstaged.

## Known Stubs

None.

## Threat Flags

None.

## Self-Check: PASSED
