---
phase: 191-close-out
verified: 2026-12-11T14:00:00Z
status: passed
score: 2/2 phase-owned criteria verified; criterion 3 pending owner ship (deferred by design)
covered_files:
  - .planning/phases/191-close-out/191-01-PLAN.md
  - .planning/phases/191-close-out/191-01-SUMMARY.md
  - .planning/phases/191-close-out/191-OWNER-RUNBOOK.md
  - .planning/research/JTBD-COVERAGE.md
  - .planning/seeds/SEED-008-delivery-absence-detection.md
  - guides/jobs.md
covered_digest: "v4:sha256:c87a8284cbe4189fc3505296acf408f2e1b00ca4de62f906167687ff436692c2"
behavior_unverified: 0
---

# Phase 191: Close-Out Verification Report

**Goal:** The absence signal is documented as an adopter job, stale seed claims are corrected, and the release ledger is returned to `inactive`.
**Status:** passed for everything this phase can do. The ledger return is the owner's ship decision and is recorded as pending, not as a gap.

## Commands run

- `frontmatter.validate --schema plan` and `verify.plan-structure` on 191-01-PLAN.md: valid, 3 tasks.
- `mix mailglass.docs.check`: OK.
- `mix test test/mailglass/docs_contract_test.exs --seed 0`: 62 tests, 0 failures (guides/jobs.md is shipped docs).
- Task greps: `Job 11`, `mix mailglass.absence`, `GAP-06` present; SEED-008 contains the 2026-12-11 notes, `ApiClient`, `190-CONTEXT`, `flip`, `dispatched_at`; runbook contains the Storybook URL, `restricted_api_key`, `inactive`.
- `grep -nE 'Phase [0-9]+|PREF-|CLOSE-|\.planning' guides/jobs.md`: only the two lines that predate this plan (the PROJECT.md pointer and the footer).
- `git diff 3b3b82eb..HEAD --stat`: guides/jobs.md and planning documents only. No `lib/`, `mailglass_admin/`, `config/` or `mix.exs` change; `.planning/release-target.json` and `.planning/STATE.md` untouched; `.planning/state.json` never staged.

## Success criteria

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | `guides/jobs.md` and JTBD-COVERAGE describe the absence signal as a job; name what is built and what is deferred | VERIFIED | jobs.md Job 11 (built: verdicts, mix task and exit codes, opt-in telemetry, recipes, health card; not built: notifier, sender-domain preflight with the one-sentence reason). JTBD-COVERAGE: built row, host-owned alerting out-of-scope row, preflight deferred row with flip rule, GAP-06, refresh #3 (partial), priority and diminishing-returns notes |
| 2 | SEED-008 no longer claims `delivered_at` is missing or that Swoosh's client can make the preflight GET | VERIFIED | Dated correction block plus inline notes: projection now exposes `dispatched_at`/`delivered_at` (Phase 186); `Swoosh.ApiClient` has only `post/4`; preflight item points to `190-CONTEXT.md` D-01, D-04, D-06 and the flip rule. Original text preserved |
| 3 | After the release is published, the close-out PR returns `release-target.json` to `inactive` and advances the baseline | PENDING OWNER SHIP | Executed in the release close-out PR after the Hex publish, as its own reviewed PR. The ledger reads `inactive` today and was not edited. Documented in 191-OWNER-RUNBOOK.md part 3. Not a gap in this phase |

## Requirements

| Req | Status | Evidence |
|---|---|---|
| TRUTH-03 | Complete | criterion 2 |
| CLOSE-01 | Docs half complete; ledger half pending owner ship | criteria 1 and 3. Left Pending in REQUIREMENTS.md until the close-out PR |

## Owner items

The runbook lists the live screen review (URLs could not be opened here, demo dependencies not fetched), the optional non-gating Resend curl, and the release facts. None blocks this verification.
