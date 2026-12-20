---
phase: 189-admin-absence-surface
plan: 01
subsystem: operator-read-model-and-admin-deliveries
tags: [absence, drill-in, deliveries-filter, url-param, chip]
requires: [188-01]
provides:
  - "DeliveryAbsence.restrict/3 (@doc false): the candidate and stuck-queued predicates applied to any Delivery query"
  - "Deliveries :absence filter (:awaiting_report | :not_handed_off) delegating to restrict/3"
  - "Admin absence URL parameter: closed-enum cast, invalid-value note, hidden input, removable chip"
affects: [189-02, 189-03]
status: complete
requirements: [ABSS-03]
actuals:
  tokens: 60000
  tasks: 3
  commits: 6
plan_head_before: 9375bc55b47e456e53a8074521057333ff5c3d37
plan_head_after: c6983d1df638dc5e0d1f2d61e2c92d4fe3cec760
tech-stack:
  added: []
  patterns: [one private apply_* predicate per finding shared by the read model and the filter, closed two-value enum from URL to core]
key-files:
  created:
    - test/mailglass/operator/deliveries_absence_filter_test.exs
    - mailglass_admin/test/support/absence_live.ex
    - mailglass_admin/test/mailglass_admin/operator/absence_drill_in_test.exs
  modified:
    - lib/mailglass/operator/delivery_absence.ex
    - lib/mailglass/operator/deliveries.ex
    - mailglass_admin/lib/mailglass_admin/operator_live.ex
    - mailglass_admin/test/mailglass_admin/copy_contract_test.exs
    - docs/brand-v2-compatibility.md
decisions:
  - "restrict/3 applies predicates only; the Deliveries query already carries tenant equality and Tenancy.scope, and restrict/3 validates the tenant through the same window_context/1 the reads use."
  - "The hidden absence input sits last in the filter form, because an existing layout test addresses the first child div of #operator-filters."
  - "Chip phrases are recorded in copy_contract @status_phrases as :not_a_status (they name a filter, not a delivery status badge)."
---

# Phase 189 Plan 01: The drill-in filter, from core predicate to the Deliveries URL Summary

`absence=awaiting_report|not_handed_off` now lists exactly the rows a delivery-absence finding counts, for the selected Account, through predicates defined once and shared with `read_tenant/1`; the filter survives filter commits, shows as a removable chip in words, and is cleared by Remove and Clear filters.

## What was built

- **Core.** `dispatched_query`, `candidate_query` and `stuck_queued_query` were split into private `apply_dispatched/2`, `apply_candidate/1` and `apply_stuck_queued/2` with no change to the produced queries (all 278 existing operator tests stay green). `restrict/3` applies `apply_dispatched` then `apply_candidate` for `:awaiting_report` and `apply_stuck_queued` for `:not_handed_off`; any other kind raises ArgumentError; a blank tenant raises through `window_context/1`.
- **Deliveries.** `maybe_filter_absence/3` in `scoped_query/2` (nil and "" no-op, two atoms delegate, anything else raises). No predicate lives in `deliveries.ex`. Moduledoc states the window caveat.
- **Admin.** `"absence"` default, `@absence_values`, `normalize_enum_filter` with error, `filter_error_map` entry, invalid-note line, `cast_enum` into `load_deliveries_page`, query key. Hidden `filters[absence]` input, chip with `data-testid="filters-absence-chip"` and a `min-h-11` Remove link, `absence_chip_text/1` closed two-clause function.
- **Tests.** Core: 9 tests (tracer, parity matrix with boundary rows for both kinds against literal id sets and `read_tenant` counts, isolation, validation, window composition). Admin: 8 tests (tracer, no-filter, invalid note, chip words and 44 px Remove, survives Provider change, Remove and Clear filters drop it, filtered-empty pane).

## Verification

- `mix test test/mailglass/operator`: 278 tests, 0 failures; `mix compile --warnings-as-errors` clean; root `mix format --check-formatted` clean.
- Admin: `absence_drill_in_test`, `filter_commit_test`, `operator_live_test`, `token_parity_test`, `glyph_contract_test`: 235 tests, 0 failures.
- Full `cd mailglass_admin && mix verify.support_contract.admin`: 1906 tests, 0 failures, 1 excluded (pre-existing exclusion).
- `mix mailglass_admin.assets.build --check`: matches (138578 bytes). Only existing Tailwind classes were used; no bundle change.
- Guards: `terminal == false` count 1 in `delivery_absence.ex`, 0 in `deliveries.ex`; atom-creating call count 1 in `operator_live.ex`; phase-base diff gate (no migration, lockfile, test-helper, mix.exs edit, no tag line added) exits 0. Lockfiles untouched after `mix deps.get`.

## Mutation proofs (each reverted, files touched)

| Mutant | Change | Result |
|---|---|---|
| F1 | swap the two kinds passed to `restrict/3` in `deliveries.ex` | 5 tests red, including both parity tests |
| F2 | `restrict(:awaiting_report)` skips `apply_candidate` | 2 red: the tracer and the awaiting_report parity matrix |
| F3 | `apply_stuck_queued` queued-after `<=` to `<` | 1 red: the not_handed_off parity test (exactly-15-minute row) |
| M-hidden | remove the hidden `filters[absence]` input | 1 red: "the filter survives a Provider change" |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Copy contract rejected the chip phrases**
- **Found during:** full `mix verify.support_contract.admin` after Task 3
- **Issue:** `copy_contract_test` scans for capitalised status words ("Sent", "Queued") at phrase start and failed on the two chip phrases.
- **Fix:** recorded both in `@status_phrases` as `:not_a_status` and moved the planned-entries count 22 to 24 (the phrases name a filter, not a status badge).
- **Files modified:** `mailglass_admin/test/mailglass_admin/copy_contract_test.exs`
- **Commit:** 212e35a4

**2. [Rule 3 - Blocking] Brand v2 compat table lacked the DeliveryAbsence modules**
- **Found during:** the same lane run
- **Issue:** `brand_v2_compat_policy_test` ("every Mailglass.Operator module has a module row") failed on `Mailglass.Operator.DeliveryAbsence` and `.Verdict`, left unlisted by Phases 186 to 188; not caused by this plan's code, but it blocks the plan's admin gate.
- **Fix:** added two `module` rows to `docs/brand-v2-compatibility.md`.
- **Commit:** c6983d1d

**3. [Rule 1 - Layout test] Hidden input placement**
- The first placement (first child of `#operator-filters`) broke the existing Phase 185 test that addresses `#operator-filters > div:first-child`; moved the input to the end of the form. No behaviour change.

### Notes

- `mix credo --strict lib/mailglass_admin/operator_live.ex` reports one refactoring finding, `assign_delivery_state` cyclomatic complexity 21 (max 17). It is identical on the file at HEAD before this plan (checked on a scratch copy), so it is pre-existing and was not touched; no new issue came from this plan's code.
- Plan 189-01 touched `docs/` and a copy-contract list that later plans' tests may also edit (the 22 to 24 count).

## Known Stubs

None.

## Threat Flags

None. The filter is read-only and tenant-scoped; no migration, event or telemetry added. T-189-01 to T-189-03 mitigated as planned.

## Self-Check: PASSED

Created files exist; commits 3722a89a, 0e814893, 30cd404d, d27d10ca, 212e35a4, c6983d1d are on main.
