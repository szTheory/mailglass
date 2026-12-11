---
phase: 189-admin-absence-surface
plan: 03
subsystem: admin-operator-live
tags: [absence, links, contract-test, mutation-proof, prohibitions]
requires: [189-01, 189-02, 189-05]
provides:
  - "OperatorLive.absence_links/5 (pure) and the absence_links= wiring at the overview render site"
  - "absence_links_test.exs: hrefs, eligibility through the live page, follow-the-link over real rows"
  - "phase189_absence_contract_test.exs: mutation-proven prohibition contract with a detectors-have-teeth block"
affects: [189-04]
status: complete
requirements: [ABSS-03]
actuals:
  tokens: 40000
  tasks: 2
  commits: 3
plan_head_before: e3f23d2baf20a2a3e3244d8ebbdbe6c7c32ad846
plan_head_after: aab24685dce4b4cbf4eb6eecf15e7f041e7dd59d
tech-stack:
  added: []
  patterns: [AST source detectors with synthetic teeth fixtures, closed kind-string clauses, card-side link eligibility]
key-files:
  created:
    - mailglass_admin/test/mailglass_admin/operator/absence_links_test.exs
    - mailglass_admin/test/mailglass_admin/phase189_absence_contract_test.exs
  modified:
    - mailglass_admin/lib/mailglass_admin/operator_live.ex
decisions:
  - "Link windows come from data: stall_lookback_hours of the verdict result for the awaiting link, lookback_hours of the queue shape for the queued link; a missing window leaves the Health default."
  - "The contract's reader detector allows sample_limit beside tenant_id for the queue reader (not an identity key) and requires the verdict reader's second argument to be the literal empty list."
---

# Phase 189 Plan 03: The drill-in links and the prohibition contract Summary

A stalled or unconfirmable card and any positive stuck-queued count now open the filtered Deliveries list for the one selected Account, and a mutation-proven contract test pins that no verdict but a confirmed-flowing one with a known-zero queue can read as fine and nothing reads across Accounts.

## What was built

- **Links.** `absence_links/5` in `OperatorLive` returns the awaiting-report and not-handed-off items in a fixed order. Paths are `build_path_with_view/3` over `health_filters/1` (server-held Account and window only) plus a closed kind string (two-clause function, never `Atom.to_string` on data) and the finding's own window. Counts are read tolerantly; the card still decides eligibility (Plan 02). Provider, search and event filters from the page URL never reach a link.
- **Link tests.** 9 tests in `absence_links_test.exs` (async: false): hrefs for stalled and unconfirmable with the 168-hour window and no stray filters; no link for the five other verdicts, loading, zero or missing count; queued sentence and link with the 720-hour window; zero, raising, malformed and timed-out queue reads show nothing; follow-the-link over real rows lists only the unconfirmed row (not the delivered one) and only the queued row (not the sent one).
- **Contract.** 26 tests in `phase189_absence_contract_test.exs` (async: false, no tag): teeth block (patterns, literal-gating detector, literal counter, reader-call detector, reference counter), all-clear matrix (every verdict x reason x four queued shapes), literal gated and exactly one in lib, five verdict-read and five queue-read failure shapes through the real LiveView, no cross-Account (source detector, single reference per read function, two-Account no-read, Account A only with Account B's row absent from the list), copy vocabulary and icons, link eligibility per verdict.

## Verification

- `absence_links_test` 9 tests; with absence_live, absence_card and absence_drill_in: 52 tests, 0 failures.
- Contract file: **26 tests, 0 failures** (`--seed 0`).
- Full `cd mailglass_admin && mix verify.support_contract.admin`: **1977 tests, 0 failures, 1 excluded** (Plan 05: 1942; 1942 + 9 + 26 = 1977, so both new files run in the lane). `mix.exs` has no `test_paths` or `test_pattern`.
- `mix compile --warnings-as-errors`, `mix format --check-formatted`, `mix mailglass_admin.assets.build --check` (138578 bytes, no class change) clean. `mix credo --strict lib/mailglass_admin/operator_live.ex`: only the pre-existing complexity finding on `assign_delivery_state` (21 vs 17), untouched.
- Count gates: one `DeliveryAbsence.verdict` and one `read_tenant` reference, zero `telemetry: true`; phase-base diff gate green (no migration, helper, mix.exs or lockfile edit, no test tag added).

## Mutation proofs (each reverted with `git checkout`, files touched; working tree clean afterwards)

| Mutant | Change | Named tests red |
|---|---|---|
| M8 | generic final `cond` clause returns "No issues found" | 13: "every verdict and reason crossed with the queued shapes", "an unknown, missing or malformed verdict never earns it", "the literal is gated by both predicates and exists once", and the ten failure-shape tests |
| M9 | awaiting-report link also eligible for `:silent` | 1: "an awaiting-report link renders only for stalled and unconfirmable" |
| M10 | verdict reader called with `telemetry: true` | 2: "the readers run only through the guarded helpers with one binary Account id", "the selected Account is the only one read..." (recorded opts no longer `[]`) |
| M11 | verdict reader called with a list of Account ids | 2: same two tests |
| M12 | unavailable card rendered with `hero-check-circle` and `text-success` | 6: "every verdict and reason crossed with the queued shapes" and the five "a verdict read that ... renders the unavailable card" tests |
| M13 | the stalled heading reads "Delivery reports have stalled" | 1: "no verdict, reason or loading state uses internal vocabulary" |
| M14 | `queued_none?/1` also accepts nil | 6: "every verdict and reason crossed with the queued shapes" and the five "a queue read that ... beside a flowing verdict shows no all-clear" tests |

## Deviations from Plan

None in behaviour. Notes:

- M14: the plan expected Tests 1 and 2 red. Test 2 (the source-gating detector) correctly stays green, because the mutation leaves both predicates in the clause; the behavioural matrix and the five queue-failure tests catch it. The detector's job is placement, the matrix's job is predicate strength.
- The link implementation was written before its test file ran (the tests passed on the first run), so there was no separate red step; the mutation table above is the teeth evidence.
- Test 4's two-Account case uses the existing `test-tenant` and one `other-tenant` row inserted for the test.

## Known Stubs

None.

## Threat Flags

None. T-189-10 to T-189-13 mitigated: link paths built from server-held Account and closed kinds, card-side positive-count eligibility, contract file in the lane with a non-zero count (26, total 1977), queue rule crossed in the matrix and covered by M14.

## Self-Check: PASSED

Created and modified files exist; commits 14ed2c1b, 0db2e51f, aab24685 are on main.
