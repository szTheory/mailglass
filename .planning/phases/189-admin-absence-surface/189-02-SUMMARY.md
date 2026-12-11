---
phase: 189-admin-absence-surface
plan: 02
subsystem: admin-health-overview
tags: [absence, health, all-clear-gate, card, copy]
requires: [189-01]
provides:
  - "HealthOverview.overview/1 attrs absence, absence_queued, absence_links"
  - "Two-input all-clear gate: confirmed_flowing verdict and a queued count of exactly 0"
  - "HealthOverview.absence_card/1 with closed absence_copy/4 for seven verdicts and every reason plus loading"
  - "Health scenario inventory keys absence and absence_queued"
affects: [189-03, 189-05]
status: complete
requirements: [ABSS-03]
actuals:
  tokens: 45000
  tasks: 3
  commits: 5
plan_head_before: 11d2df05
plan_head_after: 9039080e
tech-stack:
  added: []
  patterns: [closed copy clause set, card-side link eligibility, fail-closed nil default]
key-files:
  created:
    - mailglass_admin/test/mailglass_admin/operator/absence_card_test.exs
  modified:
    - mailglass_admin/lib/mailglass_admin/operator/health_overview.ex
    - mailglass_admin/test/mailglass_admin/operator/health_overview_test.exs
    - mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs
    - mailglass_admin/test/mailglass_admin/operator_live_test.exs
    - reference/persona_spec/quick_view_scenarios.ex
decisions:
  - "The card enforces link eligibility itself; callers pass absence_links and cannot show a link where none belongs."
  - "Withheld headline is 'No failed emails recorded'; its detail never confirms that emails are arriving."
  - "24 (hours per day) is the only numeric literal in the copy source; every threshold comes from the window or verdict_defaults/0."
---

# Phase 189 Plan 02: The health card and the all-clear gate Summary

"No issues found" is now reachable only for a `:confirmed_flowing` verdict with a stuck-queued count of exactly 0; the health overview shows the delivery-absence verdict in plain words in a card above the status section.

## What was built

- **Gate.** `overview/1` gains `absence`, `absence_queued` (both default nil) and `absence_links`. The all-clear clause requires `absence_flowing?/1` (matches only `%{verdict: :confirmed_flowing}`) and `queued_none?/1` (matches only `%{count: 0}`). Every other state falls to "No failed emails recorded" with a closed `withheld_detail/2` (loading, queued positive, queued unknown, not a confirmation). The literal "No issues found" exists once in admin lib.
- **Card.** `absence_card/1`: label "Delivery reports", icon plus `h2` (`data-absence-verdict`), body, next step; loading (nil or `:loading`) is `aria-busy` with "Checking delivery reports"; no `role="status"`. Non-map input falls back safely.
- **Copy.** `absence_copy/4` covers all seven verdicts and reasons, numbers from the result window merged over `verdict_defaults/0` and from evidence, tolerant of missing keys; success icon and colour only for `:confirmed_flowing`.
- **Links.** Awaiting-report link only for `:stalled`/`:unconfirmable` with a positive integer count; queued link (sentence plus "View queued emails") for any loaded verdict with a positive count; unknown kinds, zero, nil, negative and non-integer counts render nothing.
- **Pinned tests by design.** `render_overview/1` helper defaults an earned flowing result and zero queued; the Health scenario inventory carries `absence`/`absence_queued` (flowing and zero only for `northstar_normal`, nil elsewhere); the two live all-clear tests assert the interim withheld state.

## Verification

- `absence_card_test` 15 tests (tracer 5, closed copy 6, links 3, gate matrix 1), plus health_overview, glyph_contract, voice, quick_view_projection, scenario_contract, persona_drift_guard, operator_live (175 tests): all 0 failures.
- Full `cd mailglass_admin && mix verify.support_contract.admin`: **1921 tests, 0 failures, 1 excluded** (Plan 01: 1906).
- `mix compile --warnings-as-errors`, `mix format --check-formatted` (admin), `mix credo --strict lib/mailglass_admin/operator/health_overview.ex` clean; `mix mailglass_admin.assets.build --check` matches (138578 bytes, no new classes, no bundle change).
- `node --test` of the three Storybook evidence files: 42 pass.
- Count gate: one "No issues found" in admin lib. Phase-base diff gate: no migration, helper, mix.exs, lockfile or manifest edit; no test tag added.

## Mutation proofs (each reverted; `git diff` empty; files touched)

| Mutant | Change | Named tests red |
|---|---|---|
| M1 | gate removed: the generic final clause returns "No issues found" | 5: insufficient data, nil/loading, unknown/unfinished queued, unavailable, gate matrix |
| M2 | `absence_flowing?/1` also accepts `:quiet` | 1: gate matrix |
| M3 | `queued_none?/1` dropped from the all-clear clause | 2: unknown/unfinished queued withholds the all-clear, gate matrix |

## Deviations from Plan

None in behaviour. Notes:

- The scenario file's health_overview assigns and tests were edited in one `test:` commit (reference/ is demo data), with the tests asserted alongside rather than as a separate red step.
- `mix format --check-formatted` at the repo root flags `reference/persona_spec/quick_view_scenarios.ex` at line 300 (`tenant_options`, in code this plan did not touch); the admin package's format run leaves it as is. Pre-existing, not changed.
- No other live test read the old all-clear; the full gate needed no further updates.

## Known Stubs

None.

## Threat Flags

None. T-189-04 and T-189-05 mitigated: single literal, exact-match predicates, nil default, matrix and mutants M1 to M3.

## Self-Check: PASSED

Created and modified files exist; commits 757b5dfc, bb154c0d, 4fd7f661, 6e3ba0fa, 9039080e are on main.
