---
phase: 189-admin-absence-surface
verified: 2026-12-11T12:00:00Z
status: passed
score: 4/4 must-haves verified
covered_files:
  - .planning/phases/189-admin-absence-surface/189-01-PLAN.md
  - .planning/phases/189-admin-absence-surface/189-01-SUMMARY.md
  - .planning/phases/189-admin-absence-surface/189-02-PLAN.md
  - .planning/phases/189-admin-absence-surface/189-02-SUMMARY.md
  - .planning/phases/189-admin-absence-surface/189-03-PLAN.md
  - .planning/phases/189-admin-absence-surface/189-03-SUMMARY.md
  - .planning/phases/189-admin-absence-surface/189-04-PLAN.md
  - .planning/phases/189-admin-absence-surface/189-04-SUMMARY.md
  - .planning/phases/189-admin-absence-surface/189-05-PLAN.md
  - .planning/phases/189-admin-absence-surface/189-05-SUMMARY.md
  - docs/api_stability.md
  - lib/mailglass/operator/deliveries.ex
  - lib/mailglass/operator/delivery_absence.ex
  - mailglass_admin/docs/design-system.md
  - mailglass_admin/lib/mailglass_admin/operator/health_overview.ex
  - mailglass_admin/lib/mailglass_admin/operator_live.ex
  - mailglass_admin/test/mailglass_admin/operator/absence_card_test.exs
  - mailglass_admin/test/mailglass_admin/operator/absence_drill_in_test.exs
  - mailglass_admin/test/mailglass_admin/operator/absence_links_test.exs
  - mailglass_admin/test/mailglass_admin/operator/absence_live_test.exs
  - mailglass_admin/test/mailglass_admin/operator/absence_scenarios_test.exs
  - mailglass_admin/test/mailglass_admin/phase189_absence_contract_test.exs
  - mailglass_admin/test/support/absence_live.ex
  - mailglass_admin/test/support/operator_fixtures.ex
  - reference/demo_app/storybook/areas/_areas.index.exs
  - reference/demo_app/storybook/areas/delivery_absence.story.exs
  - reference/demo_app/storybook/areas/health_overview.story.exs
  - reference/persona_spec/absence_scenarios.ex
  - reference/persona_spec/quick_view_scenarios.ex
  - test/mailglass/operator/deliveries_absence_filter_test.exs
covered_digest: "v4:sha256:4c6017906df860ad0c510e1ccbaf7b5e51f563acae8c1829fc111ee158d5b2a9"
behavior_unverified: 0
---

# Phase 189: Admin Absence Surface Verification Report

**Goal:** An operator opening the admin health overview sees the selected account's delivery-absence verdict in plain words and can drill into the deliveries behind it.
**Status:** passed. **Re-verification:** Yes, after review fixes WR-01 and WR-02 (fingerprint refresh; all four criteria re-confirmed against current code).

## Commands run (this verification, not SUMMARY claims)

- `mix compile --warnings-as-errors`: clean. `mix format --check-formatted` (root): clean.
- `mix test test/mailglass/operator test/mailglass/docs_contract_test.exs test/scripts/brand_design_md_test.exs --seed 0`: 354 tests, 0 failures.
- `mix mailglass.docs.check`: OK. `mix mailglass.stability.check`: passed.
- `cd mailglass_admin`: `mix format --check-formatted` clean; `mix mailglass_admin.assets.build --check` matches (138578 bytes); `mix verify.support_contract.admin`: 2003 tests, 0 failures, 1 excluded (re-run after the fix commits).
- `node --test` on the three Storybook evidence files (`scripts/check_phase174_evidence.test.cjs`, `scripts/check_phase175_evidence.test.cjs`, `mailglass_admin/e2e/support/storybook-axe.test.cjs`): 42 pass, 0 fail.
- The six absence test files re-run `--seed 0 --trace` to read the named tests below.

## Review-fix addendum (fb67aef7, 32f908c4, 16096ea7)

- WR-02 (fb67aef7): `start_absence_read/2` in `operator_live.ex` now returns the socket unchanged when a read for the same Account is already `:loading` (`absence_in_flight?/2`), so delivery_updated bursts no longer restart the legs and a busy Account's card can settle. Mutation-proven this verification: removing the `absence_in_flight?` clause turns `absence_live_test` "delivery updates while a read is in flight keep it: one read per leg, then it settles" (five rapid delivery_updated broadcasts) red (22 tests, 1 failure); restored, the file is byte-identical to HEAD. It also asserts the card stays "Checking delivery reports" and never shows "No issues found" while loading, so criterion 1 is unaffected.
- WR-01 (16096ea7): documentation only. A comment in `delivery_absence.ex` and a sentence in `mailglass_admin/docs/design-system.md` (now a covered file) record that the awaiting-report list can include recently deferred rows the verdict excludes, so the card prints no count beside that link. No behavior change; criterion 2 unaffected.

## Success criteria

| # | Criterion | Status | Named passing tests |
|---|---|---|---|
| 1 | Verdict in words; "No issues found" unreachable except `:confirmed_flowing` | VERIFIED | `phase189_absence_contract_test` "every verdict and reason crossed with the queued shapes", "an unknown, missing or malformed verdict never earns it", "the literal is gated by both predicates and exists once"; `absence_card_test` "gate matrix: No issues found only for confirmed_flowing with a known-zero queued count", "an unknown or unfinished queued count withholds the all-clear for a flowing verdict", "nil and :loading render the loading card and withhold the all-clear", "an unavailable result never reads as an all-clear"; `absence_live_test` ten failure-shape tests (verdict and queue reads raise, exit, malformed, time out all fail closed) plus real-database tests (flowing with zero queued earns it; one real stuck queued row and a single delivered email do not); contract detectors have-teeth block (mutation M8 recorded in 189-03 SUMMARY). Words: "every verdict and reason has a heading, body and next step". |
| 2 | Follow the card link to the filtered deliveries | VERIFIED | `absence_links_test` "following the links over real rows: the awaiting-report link lists the unconfirmed row and not the delivered one" and "the queued link lists the queued row and not the sent one"; href tests for stalled and unconfirmable; `absence_drill_in_test` "absence=awaiting_report lists only the sent-but-unconfirmed row", chip, Remove and Clear; `deliveries_absence_filter_test` parity matrix (filter lists the same rows the read model counts, shared predicates via `restrict/3`). Eligibility: "an awaiting-report link renders only for stalled and unconfirmable" (card and contract). |
| 3 | No account selected: select-an-account state, no read, no aggregation | VERIFIED | `absence_live_test` "no Account, no read: two Accounts and no tenant_id shows the chooser and reads nothing" (asserts "Choose an Account", no card, no verdict read, no queue read) and "zero Accounts shows no card and reads nothing"; `phase189_absence_contract_test` "two Accounts and no tenant_id read nothing and ask for an Account", "the readers run only through the guarded helpers with one binary Account id", "each read model function is referenced once in admin lib", "the selected Account is the only one read and its list excludes the other's rows"; `absence_live_test` "the selected Account is the only one read" and stale-result discard. |
| 4 | Storybook shows every verdict plus loading with realistic data at mobile width | VERIFIED (static plus parse; see note) | `absence_scenarios_test` "verdict ids equal the core verdict list, so a new verdict needs a state" (compares `AbsenceScenarios.verdict_ids()` to `DeliveryAbsence.verdicts()`, so the seven verdicts are covered and a new one breaks the test), "ids are the verdicts, the loading state, then the two whole screens", "loading carries no result, so no state defaults to a flowing verdict", "the seven verdicts show their word heading and verdict marker", "loading is a busy card that is not an all-clear", "no state has an inline fixed width, the card can shrink and every link is 44px high", "the story parses, is an iframe, is generated from the scenario ids and frames 375px", "the Health story passes the absence assigns to the production overview", "only the northstar Health scenario can render the all-clear". I also parsed `delivery_absence.story.exs` with `Code.string_to_quoted!`: parses. |

**Score:** 4/4.

## Requirements

| Req | Status | Evidence |
|---|---|---|
| ABSS-03 | SATISFIED | Criteria 1 to 3 (card, gate, links, filter, no-account state) |
| ABSS-04 | SATISFIED | Criterion 4 |

## Honest limits

- The Storybook story file lives under `reference/demo_app`, whose deps are absent here, so the story was not compiled or served. It was verified by parse (`Code.string_to_quoted!`), by static inspection (variations generated from `AbsenceScenarios.ids()`, 375px frame, iframe container), and by the scenario test, which renders the same scenario assigns through the production card and overview components. A story-only runtime error (for example a Phoenix Storybook API mismatch) would not be caught by these checks. The existing Health story uses the same pattern.
- Real-width browser and Axe evidence for the new story was deliberately not run (D-06). It is the owner-reviewed live-screen step at milestone close and does not block ABSS-03 or ABSS-04 (D-52: no owner UAT row is created).

## Anti-patterns

None blocking. `mix credo --strict` was not re-run here; SUMMARYs report only a pre-existing complexity finding on `assign_delivery_state`. The working tree has an untracked `189-REVIEW.md` and a modified `.planning/state.json`, neither part of the covered files.

## Human verification

None required (D-52).

---

_Verified: 2026-12-11T09:00:00Z_
_Verifier: Claude (gsd-verifier)_
