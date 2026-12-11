---
phase: 187-verdict-semantics-and-baseline
plan: 04
subsystem: docs-contract
tags: [docs, api-stability, contract-test, webhooks]
requires: [187-01]
provides:
  - "docs/api_stability.md: Delivery Absence Verdict Contract section"
  - "guides/webhooks.md: Delivered events must be enabled subsection"
  - "test/mailglass/delivery_absence_verdict_docs_contract_test.exs"
affects: []
status: complete
actuals:
  tokens: 9000
  tasks: 2
  commits: 3
plan_head_before: faf9d1ce
plan_head_after: 4f093b6b
key-files:
  created:
    - test/mailglass/delivery_absence_verdict_docs_contract_test.exs
  modified:
    - docs/api_stability.md
    - guides/webhooks.md
key-decisions:
  - "Contract test checks docs against verdicts/0, verdict_reasons/0 and verdict_defaults/0 through a pure checker, with mutation teeth for each drift kind."
  - "Guide describes provider-side enablement as host responsibility; no dashboard path or toggle asserted."
requirements-completed: [ABSV-01]
---

# Phase 187 Plan 04: Verdict contract documentation Summary

The closed seven-verdict set, its single positive member, reasons, fifteen threshold defaults and evolution rule are documented in `docs/api_stability.md` and pinned to the compiled code by a contract test. `guides/webhooks.md` now tells hosts that delivered events must be enabled per provider.

## Commits
- 9de3eda6 docs: verdict contract section and stable-surface list entry
- 010efd36 docs: webhooks guide subsection
- 4f093b6b test: docs contract test (both tasks)

## Verification
- `mix test` on the new test, docs_contract_test, stability_contract_test, error_test (seed 0): 98 tests, 0 failures.
- `mix mailglass.docs.check` OK, `mix mailglass.stability.check` OK, `mix format --check-formatted` OK, credo --strict on the test: no issues.

## Deviations from Plan
- Both tasks' tests were written in one file before the docs and committed once at the end, so the test commit follows the docs commits instead of preceding them. The test went red against the missing guide subsection and a first-draft guide line wrap before going green.
- [Rule 1 - Bug] Two test defects fixed during the run: a `String.to_existing_atom` call that crashed the extra-verdict teeth case, and a guide sentence wrapped across a line so the cannot-see sentence assertion missed it.

## Known Stubs
None.

## Self-Check: PASSED
Files and the three commits exist.
