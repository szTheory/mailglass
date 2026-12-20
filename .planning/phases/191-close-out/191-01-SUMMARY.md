---
phase: 191-close-out
plan: 01
subsystem: docs
tags: [jtbd, seed, close-out, runbook, delivery-absence]
requires: [189-04, 190-01]
provides:
  - "guides/jobs.md Job 11: the delivery-absence signal as an adopter job, with what is not built"
  - "JTBD-COVERAGE.md built row, host-owned alerting as out-of-scope, GAP-06 preflight deferral, refresh #3 (partial)"
  - "SEED-008 dated corrections and v2.12 outcome"
  - "191-OWNER-RUNBOOK.md"
affects: []
status: complete
requirements-completed: [TRUTH-03]
requirements-partial: [CLOSE-01]
actuals:
  tokens: 9000
  tasks: 3
  commits: 4
plan_head_before: 3b3b82eb3412d37be6b60d76432d02409b8c65e1
plan_head_after: 389f3e3637d0e5e7f5dfbbc04e0acfb2aed47ebb
tech-stack:
  added: []
  patterns: []
key-files:
  created:
    - .planning/phases/191-close-out/191-OWNER-RUNBOOK.md
  modified:
    - guides/jobs.md
    - .planning/research/JTBD-COVERAGE.md
    - .planning/seeds/SEED-008-delivery-absence-detection.md
decisions:
  - "The absence signal is Job 11 in guides/jobs.md rather than an addendum to Job 9, because it is a different scenario (silence, not a failed delivery) with its own entry point."
  - "The JTBD map refresh is recorded as #3 (partial): only the absence rows and the priority and diminishing-returns notes changed; the staleness banner and other tables stand."
  - "CLOSE-01 stays Pending in REQUIREMENTS.md: its ledger-close-out half is pending owner ship and runs in the release close-out PR."
---

# Phase 191 Plan 01: Close-out docs, SEED-008 corrections, owner runbook Summary

The delivery-absence signal is documented as an adopter job (Job 11 in the jobs guide and a built row in the JTBD map), SEED-008's stale claims are corrected with dated notes, and the owner has a numbered runbook. The release ledger step is deliberately not done here.

## What was built

- **guides/jobs.md.** Job 11 "Notice when delivery reports stop arriving" in the existing scenario / buys-you / go-deeper shape, plus a table row and a refreshed footer date. It covers the closed verdict set (only `:confirmed_flowing` is positive; `:unconfirmable` and `:unavailable` never read as fine), `mix mailglass.absence` with exit codes 0/1/2, the opt-in telemetry event, the health card, and the alerting guide. It names what is not here: no notifier (host-owned) and no sender-domain preflight (one sentence: a Resend sending-only key cannot read domains, so the check would answer "can't tell"; revisit if providers offer a read-only scope). No planning ids or paths added. The freshness stamp the contract test pins is unchanged.
- **JTBD-COVERAGE.md.** Operate rows: the built absence job, alerting as out-of-scope (host-owned), the preflight as deferred with the flip rule. GAP-06 and its traceability row. A priority item stating the signal shipped on stated adopter pull without displacing items 1 to 4, a dated diminishing-returns note (still flat tail, pull-driven), and refresh #3 marked partial so the file does not claim a full refresh.
- **SEED-008.** A dated 2026-12-11 correction block at the top (what shipped, the two corrected claims, the preflight decision and flip rule, alerting host-owned) and inline notes at the capability 1, capability 2, projection and `bootstrap!/0` passages. The Related section now points at the map's GAP-06 and `190-CONTEXT.md`. No original text was deleted. One honesty note: the seed's own text never says Swoosh's client can make the GET; that suggestion came from the milestone research and roadmap, so the correction states the fact (`Swoosh.ApiClient` has only `post/4`) and corrects "any suggestion" instead of quoting a sentence that does not exist.
- **191-OWNER-RUNBOOK.md.** Three numbered parts: live screen review with full `http://localhost:4015` URLs (Storybook `areas/delivery_absence` and `areas/health_overview`, demo login to `/ops/mail?tenant_id=northstar`, the drill-in link shape), the optional non-gating Resend curl, and the release path facts. It states plainly that no URL could be opened here.

## Verification

- `mix mailglass.docs.check`: OK. `mix test test/mailglass/docs_contract_test.exs --seed 0`: 62 tests, 0 failures.
- Plan automated greps pass. `frontmatter.validate` and `verify.plan-structure` on the plan: valid.
- Limit: runbook URLs were not fetched (demo dependencies not available); paths are derived from the demo router and story names.

## Deviations from Plan

- Requirements bookkeeping: TRUTH-03 marked complete via `requirements.mark-complete`; CLOSE-01 left Pending on purpose (ledger half is the owner's). ROADMAP plan progress updated via `roadmap.update-plan-progress`; `phase.complete` not run.
- Otherwise none; plan executed as written.

## Known Stubs

None.

## Self-Check: PASSED

- Runbook, SUMMARY and the three edited docs exist; commits 5cde7f50, 280e5c31, d23db8d2 and 389f3e36 are in HEAD history.
