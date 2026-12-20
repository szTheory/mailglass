---
phase: 190-sender-domain-preflight-gated-cuttable
plan: 01
subsystem: planning
tags: [preflight, resend, decision-record, cut]
requires: []
provides:
  - "PREF-01 NO-GO decision record with evidence URLs and flip rule"
  - "PREF-02 and PREF-03 relocated to Future Requirements"
  - "Phase 191 hand-off for TRUTH-03"
affects: [191]
status: complete
requirements-completed: [PREF-01]
actuals:
  tokens: 4500
  tasks: 1
  commits: 2
plan_head_before: 8e1926aa89fcc980762c80a1bc2fcc686c1c95a9
plan_head_after: 853a7bd5
tech-stack:
  added: []
  patterns: []
key-files:
  created: []
  modified:
    - .planning/REQUIREMENTS.md
    - .planning/ROADMAP.md
decisions:
  - "NO-GO: a Resend sending_access key gets 401 restricted_api_key on GET /domains, so the preflight would report unverifiable for the sending-only cohort. Flip rule: a documented restricted-key domains scope, or an adopter who supplies a full-access key."
---

# Phase 190 Plan 01: NO-GO decision record and cut mechanics Summary

PREF-01 is recorded as NO-GO: Resend documents that a sending-only key "Can only send emails" and returns 401 `restricted_api_key` for other actions, so a domains preflight needs a full-access key that adopters should not hold in an app. PREF-02 and PREF-03 moved to Future Requirements with the flip rule. No library code, Mix task, config key or guide was shipped.

## Tasks and commits

| Task | Commit | Notes |
|---|---|---|
| 1 | 853a7bd5 `docs` | REQUIREMENTS.md (PREF-01 complete, PREF-02/03 moved, traceability, coverage footnote by hand), ROADMAP.md (Phase 190 closed as NO-GO, cut; plan 1/1; Phase 191 hand-off) |
| plan | ca4ec34f `docs` | 190-01-PLAN.md |

## Deviations from Plan

None - plan executed exactly as written. The progress-table Complete marking is left to `phase.complete`. A grep of `guides docs lib README* mix.exs .planning/publish` found no document describing a planned sender-domain preflight (the only hits are the unrelated `:preflight_rejected` send error), so no docs outside `.planning` changed and the docs checks were not needed.

## Known Stubs

None.

## Self-Check: PASSED

- 190-01-PLAN.md and both modified planning files exist; commits ca4ec34f and 853a7bd5 are in HEAD history; the plan's automated grep passes.
