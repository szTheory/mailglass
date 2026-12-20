---
phase: 189-admin-absence-surface
plan: 05
subsystem: admin-operator-live
tags: [absence, async, start_async, all-clear, fail-closed, test-seam]
requires: [189-01, 189-02]
provides:
  - "OperatorLive absence and absence_queued assigns with two tagged start_async legs"
  - "OperatorFixtures.arm_absence_reader!/1,2, clear_absence_reader!/0 global test registry"
  - "AbsenceLive.seed_flowing!/1, failure_readers/0, queue_failure_readers/0, recording and blocking readers"
affects: [189-03, 189-04]
status: complete
requirements: [ABSS-03]
actuals:
  tokens: 60000
  tasks: 3
  commits: 4
plan_head_before: c29da423
plan_head_after: 14241d84
tech-stack:
  added: []
  patterns: [tagged async result with stale-discard, guarded Task.yield read, persistent_term test registry assigned from the on_mount hook]
key-files:
  created:
    - mailglass_admin/test/mailglass_admin/operator/absence_live_test.exs
  modified:
    - mailglass_admin/lib/mailglass_admin/operator_live.ex
    - mailglass_admin/test/support/operator_fixtures.ex
    - mailglass_admin/test/support/endpoint_case.ex
    - mailglass_admin/test/support/absence_live.ex
    - mailglass_admin/test/mailglass_admin/operator_live_test.exs
decisions:
  - "A settled result is reused for 30 seconds (monotonic clock) on PubSub refresh; retry_health, handle_params and an Account change always re-read."
  - "Each read runs in an inner Task under Task.yield with brutal_kill; raise, exit, timeout and malformed shapes all collapse to the unavailable verdict or a nil queue count."
  - "The registry is a single :persistent_term map (atomic put), not guarded by :global.trans, since there is no read-modify-write."
---

# Phase 189 Plan 05: The async verdict and queue legs Summary

The overview now reads the selected Account's delivery-absence verdict and stuck-queued count asynchronously, and "No issues found" is reachable on the live page only through a real flowing verdict plus a real zero queue count.

## What was built

- **Legs.** `assign_overview_state/3` ends in `start_absence_read/2`. With an Account it sets `absence` to `:loading`, clears the queue count and starts `:absence` and `:absence_queued` via `start_async`, each returning `{tenant_id, result}`. With no Account it resets everything and starts nothing. `clear_surface_state/1` resets the four assigns.
- **Fail closed.** `guarded_read/2` wraps the reader in a rescued and caught `Task.async` with `Task.yield` (8 s default) then `brutal_kill`. A verdict is accepted only as a map with an atom `:verdict`, otherwise the unavailable map; a queue result only with `stuck_queued.count` a non-negative integer, otherwise nil.
- **Stale discard.** `handle_async` applies a result only when its tag equals both `selected_tenant_id` and `absence_for`.
- **Coalescing.** `refresh_visible_state/1` passes `force_absence?: false`; a map result under 30 seconds old for the same Account is kept.
- **References.** `DeliveryAbsence.verdict/2` and `read_tenant/1` are each captured once in admin lib; no `telemetry` option anywhere.
- **Seam.** `arm_absence_reader!/2` stores `reader`, `queue_reader`, `timeout_ms` in `:persistent_term`; `TestOperatorHook.on_mount/4` assigns only the armed parts; `reset!/0` clears it.

## Verification

- `absence_live_test.exs`: 20 tests, 0 failures (3 real-database, 2 loading/seam, 5 verdict failure shapes, 5 queue failure shapes, no-Account x2, scoping, stale, coalescing).
- `operator_live_test.exs` + `absence_live_test.exs`: 196 tests, 0 failures.
- Full `cd mailglass_admin && mix verify.support_contract.admin`: **1942 tests, 0 failures, 1 excluded** (Plan 02: 1921).
- `mix compile --warnings-as-errors`, `mix format --check-formatted` clean; `mix mailglass_admin.assets.build --check`: bundle matches (138578 bytes, no class change).
- `mix credo --strict lib/mailglass_admin/operator_live.ex`: only the pre-existing complexity finding on `assign_delivery_state` (21 vs 17), untouched by this plan.
- Count gates: one `DeliveryAbsence.verdict` reference, one `read_tenant` reference, zero `telemetry: true`. Phase-base diff gate: no migration, helper, mix.exs or lockfile edit; no test tag added.

## Mutation proofs (each reverted from a backup copy; `git status` clean; files touched)

| Mutant | Change | Named tests red |
|---|---|---|
| M4 | unavailable card rendered with `text-success` | 5: "a verdict read that raised/exited/malformed/unavailable/timed_out shows the unavailable card and keeps the overview" |
| M5 | `handle_async(:absence, ...)` applies without the tag comparison | 1: "a result arriving after the Account was cleared is not applied" (the `absence` assign) |
| M6 | same for `handle_async(:absence_queued, ...)` | 1: same stale test (the `absence_queued` assign) |
| M7 | no-Account branch of `handle_params` starts a read for a fixed Account | 3: both "no Account, no read" tests and the stale test |

## Deviations from Plan

None in behaviour. Notes:

- Task 3's first flipped test also asserts the "in this period" wording per plan; the second re-renders after `render_async` because `retry_health` returns the loading state first.
- Test seed rows use `status: :sent` with `last_event_type: :delivered` (`:delivered` is not a valid delivery status).
- The flipped tests and new withheld test arm readers locally; no shared setup defaults to a flowing reader.
- An `[error] GenServer terminating` log appears in the suite from existing tests that deliberately arm `:unexpected` reader faults; it is not from this plan.

## Known Stubs

None.

## Threat Flags

None. T-189-06 to T-189-09 mitigated: server-held Account id only, tag comparison on both legs, timeout plus unavailable mapping, no telemetry option; covered by M4 to M7.

## Self-Check: PASSED

Created and modified files exist; commits 6f3a50eb, 8cf25d6e, ad5daaa9, 14241d84 are on main.
