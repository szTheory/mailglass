---
phase: 189-admin-absence-surface
plan: 04
subsystem: storybook-and-guides
tags: [absence, storybook, scenarios, drift-test, guides]
requires: [189-02, 189-05]
provides:
  - "MailglassDemo.AbsenceScenarios: verdict_ids/0, ids/0, scenario/1, card_assigns/1, overview_assigns/1"
  - "Storybook.Areas.DeliveryAbsence story (10 states, 375 px frame) and the Areas index entry"
  - "Health story passes absence and absence_queued to the production overview"
  - "absence_scenarios_test.exs: drift, render, mobile-structure, story-file and pinned-inventory contracts"
affects: []
status: complete
requirements: [ABSS-04]
actuals:
  tokens: 30000
  tasks: 3
  commits: 3
plan_head_before: c4f609813be2c9c7106aa3a57854ea2e05c46f9d
plan_head_after: 68a62d56a2f54ecbd566132eca51b7711353c8e0
tech-stack:
  added: []
  patterns: [one scenario module generates the story, verdict drift test, source-scan story contract]
key-files:
  created:
    - reference/persona_spec/absence_scenarios.ex
    - reference/demo_app/storybook/areas/delivery_absence.story.exs
    - mailglass_admin/test/mailglass_admin/operator/absence_scenarios_test.exs
  modified:
    - reference/demo_app/storybook/areas/_areas.index.exs
    - reference/demo_app/storybook/areas/health_overview.story.exs
    - mailglass_admin/docs/design-system.md
    - docs/api_stability.md
decisions:
  - "The Axe selected-case set, approval file, pinned manifest JSON and e2e specs are not extended; the new story is covered by structural tests of the production components."
  - "Story headings and notes are written to be true of the real card copy (for example the stalled heading is 'Delivery reports have slowed or stopped', not the plan's illustrative wording)."
---

# Phase 189 Plan 04: Storybook for every verdict, and the guide note Summary

Every delivery-absence verdict, the loading state and two whole screens now have a Storybook state rendered by the production card and overview at a 375 px frame, generated from one scenario module that a drift test ties to `DeliveryAbsence.verdicts/0`.

## What was built

- **Scenario module.** `MailglassDemo.AbsenceScenarios` holds the seven verdict ids as a literal, ten story ids, realistic Northstar Outfitters data (412 sent, 38 waiting, 2026 dates) and drill-in links in the production path shape. Whole screens merge `QuickViewScenarios.health_overview/1` (northstar for the unconfirmable screen, fjordline for the stalled screen) with absence, queued count and links. No state defaults to a flowing verdict; loading is `nil`. Carries the sibling Boundary guard.
- **Story.** `delivery_absence.story.exs`: iframe container, variations generated from `AbsenceScenarios.ids()`, `max-width: 375px` frame, hooks on the wrapper only, `render_case/1` picks card or overview by assigns.
- **Health story.** `absence`, `absence_queued` passed to the overview (links `[]`); only northstar still renders "No issues found".
- **Guides.** The all-clear sentence now states the gate; one paragraph describes the card. `api_stability.md` notes the admin package reads `read_tenant/1`.

## Stories and states added (for the owner runbook)

Storybook > Areas > "Delivery reports" (`delivery_absence`), states in order (each heading is the Storybook description):

1. `confirmed_flowing` - Delivery reports are arriving
2. `quiet` - Nothing to judge, with three emails still queued (queued sentence and link)
3. `stalled` - Delivery reports have slowed or stopped (link, 38 emails)
4. `silent` - No email sent for longer than usual
5. `unconfirmable` - Delivery reports cannot be confirmed (link, 38 emails)
6. `insufficient_data` - A new Account with little history
7. `unavailable` - The check did not finish
8. `loading` - The check is still running
9. `whole_screen_unconfirmable` - Health without an all-clear (status reads "No failed emails recorded", no issue list)
10. `whole_screen_stalled_long_unicode` - A stalled card above every other problem (eight issues below the card)

Also: Storybook > Areas > "Health overview" now passes the absence assigns (northstar all-clear, the other four states not).

## Verification

- `absence_scenarios_test.exs`: 24 tests, 0 failures. With quick_view_projection, scenario_contract and persona_drift_guard: 79 tests, 0 failures (seed 0).
- Health guide and trust-doc tests: 26, 0 failures. Core `docs_contract_test` and `brand_design_md_test` green. `mix mailglass.docs.check` OK.
- Full `cd mailglass_admin && mix verify.support_contract.admin`: **2001 tests, 0 failures, 1 excluded** (Plan 03: 1977; +24 new file, so it runs in the lane, no new tag).
- `mix format --check-formatted` clean at the root and in admin; credo shows only pre-existing findings in untouched files (none in the new module or test).
- Pinned-inventory gate against the phase base: exit 0; added-docs internal-id gate: exit 0; `node --test` of the three evidence files: 42 pass.
- Limit: the demo app's dependencies are not fetched here, so the story files are parse-checked only (`Code.string_to_quoted!/1`) and the production components are rendered directly; the demo browser lane compiles the story when it runs.

## Deviations from Plan

- Task 1's tests and module were committed together, and the story-file tests in the same file were red until Task 2's story existed (the plan's tests-first ordering was followed in the working tree, not as a separate red commit).
- Story headings and notes use the real card wording instead of the plan's illustrative example sentence (Rule 1: the claim must be true of what renders).
- Nothing else; no auto-fixes needed.

## Known Stubs

None.

## Threat Flags

None.

## Self-Check: PASSED
