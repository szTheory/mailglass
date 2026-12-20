---
phase: 186-read-model-core-and-truth-fixes
plan: 02
subsystem: operator-read-model
tags: [operator, projection, email-components, mutation-testing]
requires: []
provides:
  - dispatched_at key on Mailglass.Operator.Deliveries list and detail rows
  - Rendered-output mail-client defense detectors with mutation teeth
affects: [186-03]
status: complete
actuals:
  tokens: 6500
  tasks: 2
  commits: 3
plan_head_before: fd697e085cc46b8adb4778b50a1be1f1f6a80929
plan_head_after: b41b25d8c0f0bc69c5dbbac178f6577a60ef322b
tech-stack:
  added: []
  patterns: [parse-the-element detectors, mutate-real-output teeth]
key-files:
  created:
    - test/mailglass/components/mail_client_defenses_test.exs
  modified:
    - lib/mailglass/operator/deliveries.ex
    - test/mailglass/operator/deliveries_projection_test.exs
key-decisions:
  - "Container assertion targets the fluid defense (width=100% plus max-width:600px;width:100%); component unchanged"
requirements-completed: [ABSM-01, TRUTH-02]
---

# Phase 186 Plan 02: Operator dispatched_at and mail-client defenses Summary

`delivery_projection/1` now carries `dispatched_at` next to `delivered_at`, and the button, link, layout, section, heading, text and fluid-container defenses are asserted on parsed rendered output with a mutation proof for each.

## Tasks

| Task | Commit(s) |
|---|---|
| 1 dispatched_at projection | ba8377cd (feat), dddd5aa3 (test) |
| 2 defense detectors with teeth | b41b25d8 (test) |

## Verification

- `mix test test/mailglass/components/ test/mailglass/operator/deliveries_projection_test.exs --seed 0`: 63 tests, 0 failures, 1 skipped (pre-existing).
- `mix format --check-formatted` and `mix credo --strict` on touched files: clean.
- `lib/mailglass/components.ex` and `lib/mailglass/components/layout.ex` are byte-identical to PHASE_BASE 543061460e.

## Deviations from Plan

None. The plan ledger file (protocol 0c) was not created; `plan_head_before` is the commit preceding the first task commit and `commits: 3` is measured from it. No ExUnit exclusion tags added. `.planning/state.json` left unstaged.

## Known Stubs

None.

## Threat Flags

None.

## Self-Check: PASSED
