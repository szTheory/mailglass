---
gsd_state_version: "1.0"
milestone: v2.12
milestone_name: Delivery-Absence Signal
current_phase: 191
current_phase_name: Close-Out
status: awaiting_ship
stopped_at: Phase 191 complete; CLOSE-01 ledger close-out pending the owner's ship decision
last_updated: "2026-12-20T04:16:30.000Z"
last_activity: 2026-12-19
last_activity_desc: Phase 191 execution (2026-12-11) recorded; v2.12 state reconciled and prepared for a PR
state_head: 9d554c17c9ef600079b757a9653a324b5861839b
progress:
  total_phases: 6
  completed_phases: 6
  total_plans: 18
  completed_plans: 18
  percent: 100
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-10)

**Core value:** Email you can see, audit, and trust before it ships.
**Current focus:** v2.12 Delivery-Absence Signal — all six phases complete; next is the ship/no-ship decision, then the ledger close-out PR.

> The accumulated v2.7-era context below is historical. The v2.10 audit found no blockers; its non-blocking tech debt and nine newly acknowledged deferred records remain disclosed in this state file.

## Current Position

Phase: 191 — Close-Out (complete)
Plan: 191-01 complete (CLOSE-01 docs half done; ledger half runs in the post-publish close-out PR)
Status: Awaiting ship — PR, release decision, then the ledger close-out PR
Last activity: 2026-12-19 — v2.12 state reconciled; all six phases complete

Progress: [██████████] 100% (6/6 phases)

## v2.12 Roadmap Shape

- **Goal:** an operator or host can tell when delivery confirmation has stopped arriving for a tenant, and the verdict never reads as healthy when it is not. One pure read model, `Mailglass.Operator.DeliveryAbsence`, feeds every surface.
- **Phases:** 186 Read-model core and truth fixes (ABSM-01..05, TRUTH-01, TRUTH-02) → 187 Verdict semantics and baseline (ABSV-01..05; research flagged) → 188 Telemetry, mix task, alerting recipe (ABSS-01, ABSS-02, ABSS-05) → 189 Admin absence surface (ABSS-03, ABSS-04; UI) → 190 Sender-domain preflight (PREF-01..03; gated, cuttable, research flagged) → 191 Close-out (CLOSE-01, TRUTH-03).
- **Stop line:** no alert sender, shipped scheduler, retry/dedup/ack/snooze/history state, new tables, new `mailglass_events` rows for absence, `:delivered` status, or auto-changes to stuck deliveries.
- **Gates:** Phase 187 needs `/gsd-research-phase` (thresholds, per-provider delivered-event availability). Phase 190 starts with a PREF-01 go/no-go and needs research; on no-go it closes with the decision record and PREF-02/03 move to Future Requirements. The V07 index ships only if Phase 186's EXPLAIN evidence at about 1M deliveries per tenant demands it.
- **Owner confirm:** Phase 190 deliberately replaces SEED-008's boot-time refusal with an explicit mix task that fails open.
- **Expectation to set:** a tenant with no webhooks wired yields `:unconfirmable` (exit 2), not `:stalled`; wiring webhooks converts it into a stall verdict.
- **Verification:** D-52 zero human UAT. Commit kinds: core/admin `lib` is `feat`/`fix`; planning and docs are `docs:`/`chore:`. Do not hand-edit `release-target.json` outside the close-out PR.


## v2.11 Roadmap Shape (historical; shipped and archived 2026-12-02)

- **Goal:** the repo's identity (words, colors, type, logo, docs assets, admin screens) matches the owner-approved brand v2.0.1 archive (zip sha256 `3bd4369e0668f89c48bc0755ec3e06be2f1aacf07446dc568b2a248d4c9d0a56`), and every identity claim is true or tested.
- **Phases:** 179 Policy/status map/pin (BRPOL-01..05, 5 plans) → 180 Reproducible bundle + before-catalog (BRPIPE-01..03, 4) → 181 Tokens, fonts, logo (BRTOK-01..06, 4) → 182 Admin words and layout, one job first (BRADM-01..07, 8) → 183 Docs, packaging, launch prep (BRDOC-01..06, 4) → 184 bounded Admin/docs evidence closure (recovery plans 1–49 and 51–55; Plan50 is the completed independent audit).
- **Stop line:** no new data capture or backend features. Next-retry time, provider reason text and per-mailer rollups are INSIGHT-01..03 for a later milestone. Never render "next try at…", "will retry", or cause text with a nil reason.
- **Compatibility:** gloss, don't rename. `Mailglass.Operator.*`, `mailglass_operator_routes`, `:operator_access`, `tenant_id`, `:orphan_backlog`, telemetry names, the `Delivery.status` enum and `deliveries_path` stay. Core email defaults (`config.ex`, `theme.ex`, button colors, VML goldens) stay unchanged.
- **Outcome:** Phases 179-183 and 185 complete (27 plans executed and complete; 182-07 was superseded, never executed, and is not counted); Phase 184 (the bounded evidence-closure loop, 54 live plans) was stopped and retired 2026-11-25 and closed no requirement. 27/27 requirements; audit `passed_with_debt` at `main` 94b9e057. Merged via #331, #335, #337, #338. Nothing published; the open release proposal pre-dates #337 and #338 (see ROADMAP). Named debt: `.planning/milestones/v2.11-MILESTONE-AUDIT.md` and ROADMAP "Carried into the next milestone".
- **Phase 184 record:** receipts and modified tracked files are uncommitted owner state in the maintainer checkout (hidden by `.git/info/exclude`); its tracked files were moved with `git mv` on 2026-12-05 to `.planning/milestones/v2.11-phases/184-close-admin-and-docs-browser-evidence-gaps/` (history preserved), leaving `.planning/phases/` empty for the next milestone. Do not resume any 184 route.
- **Verification:** D-52 zero human UAT. Owner hand-off only for ship/no-ship, vetoing a recommended default, the trademark/counsel call before any announcement or ™ claim, and CLAUDE.md/PRODUCT.md sign-off.
- **Commit kinds:** admin `lib`/`priv/static` changes are `feat(admin):`; docs, README, brand files and `.planning` are `docs:`/`chore:`.


## Handoff — 2026-11-02 (historical; superseded 2026-11-13 when v2.11 opened)

- v2.10 is archived with 31/31 requirements, five passing phase verifications, 15/15 integration paths, and 7/7 end-to-end flows. Nine open deferred records were acknowledged at close; 34 prior acknowledgements remain carried forward.
- **Next actor: owner.** No next milestone is approved. When the Mailglass brand book is ready, use `$gsd-new-milestone` to define the next scope.
- PR #317 merged as `c94fcdda` (v2.10 UI repairs). Historical note from when it was a draft: preserve the existing uncommitted working tree; do not stage `.planning/config.json`, `prompt.txt`, or old artifacts. Do not run superseded Plans 18 and 19 or begin another milestone before the brand book is ready.
- The durable strategy and source references are in `.planning/research/ui-quality-engine/FUTURE-DESIGN-STRATEGY.md`.

## v2.9 Roadmap Shape (historical; shipped and archived)

The progress statements below are retained execution history; v2.9 is complete.

- Phases 168–173 own all 28 approved requirements. Phases 168–172 are complete; Phase 170 independently passed 30/30 must-haves across INUX-01–04, and Phase 172 passed 9/9 must-haves across MAILUX-01–04. Phase 173 remains.
- Phase 168 passed 96/96 plan truths and 5/5 roadmap truths. Phase 169 passed 100 positive must-haves, including 82 UI states, with five negative constraints individually adjudicated. Phase 170 completed eight plans across six waves; its verification, 21-threat security audit, clean code review, package suites, and connected browser checks passed. D-52 leaves no machine-observable owner UAT. Later slices follow ROADMAP.md.
- Code-first; equal engineer and support/on-call operator priority; bounded direct visual inspection and existing automated checks.
- The approved unsubscribe boundary covers truthful GET/invalid/expired pages; interactive browser submission remains deferred.

## v2.8 Roadmap Shape

Historical scope for the completed v2.8 milestone follows. Its no-Phase-168 restriction does not apply to the approved v2.9 roadmap.

- **Phase 166** — GREEN-01..05 + CTRL-01..05 (10 requirements). First because fixing a false green can
  surface previously-unrun failures (GREEN-01 exposes 325 never-executed admin tests; all 510 pass
  locally today, so blast radius is bounded but nonzero), and because CTRL-04 has a calendar deadline
  of **2026-10-27**.

- **Phase 167** — DOCS-01..06 + STAND-01 (7 requirements). Genuinely independent; safely last.
- **Exactly two phases. There is no Phase 168.** Hard timebox 5 working days, WIP limit: at most one PR open at a time.
- **CORRECTION (2026-09-18), appended rather than rewritten.** The `/gsd-audit-milestone v2.8` audit
  found that CTRL-02/CTRL-03 are blocked by a defect in the control Phase 166 shipped, not by scope
  that "did not fit." Phase **167.1** was inserted to close it. The literal constraint holds — there
  is still no Phase 168 — and the boundedness rule is honored in substance: 167.1 fixes a committed
  v2.8 requirement rather than admitting new scope. Nothing outside the 17 requirements was accepted.
  On day 5, ship what is done and close regardless.

- **Stop line:** every claim the repo makes about itself is either true or tested. Anything discovered
  that is not one of the 17 requirements is **filed, not fixed**.

- **Standing prohibition:** no phase may satisfy a requirement by weakening a gate, relaxing a
  fail-closed control, deleting an expiry, lowering a test's rigor, or narrowing a generator.
  Pre-refused by name: `cron-guard` `continue-on-error` / dropping a cron; deleting the
  `recheck_by` / `unused_entries` machinery; lowering `max_runs` or narrowing the inbound property
  generator.

- **No product code changes.** DOCS-05's `css_inliner` disposition is the single permitted `lib/` change.
- Known cross-file locksteps: GREEN-03 ⇒ `@suite_floor_env_occurrences` 2 → 3 in
  `lane_classification_drift_test.exs:56` *in the same change*; DOCS-04 ⇒
  `guides/migration-from-swoosh.md:31-32` and `test/mailglass/docs_contract_test.exs:558` move together
  (Phase 125 pin-drift shape); CTRL-02 + CTRL-03 are cause and symptom of one red and land together.

## Lifecycle Authority

- **v2.7 is archived.** The canonical audit passed (16/16 requirements, 5/5 phases, 16/16 integration,
  5/5 flows, Nyquist compliant) and `milestone.complete v2.7 --confirm` ran on 2026-09-15 under the
  scoped `git.create_tag=false` override defined in `165-FINALIZATION.md` §2, restored byte-for-byte
  afterward. Archived to `.planning/milestones/v2.7-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md` and
  `v2.7-phases/`. **No `v2.7` tag exists and none may be created.**

- Closeout type: `override_closeout`. `init.manager` projected Phases 161 and 165 `stale` — a timestamp
  heuristic firing on the runbook-mandated completion-metadata commits, not an unverified phase; both
  VERIFICATION.md records are `status: passed` (161: 21/21, 165: 5/5).

- **Known verification overrides: 0 newly acknowledged, 0 carried forward.** The pre-close artifact
  audit's 27 open items (23 deferred, 3 UAT gaps, 1 verification gap) all belong to already-archived
  milestones (v0.2, v1.1, v1.13, v1.14, v2.0, v2.2) and were deliberately not acknowledged into v2.7;
  acknowledging them would attribute foreign debt to this milestone. They remain open against their own.

- Phase 164 completed successfully at protected-main SHA
  `851e3640f7f0eb6e784611d157e3a7329f87e2dc`. Its ignored terminal report is immutable historical
  evidence only; Phase 164 pending/current-authority statements retained in the accumulated execution
  history below are not live milestone blockers or v2.7 terminal authority.

- **Sections 1–5(CI) of `165-FINALIZATION.md` are complete.** Canonical audit, archive preview,
  approved archive, final tracked convergence, and protected-main integration all ran. The archive is
  on protected `main` at **`79247dafbb3b2d3a56114127e1e96e62cbcf33db`** (PR #257, squash), and the
  push-CI requirement is satisfied exactly: workflow `CI`, event `push`, branch `main`, that exact SHA,
  attempt 1, completed/success (run 35108991834). The runbook now lives at
  `milestones/v2.7-phases/165-reconcile-terminal-proof-and-milestone-archive-ordering/165-FINALIZATION.md`.

- **v2.7 closes ARCHIVED WITHOUT TERMINAL PROOF. Sections 6–7 are not achievable under current
  policy and are not pending work.** The runbook also requires all three registered scheduled controls
  to report `completed/success` at that exact SHA. All three fail closed *by design*, on one shared
  root cause — the batch of PRs (fourteen, at the time) this milestone accepted as permanent
  operational debt while left open:
  `repo-hygiene` → `blocked` / "open PR(s) require disposition before release";
  `post-publish-smoke` → `blocked` / `scheduled_target_not_published` (PR #222 is an
  authorized-but-unpublished target); `release-please` → `blocked` / `proposal_identity_mismatch`
  (the same open #222 proposal). Clearing them would require closing those PRs, publishing a release,
  or relaxing the controls' fail-closed semantics — each explicitly on the runbook's own Forbidden
  Operations list. Phase 165 therefore demands green evidence from controls Phase 162 deliberately made
  fail-closed under exactly the condition v2.7 chose to accept. Recorded as a known contract
  contradiction, not a gap in the milestone: the archive is complete and green on protected `main`, and
  the terminal report was always ignored-only evidence, never the deliverable.

- **CORRECTION (2026-09-16), appended rather than rewritten so the archived reasoning stays readable
  as written:** the bullet above attributes the `release-please` → `proposal_identity_mismatch` red to
  open proposal PR #222. That attribution is **wrong**. #222 was closed on 2026-09-16 and the control
  stayed red. The real cause was `.planning/release-target.json`, frozen at `status: authorized` /
  `publication: not_started` since the 2.5.0 release on 2026-08-20 — 0 successes in 100 runs. Fixed in
  PR #266 (ledger closed out to `inactive`); PR #267 adds the missing close-out path, since nothing in
  the pipeline ever wrote the ledger and every release would otherwise strand it the same way. This
  does **not** reopen §6–7: `repo-hygiene` and `post-publish-smoke` remain blocked on the accepted
  open-PR debt exactly as recorded, so the terminal-proof conclusion is unchanged.

- Re-opening §6–7 is a **deliberate future decision**, valid only if the accepted debt is disposed or
  the terminal contract is relaxed. Until then, absence of schedule evidence is the expected steady
  state — never authority to dispatch, rerun, close a PR, or publish.

- At v2.7's close, repository hygiene was policy-blocked by open PRs accepted as operational debt; that
  count is not snapshotted here because it changes independently of this file — run
  `mix mailglass.repo.hygiene --check` or `gh pr list --state open` for the current figure. Legacy
  quick tasks stay outside v2.7, and no PR closure, tag push, branch deletion, workflow dispatch or
  rerun, merge bypass, release, or publication is authorized by this record.

## Performance Metrics

**Velocity:**

- Total plans completed: 226
- Average duration: 14m
- Total execution time: 72m

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 161. Canonical Workspace and Evidence Preservation | 5 | 72m | 14m |
| 162. Protected Release and Scheduled-Control Recovery | 13 | — | — |
| 163. Deterministic Release-Path Timeout Repairs | 8 | — | — |
| 164. Repository Truth Reconciliation and Closeout | 44 | — | — |
| 165 | 5 | - | - |
| 167 | 4 | - | - |
| 168 | 10 | - | - |
| 170 | 8 | - | - |
| 171 | 4 | - | - |
| 172 | 3 | - | - |
| 173.1 | 5 | - | - |
| 174 | 6 | - | - |
| 175 | 6 | - | - |
| 176 | 15 | - | - |
| 177 | 11 | - | - |
| 178 | 41 | - | - |
| 179 | 4 | - | - |
| 180 | 4 | - | - |
| 181 | 4 | - | - |
| 182 | 6 | - | - |
| 183 | 3 | - | - |
| 186 | 4 | - | - |
| 187 | 4 | - | - |
| 188 | 3 | - | - |
| 189 | 5 | - | - |
| 190 | 1 | - | - |
**Per-Plan Metrics:**

| Plan | Duration | Tasks | Files |
|------|----------|-------|-------|
| Phase 161 P01 | 12m | 2 tasks | 2 files |
| Phase 161 P02 | 24m | 2 tasks | 2 files |
| Phase 161 P03 | 12m | 2 tasks | 3 files |
| Phase 161 P04 | 20m | 2 tasks | 2 files |
| Phase 161 P05 | 4m | 1 tasks | 2 files |
| Phase 162-protected-release-and-scheduled-control-recovery P01 | 5min | 2 tasks | 3 files |
| Phase 162-protected-release-and-scheduled-control-recovery P02 | 9m | 1 tasks | 2 files |
| Phase 162-protected-release-and-scheduled-control-recovery P03 | 4m | 2 tasks | 3 files |
| Phase 162 P04 | 4m | 1 tasks | 2 files |
| Phase 162 P05 | 45min | 2 tasks | 3 files |
| Phase 162-protected-release-and-scheduled-control-recovery P06 | 8m | 1 tasks | 2 files |
| Phase 162-protected-release-and-scheduled-control-recovery P07 | 16m | 1 tasks | 2 files |
| Phase 162 P08 | 15m | 1 tasks | 2 files |
| Phase 162 P09 | 5min | 1 tasks | 2 files |
| Phase 162-protected-release-and-scheduled-control-recovery P10 | 4m | 1 tasks | 2 files |
| Phase 162 P11 | 3m | 1 tasks | 2 files |
| Phase 162 P12 | 8m | 1 tasks | 2 files |
| Phase 162 P13 | 4min | 1 tasks | 2 files |
| Phase 163 P01 | blocked close-out | 1 task | 2 files |
| Phase 163 P02 | 5m | 1 task | 3 files |
| Phase 163 P03 | blocked close-out | 0 tasks | 1 file |
| Phase 163 P04 | continuation | 3 tasks | 8 files |
| Phase 163 P05 | continuation | 3 tasks | 8 files |
| Phase 163 P06 | 8m | 2 tasks | 5 files |
| Phase 163 P07 | protected wait | 1 task | 1 file |
| Phase 163 P08 | 8m | 2 tasks | 7 files |
| Phase 164 P01 | 4m | 1 tasks | 3 files |
| Phase 164-repository-truth-reconciliation-and-closeout P02 | 3m | 1 tasks | 2 files |
| Phase 164-repository-truth-reconciliation-and-closeout P03 | 3m | 1 tasks | 4 files |
| Phase 164 P04 | 8m | 1 tasks | 2 files |
| Phase 164 P05 | 9m | 2 tasks | 3 files |
| Phase 164 P06 | 1m | 1 tasks | 1 files |
| Phase 164 P07 | 4m | 1 tasks | 1 files |
| Phase 164 P08 | 4m | 2 tasks | 3 files |
| Phase 164 P09 | 5m | 2 tasks | 3 files |
| Phase 164 P12 | 15m | 1 tasks | 3 files |
| Phase 164 P13 | 6min | 2 tasks | 2 files |
| Phase 164 P14 | 7min | 1 tasks | 1 files |
| Phase 164 P15 | 18min | 3 tasks | 9 files |
| Phase 164 P16 | 3min | 1 tasks | 2 files |
| Phase 164 P17 | 13min | 2 tasks | 4 files |
| Phase 164 P18 | 15min | 1 tasks | 2 files |
| Phase 164 P19 | 24min | 2 tasks | 5 files |
| Phase 164 P20 | 7min | 1 tasks | 2 files |
| Phase 164 P21 | 22min | 2 tasks | 5 files |
| Phase 164 P22 | 6min | 2 tasks | 10 files |
| Phase 164 P23 | 6min | 3 tasks | 4 files |
| Phase 164-repository-truth-reconciliation-and-closeout P24 | 21min | 2 tasks | 10 files |
| Phase 164 P25 | 13min | 2 tasks | 7 files |
| Phase 164 P26 | 10min | 2 tasks | 3 files |
| Phase 164 P27 | 4min | 3 tasks | 7 files |
| Phase 164 P28 | 23min | 2 tasks | 9 files |
| Phase 164 P29 | 15min | 2 tasks | 4 files |
| Phase 164 P30 | 11min | 2 tasks | 3 files |
| Phase 164-repository-truth-reconciliation-and-closeout P31 | 16min | 2 tasks | 4 files |
| Phase 164 P32 | 34min | 2 tasks | 5 files |
| Phase 164 P33 | 17min | 2 tasks | 5 files |
| Phase 164 P34 | 25min | 2 tasks | 8 files |
| Phase 164 P35 | 34m | 2 tasks | 9 files |
| Phase 164 P36 | 95m | 1 tasks | 2 files |
| Phase 164 P40 | 7m | 2 tasks | 2 files |
| Phase 164 P42 | 36m | 2 tasks | 1 files |
| Phase 164 P43 | 4m | 2 tasks | 2 files |
| Phase 164 P41 | 9m | 2 tasks | 2 files |
| Phase 164 P44 | 25m | 2 tasks | 5 files |
| Phase 165 P01 | 61m | 2 tasks | 10 files |
| Phase 165 P02 | 117m | 2 tasks | 4 files |
| Phase 165 P03 | 4m | 2 tasks | 4 files |
| Phase 165 P04 | 8m | 2 tasks | 1 files |
| Phase 165 P05 | 25m | 2 tasks | 4 files |
| Phase 166 P01 | 24min | 3 tasks | 5 files |
| Phase 166 P02 | 15min | 2 tasks | 2 files |
| Phase 166 P03 | 4min | 4 tasks | 2 files |
| Phase 166 P04 | 6m | 2 tasks | 4 files |
| Phase 166 P05 | 55min | 2 tasks | 5 files |
| Phase 166 P06 | 55min | 2 tasks | 6 files |
| Phase 167 P01 | 25min | 3 tasks | 3 files |
| Phase 167 P04 | 12m | 3 tasks | 5 files |
| Phase 167 P02 | 20min | 2 tasks | 4 files |
| Phase 167 P03 | 15min | 3 tasks | 8 files |
| Phase 167.1 P01 | 24m | 3 tasks | 2 files |
| Phase 167.1 P02 | 12min | 2 tasks | 2 files |
| Phase 168 P1 | 48 | 3 tasks | 26 files |
| Phase 168 P02 | 53m | 3 tasks | 34 files |
| Phase 168 P03 | 5 min | 2 tasks | 8 files |
| Phase 168 P04 | 60min | 3 tasks | 22 files |
| Phase 169 P01 | 24m | 3 tasks | 31 files |
| Phase 169 P02 | 24m | 2 tasks | 9 files |
| Phase 169 P03 | 21m | 3 tasks | 16 files |
| Phase 169 P04 | 22m | 2 tasks | 17 files |
| Phase 169 P05 | ~2h 25m | 2 tasks | 35 files |
| Phase 168 P05 | 16min | 1 tasks | 2 files |
| Phase 168 P10 | 6m | 2 tasks | 11 files |
| Phase 170 P01 | 16 min | 2 tasks | 5 files |
| Phase 170 P02 | 11 min | 2 tasks | 11 files |
| Phase 170 P03 | 8 min | 2 tasks | 4 files |
| Phase 170 P04 | 8 min | 2 tasks | 4 files |
| Phase 170 P05 | 13min | 2 tasks | 15 files |
| Phase 170 P06 | 15min | 2 tasks | 10 files |
| Phase 170 P07 | 6m | 2 tasks | 3 files |
| Phase 170 P08 | 82m | 2 tasks | 17 files |
| Phase 171 P01 | 14m | 2 tasks | 7 files |
| Phase 171 P02 | 13min | 2 tasks | 5 files |
| Phase 171 P03 | 17min | 2 tasks | 6 files |
| Phase 171 P04 | 25min | 2 tasks | 16 files |
| Phase 172 P02 | 8min | 3 tasks | 8 files |
| Phase 172 P03 | 9min | 3 tasks | 8 files |
| Phase 173 P05 | 27min | 2 tasks | 13 files |
| Phase 173 P06 | 7m | 1 tasks | 2 files |
| Phase 173 P07 | 21min | 2 tasks | 16 files |
| Phase 173 P08 | 32min | 2 tasks | 4 files |
| Phase 174 P01 | 25min | 2 tasks | 6 files |
| Phase 174 P02 | 26m | 2 tasks | 10 files |
| Phase 174 P03 | 31min | 2 tasks | 7 files |
| Phase 174 P04 | 33m43s | 2 tasks | 10 files |
| Phase 174 P05 | 86m | 3 tasks | 17 files |
| Phase 174 P06 | 4h29m | 2 tasks | 24 files |
| Phase 175 P01 | 23m | 2 tasks | 11 files |
| Phase 175 P02 | 21min | 2 tasks | 8 files |
| Phase 175 P03 | ~29m (approximate) | 3 tasks | 13 files |
| Phase 175 P04 | 30min | 2 tasks | 8 files |
| Phase 175 P05 | 19min 22s | 2 tasks | 18 files |
| Phase 175 P06 | 121m | 3 tasks | 180 files |
| Phase 176 P01 | 12 min | 3 tasks | 6 files |
| Phase 176 P02 | 10 min | 3 tasks | 8 files |
| Phase 176 P03 | 14min | 2 tasks | 10 files |
| Phase 176 P04 | 10 min | 3 tasks | 7 files |
| Phase 176 P05 | 14 min | 2 tasks | 6 files |
| Phase 176 P06 | 16 min | 2 tasks | 7 files |
| Phase 176 P07 | 40 min | 3 tasks | 7 files |
| Phase 176 P08 | 25 min | 3 tasks | 6 files |
| Phase 176 P09 | 15 min | 3 tasks | 4 files |
| Phase 176 P10 | 35 min | 4 tasks | 9 files |
| Phase 176 P11 | 6 min | 2 tasks | 6 files |
| Phase 176 P12 | 10 min | 2 tasks | 8 files |
| Phase 176 P13 | 25min | 3 tasks | 3 files |
| Phase 176 P15 | 9 min | 2 tasks | 8 files |
| Phase 176 P14 | 25 min | 2 tasks | 3 files |
| Phase 177 P01 | 6 min | 3 tasks | 11 files |
| Phase 177 P02 | 25min | 2 tasks | 2 files |
| Phase 177 P03 | 20min | 3 tasks | 6 files |
| Phase 177 P04 | 45min | 2 tasks | 8 files |
| Phase 177 P05 | 25 min | 2 tasks | 8 files |
| Phase 177 P10 | 20 min | 2 tasks | 5 files |
| Phase 177 P06 | 10 min | 3 tasks | 10 files |
| Phase 177 P07 | 25 min | 3 tasks | 8 files |
| Phase 177 P08 | 18 min | 3 tasks | 3 files |
| Phase 177 P09 | 40min | 3 tasks | 8 files |
| Phase 177 P11 | 45 min | 3 tasks | 6 files |
| Phase 178 P01 | 7 min | 2 tasks | 5 files |
| Phase 178 P02 | 6 min | 2 tasks | 5 files |
| Phase 178 P03 | 9 min | 3 tasks | 5 files |
| Phase 178 P12 | 12 min | 2 tasks | 1 files |
| Phase 178 P04 | 12 min | 3 tasks | 9 files |
| Phase 178 P05 | 15 min | 3 tasks | 8 files |
| Phase 178 P06 | 10 min | 3 tasks | 5 files |
| Phase 178 P07 | 10 min | 2 tasks | 5 files |
| Phase 178 P11 | 25 min | 2 tasks | 2 files |
| Phase 178 P08 | 70 min | 3 tasks | 8 files |
| Phase 178 P09 | ~25min | 5 tasks | 3 files |
| Phase 178 P13 | 29min | 4 tasks | 5 files |
| Phase 178 P14 | 13min | 2 tasks | 2 files |
| Phase 178 P15 | 1h 52m | 3 tasks | 11 files |
| Phase 178 P16 | 53 min | 3 tasks | 1 files |
| Phase 178 P17 | 6min | 2 tasks | 1 files |
| Phase 178 P20 | 5m 8s | 3 tasks | 9 files |
| Phase 178 P21 | 57m | 3 tasks | 3 files |
| Phase 178 P22 | 11m | 1 tasks | 5 files |
| Phase 178 P28 | 63min | 3 tasks | 7 files |
| Phase 178 P31 | not measured | 3 tasks | 11 files |
| Phase 178 P32 | 40 min | 3 tasks | 8 files |
| Phase 178 P37 | 9 | 3 tasks | 8 files |
| Phase 179 P01 | 85min | 3 tasks | 9 files |
| Phase 179 P03 | 24 min | 3 tasks | 8 files |
| Phase 179 P04 | 17 min | 2 tasks | 4 files |
| Phase 179 P02 | 10min | 2 tasks | 3 files |
| Phase 180 P01 | 9 min | 3 tasks | 9 files |
| Phase 180 P02 | 9 min | 3 tasks | 8 files |
| Phase 180 P03 | 74min | 3 tasks | 8 files |
| Phase 180 P04 | 30min | 3 tasks | 6 files |
| Phase 181 P01 | 16 min | 3 tasks | 14 files |
| Phase 181 P02 | 14 min | 3 tasks | 39 files |
| Phase 181 P03 | 17min | 3 tasks | 24 files |
| Phase 181 P04 | 26min | 3 tasks | 17 files |
| Phase 182 P01 | 20 min | 3 tasks | 16 files |
| Phase 182 P02 | 25 min | 3 tasks | 19 files |
| Phase 182 P03 | 26 min | 2 tasks | 21 files |
| Phase 182 P04 | 29 min | 3 tasks | 41 files |
| Phase 182 P05 | 20 min | 3 tasks | 20 files |
| Phase 182 P06 | 49 min | 3 tasks | 12 files |
| Phase 183 P01 | 83m | 3 tasks | 98 files |
| Phase 183 P03 | 28min | 2 tasks | 7 files |
| Phase 184 P26 | unknown | 1 tasks | 18 files |
| Phase 185 P01 | 14 min | 3 tasks | 8 files |

## Accumulated Context

### Pending Todos

(none)

### Roadmap Evolution

- Phase 165 added: Reconcile terminal proof and milestone archive ordering
- Phase 167.1 inserted after Phase 167: Close gap: CTRL-02/CTRL-03 — proposal control cannot produce evidence when should_run=false (URGENT)
- Phase 173.1 inserted after Phase 173: Address tech debt: demo auth + browser evidence (from v2.9-MILESTONE-AUDIT.md) (URGENT)
- Phase 184 removed: Stopped and retired 2026-11-25; receipts stay local and uncommitted
- Phase 185 added after Phase 183: Password-reset investigation in Storybook and mounted admin

### Decisions

- [Phase 183]: Machine-observable README, generated ExDoc, and favicon capture-order checks now close UAT automatically. Live GitHub and Hex.pm pages remain explicitly unobserved while the candidate is unpublished.
- [Phase 183]: The corrected Docker-backed regression gate passed. Preserve the earlier root-suite result of seven failures with baseline attribution unknown; it was not rerun under the owner's preserve-and-continue choice.

- v2.7 is evidence-first, bounded maintenance: no product/API/schema/UI work, dependency churn, CI-efficiency redesign, speculative architecture, or forced release.
- Preserve and inventory workspace/release state before cleanup; reconcile immutable release facts before scheduled-control recovery; repair observed timeouts only at their narrow seams; complete documentation/artifact truth last.
- A manual dispatch does not substitute for applicable observed scheduled-run evidence; unavailable automation must report an honest blocked or cannot-check outcome.
- [Phase 161]: Canonical `main` is clean but remains non-release-clean until Phase 162 settles upstream drift; historical captures stay immutable and current-state corrections append.
- [Phase 161]: Dirty, detached, stash, release, and unreachable evidence remains preserved unless content- and graph-aware review proves a safe action.
- [Phase 161]: All 12 archive identities have independent named preservation refs; the verified cleanup queue had no eligible `remove` row.
- [Phase 161]: WT-03 dirty publish-summary evidence remains retained; Phase 162 owns release interpretation.
- [Phase 161]: Workspace/evidence verification is automated through the live Git auditor and disposable-repository CI contracts; 15/15 UAT checks require no human review.
- [Phase 162]: PR #222 remains retained only for a future exact candidate-digest protected dispatch; its live head and authorized ledger candidate are distinct identities.
- [Phase 162]: Only a fresh exact repository-admin response authorizes protected release steps; ordinary push, schedule, and empty-digest dispatch paths remain proposal-only.
- [Phase 162]: External GitHub bytes require decode and list-shape validation; unavailable evidence is `cannot-check`, and summaries consume the same persisted result as retained artifacts.
- [Phase 162]: Scheduled-control UAT binds event, run, and workflow SHA to protected `main`; all three current-main evidence chains verified on 2026-08-26 without manual substitution.
- [Phase 163]: Bounded non-reproduction of the historical database cancellation authorizes no speculative repair; the existing deterministic lane now captures the next structured recurrence automatically.
- [Phase 163]: Protected recurrence evidence selected finite exact-owner bounds: 240 seconds for the complete gallery, 60 seconds for four structural test bodies, and 20 minutes for browser-only sandbox ownership; global timeout, retry, worker, and job policy remain unchanged.
- [Phase 163]: Human UAT is removed from timeout proof; local integration and normally triggered exact-SHA protected jobs are the release-path authority.
- [Phase 163]: Normal PR run 33002642359 passed Core Deterministic and Operator Browser at exact final repair SHA f8bf029f; all four DTRM requirements and Nyquist validation are complete.
- [Phase ?]: D-08 removes only the verified stale root sweep and retains Phase 162 proof as the durable source.
- [Phase ?]: Disposition rows require a complete twelve-column schema, unique subjects, and a closed disposition enum.
- [Phase ?]: MAINTAINING.md now projects executable protected-release authority; Phase 38/73 procedures are historical provenance only.
- [Phase ?]: Current package compatibility guidance is scoped in each README and derives expected major.minor values from package manifests.
- [Phase ?]: Historical and upgrade-bounded version evidence remains untouched.
- [Phase ?]: Repository-truth audit scope derives from committed ignore rules, Git-tracked proof, and Phase 164 plan files.
- [Phase ?]: Closeout remains read-only and writes volatile report evidence under the existing ignored tmp/ rule.
- [Phase ?]: A quiet verdict requires exact main, exact successful CI, current provenance-valid controls, and a valid exact-one ledger.
- [Phase ?]: Plan 164-07 must re-query protected main SHA 00bce87d77ce9d8a74ad0f42de5d8ce71ef054fb and CI run 33020041269; no manual substitute is accepted.
- [Phase ?]: Closeout accepts only exact protected-main identity, normally triggered push CI, and current provenance-valid scheduled evidence.
- [Phase ?]: The final report remains ignored runtime evidence rather than a self-invalidating tracked snapshot.
- [Phase ?]: Exact currentness is an enum; stale context belongs in rationale rather than the enum field.
- [Phase ?]: The repository-truth inventory derives from committed ignore rules, tracked proof, Phase 164 plans, and verification evidence.
- [Phase ?]: Closeout accepts only the physical canonical repository, Phase 164 ledger, and ignored tmp output boundary.
- [Phase ?]: The shared full-ledger validator, rather than a local partial parser, decides ledger validity.
- [Phase 164]: Pre-verification proves implementation behavior at protected-main SHA 382ebb0a33ad12d8bb11cc67fa4ef9a943b37a9d; Plan 164-12 metadata intentionally makes it non-terminal without changing implementation behavior. — Ordinary verification needs non-circular implementation evidence before tracked completion metadata, while terminal proof must bind the later exact SHA.
- [Phase 164]: Independent raw-source verification corrected only the CI jq grouping defect and retained every other attempt-one provenance criterion. — The plan intended to compare the stringified databaseId to the selected run; parentheses restore that meaning without weakening evidence authority.
- [Phase 164]: Production behavior remains unchanged; Plan 164-13 locks the existing validator and closeout seams through named hostile fixtures. — The gap was missing explicit rerunnable regression coverage, not a remaining production defect.
- [Phase 164]: Late-dirt regressions inject untracked state at exact stable-porcelain boundaries. — This proves a clean preflight observation cannot override dirty state introduced by component or report writes.
- [Phase 164]: Pre-verification passed at protected-main SHA d903b040c72fff62a69a57cacbcc7e7d7c2f6167; tracked completion metadata makes this capture non-terminal. — Terminal proof must be regenerated only after the refreshed verifier and all completion metadata reach protected main.
- [Phase 164]: Natural attempt-one scheduled failures count only through evidence-valid policy-blocked artifacts. — No dispatch, rerun, authority change, or alternate identity may manufacture closeout evidence.
- [Phase 164]: Terminal authority inspects every commit after verified_implementation_sha relative to its first parent, preserving forbidden change-then-revert history without traversing unrelated second-parent history.
- [Phase 164]: Scheduled freshness is the closed interval from zero through each tracked registry maximum; malformed and negative ages have no clock-skew exception.
- [Phase 164]: Out-of-root hostile fixtures are recursively removed only while exclusive allocation, lstat identity, resolved parent, exact basename, and invocation token all remain valid.
- [Phase 164]: Current bus-factor guidance binds release progress to the protected exact-candidate dispatch and fresh exact repository-admin authorization; green gates alone grant no authority. — This keeps all current-facing maintainer prose aligned with the executable protected workflow.
- [Phase 164]: The original v0.1/v0.5 hands-free rationale remains discoverable only after the exact Historical release procedures boundary. — Historical provenance stays available without reading as a second current runbook.
- [Phase 164]: Tracked ledger state now requires a regular file plus one exact literal-pathspec Git-index return equal to the subject.
- [Phase 164]: Finalize-phase authenticates both executable links and runs only a mode-0500 private downstream HEAD materialization removed in finally.
- [Phase 164]: Tracked proof requires one exact NUL-delimited stage-0 Git-index record. — Nonzero, additional, malformed, or byte-mismatched staged records cannot establish tracked repository identity.
- [Phase 164]: The project-local command supports only Phase 164 and rejects every other positive phase before repository discovery because no other phase has an authenticated downstream mapping.
- [Phase 164]: All finalization code and data is authenticated and fully materialized before Bash; the live checkout remains authoritative only for Git, GitHub, ignored-output, and repository-identity observations.
- [Phase 164]: Validation records name the repaired production seams and preserve observed non-vacuous results. — The final proof map must describe the behavior delivered by Plans 164-18 and 164-19 rather than retain Plan-17-era closure claims.
- [Phase 164]: Terminal finalization remains pending after ordinary verification and protected completion-metadata integration. — Plan 164-20 reconciles tracked documentation only and does not substitute test evidence for the separately governed exact-main terminal capture.
- [Phase 164]: The standalone loader captures one full HEAD commit OID, uses it for every tree/blob authority operation, rechecks HEAD immediately before dispatch, and executes only privately materialized authenticated bytes. — Mutable checkout bytes cannot establish or replace repository finalization authority.
- [Phase 164]: Phase 164 terminal history is the explicit 48-path PLAN/SUMMARY set for 01 through 24; later plans must deliberately update both loader and shell constants. — Completeness must not shrink when either member of a numbered pair disappears.
- [Phase 164]: Repository-truth inventory considers completed plan declarations. — Unexecuted future plans and their external installation paths are not current audited subjects.
- [Phase 164]: The installed /Users/jon/.local/bin/mailglass-finalize-phase executable is the sole current Phase 164 verdict entry point; the removed project-local slash command is historical provenance only. — This removes checkout evaluation from the trust root while preserving explicit implementation history.
- [Phase 164]: Retired extension subjects remain exact ledger identities with historical remove dispositions and explicit replacement evidence naming scripts/mailglass_finalize_phase_loader.mjs. — Executable removal must preserve audit identity, origin, and current replacement authority.
- [Phase 164]: Human approval authorized only the exact persisted absent-destination installation tuple. — Any change in source OID, digest, destination, mode, or prior-object disposition invalidates authorization before mutation.
- [Phase 164]: The installed loader remains bound to the approved source OID while rollback is inapplicable for the absent destination. — The exact approved committed bytes were atomically installed at mode 0500 and both version and self-check probes passed.
- [Phase 164]: Installed-boundary tests authenticate the immutable Plan 164-23 approval tuple before direct subprocess attacks and never import the retired checkout extension. — This makes the actually installed command, not a test-local import, the production authority under test.
- [Phase 164]: Plan 164-24 records automated production-boundary proof only; terminal finalization remains pending. — Ordinary verification and protected completion-metadata integration remain separately ordered lifecycle events.
- [Phase 164]: The generic required lane retains test/scripts directory discovery and excludes exactly phase_164_installed_production_boundary; no workflow or required-lane topology changes are needed. — Protected CI must use only tracked repository state while preserving all fixture-backed contracts.
- [Phase 164]: Installed-host assertions remain fail-closed under one explicit preferred-test-environment alias and are never treated as repository-runner evidence. — Fixture-backed and installed-host groups are distinct execution authorities and neither substitutes for the other.
- [Phase 164]: Production finalization selects only /Users/jon/projects/mailglass with normalized origin szTheory/mailglass before dependency enumeration.
- [Phase 164]: Finalization validates absolute Node, Git, Bash, gh, jq, Mix, and Elixir identities and passes an allowlisted child environment with reconstructed PATH.
- [Phase 164]: Phase 164 terminal history is the exact PLAN/SUMMARY pair set 01 through 28.
- [Phase 164]: Human approval authorized only source OID 2c7cf25c4ac004df3f960a5e8cb37cf8aef68c97 and its complete source-bound replacement tuple; every repository, tool, prior-object, and rollback field was revalidated before mutation.
- [Phase 164]: The superseded ca760f78 loader remains recoverable as a private digest-addressed mode-0400 object, while the operational command is now the approved 0dbcc034 hardened loader.
- [Phase 164]: Installation readiness was proven without invoking canonical pre-verification or terminal finalization; protected lifecycle ordering remains unchanged.
- [Phase 164]: Plans 164-25 through 164-27 close the four implementation findings; T-164-109 and terminal protected-main evidence remain pending.
- [Phase 164]: The authorized terminal history is exactly one PLAN and SUMMARY for every number 01 through 28.
- [Phase 164]: Plan 164-28 stops after summary readiness; ordinary verification and terminal finalization remain later ordered boundaries.
- [Phase 164]: Plan 164-27 remains the single installed authority tuple; approval bytes are parsed as data and matched field-for-field before installed execution.
- [Phase 164]: The controlled-host tag is excluded by test_helper on every schema axis and is re-enabled only by the exact named --only alias.
- [Phase 164]: Disposable loader attacks remain repository-only tests and discover Node through the active test environment rather than a version-specific launcher.
- [Phase 164]: Authority ignore subjects now use declared-order lstat and non-raising reads, returning missing_authority_subject for absent/non-regular inputs and unreadable_authority_subject only for regular-file read failures.
- [Phase 164]: Plan 164-29 test/test_helper.exs is exact-one ledger subject M-34 so completed-plan discovery remains canonical after summary activation.
- [Phase 164]: Phase 164 terminal history remains one singular exact PLAN/SUMMARY pair set; its explicit authenticated bound advances from 28 to 34. — Exact numeric source constants, not globs or planning prose, define terminal membership.
- [Phase 164]: The Plan 164-27 installation is preserved prior proof but is superseded-pending until Plans 164-32 and 164-33 approve and install the changed loader bytes. — Tracked byte drift invalidates current installed readiness without rewriting prior provenance.
- [Phase 164]: Human approval authorized only source OID 1cfee7802de808f690fe5413b22a57e7ab802488 and its complete Plan 164-32 tuple; every bound identity was revalidated immediately before and after approval publication.
- [Phase 164]: Plan 164-32 records approval only; the Plan 164-27 installed loader and absent rollback target remain unchanged until Plan 164-33.
- [Phase 164]: Plan 164-33 consumed only the complete immutable Plan 164-32 approval tuple; path authority did not extend to future source or lifecycle actions.
- [Phase 164]: Plan 164-27 bytes remain recoverable only through the exact private mode-0400 digest-addressed rollback; they are not a second active authority.
- [Phase 164]: Controlled-host assertions remain isolated in the installed-boundary alias while disposable repository attacks remain repository-only.
- [Phase 164]: TRTH-03, Phase 164 completion, protected-main integration, and terminal finalization remain pending after Plan 164-33.
- [Phase 164]: Repository-only CI, controlled-host installation readiness, ordinary verification, protected completion metadata, exact-main remote evidence, and terminal capture remain separate ordered authorities.
- [Phase 164]: The active installed authority is the exact Plan 164-32 tuple proven by Plan 164-33; Plan 164-27 remains immutable prior provenance only.
- [Phase 164]: Plan 164-34 completes execute-plan reconciliation without completing TRTH-01/02/03 or Phase 164; T-164-109 and terminal no-later-write evidence remain pending.
- [Phase 164]: Finalization runtime authority is the versioned physical Elixir 1.19.5 and Erlang 28 closure, not asdf shims or inherited ASDF selectors. — The exact sanitized child environment must execute every authenticated runtime member before Bash dispatch.
- [Phase 164]: The Node-authenticated commit remains immutable data through finalizer and closeout. — Every later repository observation validates the captured OID rather than recapturing or substituting authority.
- [Phase 164]: Proposal and installed-host test groups remain outside repository-only CI behind dedicated non-vacuous aliases. — Repository evidence, human approval, and controlled-host proof are distinct authorities.
- [Phase 164]: Tracked ledger subjects require lstat regular worktree entries before Git-index identity is evaluated. — This prevents symlink targets and every other non-regular entry type from becoming repository truth.
- [Phase 164]: Exact-one stage-0 Git records are accepted only in modes 100644 and 100755. — Structurally valid non-regular objects receive a stable invalid-index-mode failure after exact identity is established.
- [Phase 164]: Repository-only attacks authenticate and dispatch exclusively inside disposable canonical repositories; controlled-host proof remains separate.
- [Phase 164]: Disposable fixtures bind origin/main to current HEAD or its predecessor to prove ahead counts zero and one explicitly.
- [Phase 164]: Plan 164-37 is the current approval authority and Plan 164-38 is the current installed-loader authority.
- [Phase 164]: Plan 164-23 remains only as superseded earlier-generation installation provenance inside the historical boundary.
- [Phase 164]: Completed-plan artifact discovery accepts an empty list only for a standalone explicit files_modified: [] declaration; every missing or malformed shape fails with a stable tag.
- [Phase 164]: repo_root must prove Git work-tree identity before ls-files, while authority_root remains a directory-only policy fixture boundary.
- [Phase 164]: Completed Plans 164-40 through 164-43 contribute provenance only through structurally declared modified subjects, each resolving to exactly one current complete ledger row.
- [Phase 164]: Fresh repository-only and controlled-host results remain separate ordinary authorities; T-164-109 stays open until the terminal lifecycle completes.
- [Phase 165]: Phase 165 terminal authority uses a separately staged v2.7 loader/finalizer and leaves the Phase 164 pair byte-identical.
- [Phase 165]: Installed-host proof remains opt-in and excluded from repository CI; repository fixtures authenticate and execute staged bytes only.
- [Phase 165]: Phase 161 Plan 04 owns WSPC-01, WSPC-03, and WSPC-04 completion claims; WSPC-02 remains owned by Plan 05.
- [Phase 165]: Canonical validation refreshes retain historical green evidence while adding current workflow audit trails; they do not reinterpret Phase 164 terminal authority.
- [Phase 165]: Phase 164 terminal evidence remains immutable successful history; Phase 165 owns the separate pre-archive reconciliation and eventual archived-v2.7 terminal authority. — Live lifecycle ledgers must not treat the completed Phase 164 proof as current milestone authority.
- [Phase 165]: The v2.7 lifecycle remains exactly Phases 161-165 with the same 16 requirements, accepted 14-PR debt, and no legacy quick-task attribution. — D-09 through D-11 preserve scope and evidence-backed debt without inventing new ownership.
- [Phase 165]: state.json is generated only by publishStateContract, with a second publication required after final archive-related Markdown edits. — Machine state must derive from the final human-authored lifecycle sources at both pre-archive and post-archive boundaries.
- [Phase 165]: Plan 165-04 approved an absent/create predecessor with no backup and a guarded remove_created rollback bound to regular-file type, mode 0500, and the approved digest.
- [Phase 165]: Plan 165-04 used same-filesystem atomic no-overwrite publication so a raced destination cannot be replaced beyond the approved tuple.
- [Phase 165]: Plan 165-04 proved installed readiness only; the v2.7 terminal invocation remains ordered after archive and protected evidence gates.
- [Phase 165]: Canonical milestone audit and archive begin only after execute-phase returns with passed ordinary verification and completion metadata.
- [Phase 165]: The archive checkpoint binds a fresh exact preview while scoped git.create_tag=false is restored byte-for-byte before convergence.
- [Phase 165]: Final state publication and commit precede protected exact-SHA evidence and the one permitted installed terminal invocation.
- [Phase 166]: GREEN-01/GREEN-02: widened verify.support_contract.admin to directory-scoped run (325 newly-executed tests) and wired a measured ExCoveralls coverage floor for mailglass_admin, demonstrated (not asserted) to fire on regression.
- [Phase 166]: GREEN-03: enforced the anti-vacuity suite floor on the required core_deterministic_suite lane by setting MAILGLASS_SUITE_FLOOR: "1" in ci.yml, guarded by a new occurrence-count drift test mirroring the advisory-matrix.yml trio; no floor constants were re-pinned (measured 2134 executed vs 1576 floor, 7 skipped == 7 ceiling).
- [Phase 166]: Clock-proof: faketime does not intercept the BEAM clock on this toolchain (macOS SIP strips DYLD_INSERT_LIBRARIES); maintainer accepted the fallback evidence (real un-faked audit run + committed date-boundary test) as satisfying CTRL-04's clock-fake clause.
- [Phase 166]: lib/ exemption confirmed by maintainer: accepted_advisories.ex data-only edit (recheck_by + reason text) is CTRL-04's named exemption to the milestone's no-product-code-changes constraint (D-31).
- [Phase 166]: recheck_by: ~D[2027-03-17] confirmed as the standing decision for both cowlib advisory entries (D-30), with named falsifiable re-check for next cycle.
- [Phase 166]: CTRL-02/CTRL-03 code changes (release-please early-return deletion + bounded classify-and-retry) are implemented and merged, but their acceptance criteria are post-merge observations (a green push run at an already-tagged SHA; three consecutive agreeing push/schedule runs). Carried as explicitly pending evidence per D-37 — not marked complete — until 166-05/166-06 or Phase 167 merges naturally supply the observations.
- [Phase 166]: D-20's release-please.yml line citations (:119/:179) are stale; the semantic clause (the gh api calls that already classify to cannot-check) governs. Verified the two gh pr list calls at lines 572/684 are the correct and only wrap targets; maintainer confirmed this reading.
- [Phase 166]: 166-05: GREEN-04 isolation uses an rsync scratch copy with default paths, not MIX_DEPS_PATH/MIX_BUILD_PATH (broke cowlib's erlang.mk build) or a new CI job (requires lane-registry registration). — Both prior-executor blockers resolved by orchestrator and re-verified locally before implementation.
- [Phase 166]: 166-05: reference/demo_app/mix.lock's three mailglass sibling entries refreshed to the published 2.6.0/2.6.0/2.3.0 line so GREEN-04's hex build can compile (frozen 2.0.0 lock predates mailglass_admin's :navigation dependency). — mix.exs ~> 2.0 constraints already permit this; only the lock was stale.
- [Phase ?]: CTRL-01: post-publish-smoke resolves an inactive ledger's published baseline via a new baseline-versions verb + ledger-status peek; distinct cron-guard baseline output never reuses completed=true
- [Phase ?]: CTRL-05: repo-hygiene cannot_check exits a distinct nonzero code from blocked; PR predicate widened to open >14d (day-granularity) OR failing required check
- [Phase ?]: [Phase 167]: MAINTAINING.md's exclude-paths count is derived from release-please-config.json at test time (count_word!/1 1..30 map), never a second hardcoded literal — proven via a live mutation.
- [Phase ?]: [Phase 167]: MAINTAINING.md/CONTRIBUTING.md publish-fan-out and sibling-pin claims corrected (required_reviewers gate named explicitly, bare ~> 2.0 sibling constraint replaces the stale fix(inbound) floor-bump instruction).
- [Phase ?]: [Phase 167]: New MAINTAINING.md ## Release Close-Out runbook added and pinned with File.exists?/1 over every scripts/*.sh|.exs path it names, proven via a rename-and-revert mutation.
- [Phase ?]: [Phase 167]: DOCS-01/STAND-01 — STATE.md's ongoing PR/issue state is delegated to a live gh audit script (scripts/check_state_md_pr_refs.sh) and pinned offline by refusing the shape of a hardcoded open-count claim, not by asserting today's count; the three mix Dependabot entries are grouped (minor+patch) and carry an `open-pull-requests-limit` of 3, with majors and security-updates left individually reviewable.
- [Phase ?]: [Phase 167]: CLAUDE.md's sibling-pin/auto-merge release-mechanics claims corrected (bare ~> + linked-versions replaces the stale == pin; disarmed-auto-merge + protected candidate-digest dispatch replaces the false auto-merges-on-green claim); README.md links guides/upgrading-to-v2_0.md (wildcard-generalized); CHANGELOG.md's 2.0.0 section additively names the Phases 132-137 schema-isolation move.
- [Phase ?]: [Phase 167]: DOCS-04's migration-guide version lockstep dissolved permanently (not re-tightened) — the guide's ~> X.Y pin joins release-please.yml's existing pin-resync sed loop + SYNC_PATHS, and docs_contract_test.exs asserts it dynamically via package_major_minor!/dependency_constraint!, mirroring the README contract test.
- [Phase ?]: [Phase 167]: DOCS-05's css_inliner: :none rejected at validation (not honored) per the milestone's single-permitted-lib-change pre-authorization — the key validated but had zero effect and zero adopter-facing documentation; NimbleOptions now raises naming :premailex.
- [Phase ?]: [Phase 167]: DOCS-05's outbound.ex moduledoc and api_stability.md injected-forms list corrected against source (Reconciler resolves orphan webhook Events, not orphan :queued Deliveries; the actual Mailglass.Message import/new(assigns \\ [])/defoverridable new: 1 replace three wrong claims), both pinned by source-coupled ExUnit assertions rather than proofread.
- [Phase ?]: [Phase 167.1]: D-05 widening added exactly one new admissible pass pair (pending / proposal_awaiting_release_action) to release-please.yml's twin predicates -- a positive observation reachable only after gh pr list succeeded and exactly one open proposal was counted; capture-proposal's should_run gate left byte-identical so an un-gated discovery can never validate a pre-sibling-sync digest.
- [Phase ?]: [Phase 167.1]: CTRL-02/CTRL-03's structural block is closed (167.1-01 merged the code fix), but both requirements' Accept clauses are post-merge observations this plan cannot produce -- they remain evidence-pending, not complete. Plan 02 owns the harvest.
- [Phase ?]: CTRL-02/CTRL-03 requirement prose corrected to name the measured conflated-should_run-flag mechanism (D-06); both Accept clauses left byte-identical
- [Phase 168]: Keep tenant_id as the URL and filter-submission scope; remove duplicate Account filter selection.
- [Phase 168]: Keep selected Account identity and scope switching in shared operator chrome; keep Preview outside production Account scope.
- [Phase 168]: Preserve host-owned tenant resolution and authorization; Account option links are navigation aids only.
- [Phase 168, superseded by Phase 169]: Health now uses the approved two-column arrangement and one column below 768px; the earlier three-column decision is historical.
- [Phase 168]: Filter submit busy labels use fixed-width buttons to preserve action position.
- [Phase 168]: Stale/unavailable Delivery states use approved recovery copy and never invent an observation time.
- [Phase 168]: Keep System, Light and Dark visible beside native radio controls and preserve the existing persisted preference.
- [Phase 168]: Use explicit alert/status live regions, exact UTC timestamp names and keyboard-accessible feedback dismissal.
- [Phase 168]: Render missing timestamps as Unavailable and never invent stale observation times.
- [Phase 168]: Quick view returns focus only to the stable row ID matching its URL-selected delivery.
- [Phase 168]: Gallery Flash specimens render inline so they cannot obscure other gallery controls.
- [Phase 168]: Replay request and replay completion remain distinct; missing evidence is labeled unavailable.
- [Phase 169]: Keep exact Delivery selection independent of the current page and time window.
- [Phase 169]: Retain compatible filters across Account switches while clearing page and object evidence IDs.
- [Phase 169]: Use content-column width for the table-to-card breakpoint.
- [Phase 169]: Keep the five Health populations independently readable with windowed evidence bound to one as-of instant; active suppressions remain current-at-read.
- [Phase 169]: Resolve exact Account webhook and Event IDs independently from Delivery list membership, and name a Delivery only when a unique persisted linkage exists.
- [Phase 169]: Keep exact support read functions documentation-hidden while exporting their module through the core boundary for Admin use.
- [Phase 169]: Show at most 100 chronological Events, detect overflow with row 101, and resolve selected Events independently by Account, Delivery, and Event.
- [Phase 169]: Keep exact recorded UTC values visible and make local time a separately labeled supplement.
- [Phase 169]: Present one current Mailglass suppression match separately from historical Events and Account-wide active-record totals.
- [Phase 169]: Freeze the selected webhook ID and material Account, Delivery, provider, receipt-time, and eligibility facts at review open.
- [Phase 169]: Re-read and compare the same target before host authorization; reject stale or replaced review without selecting a substitute.
- [Phase 169]: Use command-returned row counts for local outcomes and persisted audit reads only for terminal evidence.
- [Phase 169]: Do not expose raw audit metadata, actor identifiers, failure reasons, or exception bodies in operator feedback.
- [Phase 169]: Final Back to deliveries clears selected Delivery, full-detail mode, and exact support focus while preserving Account and committed list state, per the approved UI spec.
- [Phase 169]: Keep dev-gallery theme specimens stacked through tablet widths; use actual available content width for production collection layout.
- [Phase 169]: Terminal audit database write failure is trigger-tested at core and LiveView boundaries; safe failure feedback retains context while normalized writes roll back.
- [Phase 169]: Exact support records use neutral labels with current status and proven reconciliation linkage. Explicit new replay review refreshes candidates; private dialog correlation rejects old queued confirms.
- [Phase 168]: Keep Delivery technical identifiers intact and use browser-verified arbitrary wrapping to close the 320–1440px overflow gap.
- [Phase 168]: UXF-03: enforce the approved 4px spacing grid across seven shared operator, Inbound, and Preview templates with source, generated CSS, and rendered browser assertions.
- [Phase 168]: UXF-03 rendered spacing verification remains in the existing advisory operator-browser lane.
- [Phase 170]: Only literal :no_change callback results assert no mutation; ignore and failures stay distinct. — Execution history must preserve an authoritative callback fact without inferring state from unrelated outcomes.
- [Phase 170]: Only SES auth :sns_x509 is rendered as a fixed authentication fact; all other verification input is unavailable in ordinary evidence. — Provider maps can contain personal data, credentials, route bindings, exception text, and markup. An exact allowlist prevents arbitrary values from reaching ordinary HTML while retaining one source-backed safe fact.
- [Phase 170]: RoutingTrace is explicitly labeled as a simulation of the currently configured router. — Persisted ExecutionRun and durable route-binding records are historical facts. Current rules may change and cannot establish which route ran when the message arrived.
- [Phase 170]: The routing disclosure uses native HTML details and summary elements. — Browser-owned disclosure semantics keep keyboard operation and expanded state aligned with visibility without adding JavaScript or duplicating state in LiveView.
- [Phase 170]: Latest fresh disposition uses inserted_at descending with ExecutionRun ID descending as the tie-breaker. — A deterministic shared order keeps list and exact detail aligned when persisted runs have equal insertion timestamps.
- [Phase 170]: Keep :no_change distinct from :ignore in list, detail, filter, and timeline vocabulary.
- [Phase 170]: Map nil latest-fresh outcome to No history; reserve No match for literal :no_match.
- [Phase 170]: Omit free-form outcome_reason and failure metadata from the operator timeline.
- [Phase 170]: Tenant-scoped replay eligibility uses stored binding/history, never current-router matching. — Eligibility must explain the exact stored replay target without guessing or leaking raw evidence.
- [Phase 170]: A replay review is a short-lived snapshot, not an authorization token. — At confirmation, reread the selected tenant/record and eligibility, then use the existing host authorization immediately before replay.
- [Phase 170]: Replay consequence copy must name the recorded Mailbox and stored message behavior. — Operators must distinguish execution with current code from current-router simulation and provider redelivery.
- [Phase 170]: Replay review identifiers are consumed server side; busy wording describes only local in-flight work.
- [Phase 170]: Replay outcome feedback is derived from the returned structured result and remains separate from later timeline reads.
- [Phase 170]: Selected history is labeled through its last successful scoped read and refreshed through an explicit native control.
- [Phase 170]: Replay command feedback remains separate from the timestamped history snapshot; native Refresh history performs the next scoped timeline read.
- [Phase 170]: The deterministic browser fixture persists the same durable execution-route binding required by replay eligibility.
- [Phase 170]: Actual 200% zoom stacks shell actions and gives the evidence disclosure 44.1px minimum height for strict 44px acceptance.
- [Phase 170]: INUX-01 through INUX-04 remain unclassified/unresolved in the spec-less edge probe; no taxonomy was assigned.
- [Phase 171]: Display the full Mailable module path and scenario in the compact picker so narrow layouts retain the selected identity.
- [Phase 171]: Render discovery, missing-scenario, and discovery-error states separately with actionable copy for each.
- [Phase 171]: Describe Preview as Mailglass.Renderer output and keep route exposure under the host application's dev guard.
- [Phase 171]: Treat a valid empty preview_props/0 list as a missing-scenario setup state.
- [Phase 171]: Edit only text, integer, float, boolean, and calendar-valid Date defaults with complete, type-preserving parsers.
- [Phase 171]: Keep maps, structs, atoms, and timezone-sensitive DateTimes read-only with guidance to edit the Mailable scenario.
- [Phase 171]: Retain renderer artifacts only after success and label prior output as not current during pending, validation, and render errors.
- [Phase 171]: Retry through the existing render event and reset to the selected scenario defaults.
- [Phase 171]: Label Preview outputs by provenance and distinguish the shared Renderer stage from downstream preflight and delivery.
- [Phase 171]: Use manual-activation tabs so arrow-key focus remains local and does not send a LiveView event.
- [Phase 171]: Mount the script-disabled HTML iframe only while its panel is selected, with remote resource behavior documented.
- [Phase 171]: Label preview widths as CSS pixels, with concise visible values and complete accessible names.
- [Phase 171]: Keep controls stacked until the wide breakpoint and remove the spacing-token max-width that collapsed the selected identity.
- [Phase 171]: Treat preview browser screenshots as preview-pipeline evidence only, not recipient-client or email dark-mode certification.
- [Phase 172]: Keep Renderer.render/2 responsible for replacing text_body from rendered HTML while retaining the public setter.
- [Phase 172]: Use the existing Floki traversal and normalization; do not add a dependency or alternate MIME path.
- [Phase 172]: Valid GET remains informational and does not change subscription state.
- [Phase 172]: Fixed state atoms render failure copy without recipient or token assigns.
- [Phase 172]: Configured redirect applies to GET only; POST remains the mutation path.
- [Phase 173]: Evidence resets require a strict run-owned project identity plus the existing token.
- [Phase 173]: Only validated pinned baseline bytes and revalidated sanitized PNG pairs can enter candidate evidence.
- [Phase 173]: UIQ-03 remains Pending until required exact-SHA CI, clean acceptance inputs, local regression, and retained evidence all pass.
- [Phase 173]: Bind current browser and preview evidence to candidate SHA 3d6314bae62729b921b6ed7049adbda5181c5b64.
- [Phase 173]: Keep the retained preview and detached candidate available for owner review, with exact scoped cleanup commands recorded.
- [Phase 173]: Leave UIQ-03 incomplete until owner acceptance, full local gate proof and exact-SHA required CI Green are established.
- [Phase 173]: Use sparse exclusions before candidate materialization and exclude both protected inputs from Docker contexts.
- [Phase 173]: Install only lockfile-pinned Mix/npm dependencies in the detached candidate and restore only candidate-generated demo lock drift.
- [Phase 173]: Keep delivery incomplete until required exact-SHA CI Green and protected owner acceptance are verified.
- [Phase ?]: v2.10 reuses the supplied ui-quality-engine scope and focused research; no additional milestone ecosystem pass and no change to workflow.research. — Owner chose reuse; upstream stopping rule says implementation research belongs at actual phase uncertainties.
- [Phase 174]: The retained Delivery Storybook variations use the compile-time JSON scenario manifest through a pure projection builder; empty Helios remains connected-route-only.
- [Phase 174]: Fixed-overlay component stories keep a 600px iframe canvas so Storybook content-height sizing does not clip them.
- [Phase 174]: Keep Inbound native disabled buttons and compare raw :accept at the production component boundary.
- [Phase 174]: Normalize only generated selected IDs and documented timestamp precision or anchors; preserve meaningful projection values exactly.
- [Phase 174]: Keep unavailable and empty cases within their real rendering and route proof boundaries.
- [Phase 174]: Use one canonical production hooks.js asset and assign it to Storybook's hook registry without socket creation.
- [Phase 174]: Count sockets by browsing document because the Storybook explorer and preview iframe each own a legitimate transport.
- [Phase 174]: Keep the pinned Phoenix LiveView and PhoenixStorybook versions; verify both resolved clients instead of upgrading.
- [Phase 174]: Keep Light/Dark/System preference and OS resolution on the retained story root; do not write the authenticated host preference or create another socket.
- [Phase 174]: Serve production hooks plus the local theme adapter from a Demo-only versioned route. The pinned PhoenixStorybook macro evaluates use options before module attributes, so js_path uses the computed literal hash with a compile-time equality guard.
- [Phase 174]: Scope Inter, Inter Tight, and IBM Plex Mono to the production .mg-admin-root, display, and code roles while retaining existing global defaults.
- [Phase 174]: Keep source CSS, compiled bundle, and served response digests as separate receipt fields; assert byte equality only for built and served CSS.
- [Phase 174]: Reuse Admin's locked @axe-core/playwright dependency in a dedicated Storybook scan config.
- [Phase 174]: Require independent report identity and exact rule/target/scenario/state/theme fingerprint comparison.
- [Phase 174]: Keep incomplete Axe results explicitly triaged against a reproduced pre-repair report; approve no violations.
- [Phase 174]: Make each quick-view dialog focusable and use native disabled Delivery boundary buttons.
- [Phase 174]: Keep the selected Phase 174 sweep in the existing advisory Demo Browser Evidence job; do not promote it to a protected required context.
- [Phase 174]: Measure the full hosted job against a same-profile successful baseline; report the observed 15-second wall-budget overage without implying causality or critical-path latency.
- [Phase 174]: Keep Axe violation approvals empty and retain incomplete findings as incomplete even when triage removes them from the untriaged count.
- [Phase 174]: Keep Delivery's inert boundary and Inbound's native disabled-button boundary semantics distinct.
- [Phase 174]: Leave non-Phase-174 feedback with its named Phase 175–178 owners; defer set-wide STORY-07 and zoom reconciliation to Phase 178.
- [Phase 174]: D-52 reaffirmed: target zero owner UAT; automate observable criteria, repair routine defects, and close evidence-backed rows without confirmation. — Owner requested shift-left integration/e2e/smoke/seam proof, justified reuse of existing CI lanes, and durable records that prevent repeated UAT loops; see .planning/METHODOLOGY.md.
- [Phase 175]: Replay target identity remains server-owned; browser events supply only the validated entry origin.
- [Phase 175]: Quick view and Full detail share ReplayAction, with review entry shown only for exact or explicitly ambiguous target sets.
- [Phase 175]: Keep suppression refresh on the existing tenant, recipient, and stream-scoped query; prove external changes through fresh reads without changing domain semantics.
- [Phase 175]: Show only recorded expiry and known reason-based policy; label unknown expiry and policy as not recorded.
- [Phase 175]: The shared replay shell owns accessible overlay presentation; domain wrappers keep identity, eligibility, commands and outcomes distinct.
- [Phase 175]: Lower the Inbound quick-view layer while replay review is open so modal pointer actions remain reachable and selected context stays mounted.
- [Phase 175]: Replay failures stay mounted and recovery uses a fresh exact-scope review.
- [Phase 175]: Unavailable target evidence allows review again without enabling replay confirmation.
- [Phase 175]: Keep authorization, audit, and idempotency at the existing command boundary; revocation control is test-only.
- [Phase 175]: Keep empty Helios route-only and never fabricate a selected Delivery record.
- [Phase 175]: Retain Axe incomplete findings separately from violations and add separately identified review runs.
- [Phase 175]: Check every current Axe contrast selector match in the story root and keep the lowest ratio per selector.
- [Phase 175]: Refresh persisted fidelity source identity and executed case inventory when the source changes.
- [Phase 175]: Keep Phase 175 selection composable with the existing isolated Phase 174 runner and CI lane.
- [Phase 175]: Require exact nonempty expected/executed case IDs and current source/asset identity; process exit alone is not evidence.
- [Phase 175]: Retain Axe incomplete findings as incomplete and preserve failed historical evidence with rendered triage separate.
- [Phase 175]: Use the isolated mailglass_demo_phase175_05 database because the default Demo database had a migration ledger but lacked the Demo schema; leave default untouched.
- [Phase 175]: The eight judgment-tier prohibitions (UXF-12, OUTUX-07/08, REPLAY-04..08) are machine-checked by `phase175_prohibition_contract_test.exs` (mutation-proven) and closed as automated UAT. D-52 now covers prohibitions; see METHODOLOGY.md.
- [Phase 176]: Phase 176-01: window_hours=168 stays in committed filter URLs; only blanks and page=1 are dropped, query keys sorted
- [Phase 176]: Phase 176-01: filter commits read the Account only from socket.assigns.selected_tenant_id; hidden filters_tenant_id input deleted
- [Phase 176]: Phase 176-01: search edit history = push first commit, replace later ones, tracked via pending/last commit kind settled in handle_params; canonicalize and recover replace
- [Phase 176]: Inbound contacts: dedupe key is {local part exact, domain downcased}; unparseable = not exactly one @ with non-empty sides; spoof flagged when display name embeds a different address
- [Phase 176]: message_identity derives its recipient label from context (:inbound -> Delivered to) with no new public attr; Inbound Quick view projection unwidened
- [Phase 176]: Evidence card: one persistent disclosure toggle; caption and toggle render only when evidence is present; reveal handlers/telemetry unchanged
- [Phase 176]: 176-04: stale count hidden (D-15); stale title carries HH:MM UTC load time with a Components.timestamp line
- [Phase 176]: 176-04: persistent sr-only status region text is a pure function of settled read state (ResultsStatus.text/1); drafts never change it
- [Phase 176]: 176-05: checksum stays out of the five evidence facts as a scope choice (InboundEvidence stores raw_mime_sha256/fingerprint); payload size/header count are nil when unknown and render Unavailable, never 0
- [Phase 176]: 176-06: FilterSearchSync updated() hook path ships (demo LV 1.1.33 spike 2 passed, admin LV 1.2.13 3 passed); no push_event fallback
- [Phase 176]: 176-06: any hooks.js body change must re-pin the demo Storybook review-JS md5 in reference/demo_app/dev/mailglass_demo_web/storybook.ex
- [Phase 176]: Plan 07: Inbound filter_draft_params retains a rejected outcome/window only for a field in error, so a blank window never becomes a Custom period option
- [Phase 176]: Plan 07: Inbound same_location? canonicalizes both queries; committed Inbound URLs keep window_hours=168
- [Phase 176]: 176-08: inbound-evidence-* scenarios stay out of axe_selection (20); a11y for revealed/denied/invalid proven on connected routes in 176-10
- [Phase 176]: Inbound retry_inbound derives the selected record id from the page URI so Retry after a failed detail read keeps the URL selection
- [Phase 176]: Inbound stale retention keys on tenant/provider/outcome/search/window/page; only a same-key failed read is :stale, any other key is an error with no rows
- [Phase 176]: 176-10: coupled browser reds were Phase 175 and plan 176-03 spec drift, fixed in specs only; axe 'no new violations' measured against a per-collection, per-theme neutral baseline because Deliveries row buttons carry a Phase 113 aria-selected-on-button defect
- [Phase 176]: 176-11: Evidence card size and reveal share raw_source/1 (raw_payload first, then raw_mime); size is byte size of the revealed text; unencodable payload stays the source (Unavailable); nothing stored hides the reveal control; denial announced from the persistent status region (UI-SPEC rows superseded per D-26).
- [Phase 176]: 176-12: copy_value accessible name is "Copy <label>: <value>" (WCAG 2.5.3), fixed in the shared component for all 13 call sites; browser locators use full exact name where value in scope, anchored regex elsewhere
- [Phase 176]: 176-13: Deliveries treats a non-default window as a filter (non_default_window?/1); mobile toggle uses mg-inbound-filters-open class; PubSub refresh keeps status text (D-16); blank window_hours = absent (bounded D-13)
- [Phase 176]: 176-15: Draft note unchanged (D-12 as written); it co-occurs with the URL note, which is keyed on filter_url_invalid (assigned only in handle_params)
- [Phase 176]: 176-15: WR-05 fixed in product: rejected enum value stays selected as an enabled 'Not applied: <value>' option (enabled so re-post does not silently clear the filter)
- [Phase 176]: 176-14: P9..P13 gap prohibitions are mutation-proven contract describes; P13 asserts the URL note present and never the draft note absent (D-12/D-13)
- [Phase 177]: 177-01: Preview Back destination is rebuilt only from host navigation plus a closed-set surface and opaque id (ReturnContext); minting skipped for non-local preview_path (A3); theme sanitizer rejects dot segments (A2)
- [Phase 177]: 177-02: Health goldens are issues/activity keyword blocks; seeded ids masked as {key} in hrefs; quiet seed used for the empty state
- [Phase 177]: 177-04: Health column is a plain block (no grid gap) so status mt-md and activity mt-lg hairline spacing is not doubled; per-issue help stays the default tertiary field_help
- [Phase 177]: 177-05: Health notice sentences come from a closed notice_copy(status, panel) clause set; stale clauses return the lead-in and the shared timestamp follows
- [Phase 177]: 177-10: demo AdminAuth denies logged-out :operator_access with /demo/login?return_to=<arrival path+query> from get_connect_info(:uri); safe_return_to/1 stays the single validator
- [Phase 177]: 177-06: SurfaceNav scope attr defaults to :preview so a forgotten call site shows no Account identity; Account menu anchors to the header below md (spans group) and the details at md+ (aligns with summary)
- [Phase 177]: 177-07: Account-control e2e locators scope through the visible scope group (option/status/id) rather than visibility-filtering hidden-until-open elements; aria-label removed from role-less Account context div (axe aria-prohibited-attr)
- [Phase 177]: 177-08: Health composition A (single 42rem column) wins the bounded A vs B comparison; both pass G1-G7, tie-breakers 1-3 tie, layout rules 3 vs 8 decides; production unchanged
- [Phase 177]: 177-08: unavailable Health state is produced by arming a one-shot failed_ingest fault on Deliveries and reopening Health from the scope nav; empty uses the helios-void persona
- [Phase 177]: 177-09: northstar_normal Health story mirrors the real route's no-issue derivation; parity test also compares activity totals; story iframes resolved by stable id prefix
- [Phase 177]: 177-11: Phase 177 prohibitions are 16 violation-list detectors in phase177_prohibition_contract_test.exs, each mutation-proven; the docs rule guards against ever claiming the push_patch Account switch re-runs host authorization (gap captured as an open todo)
- [Phase 177]: 177-11: Pre-existing core (3), format (10 files), credo (6) and axe-baseline (3) failures recorded with pre-phase evidence in 177-AUTOMATION.md and deferred-items.md, not fixed
- [Phase 178]: 178-01: Preview read-only note wording kept verbatim after ux-writing review; editable fields describe only their own parse error (described_by/2), read-only displays reference preview-assigns-readonly-note
- [Phase 178]: 178-02: feedback ledger rule is phase-independent (never reads owner_phase), archive roots globbed, pointers must be path or path#anchor
- [Phase 178]: 178-03: D-14 honored via slim sibling scripts/check_phase178_candidate.sh (173 script cannot run for non-173 candidates); launcher/teardown act only on mailglass-phase178-review-* projects and /tmp/mailglass-phase178.* parents
- [Phase 178]: 178-03: cost disposition refuses runs whose head_sha is not the candidate SHA and never zero-fills a missing job; runner platform comes from a published label table or a saved job log, recorded in provenance
- [Phase 178]: D-16: STATE.md permanent facts re-homed to the v2.8 DOCS-01 record; prohibitions stay on STATE.md
- [Phase 178]: 178-04: Preview technical identity is inspect(mod).scenario shown as visible monospace text; same-Mailable collisions fall back to raw atoms, leaf collisions take the shortest unique namespace suffix
- [Phase 178]: 178-05: Preview authoring facts resolve identifiers through a closed compile-time map; STORY-07 accounting is computed from the manifest and held equal to 178-AUTOMATION.md by doc-truth tests
- [Phase 178]: 178-05: Preview stays pure-only (story-render-only); typed_values is checked against the live /dev/mail route by field-set equality, with no persisted projection check
- [Phase 178]: 178-06: Phase 176 CSS-zoom cases relabelled, not migrated; the real-zoom filter proof lives once in phase178-real-zoom.spec.js (one persistent context, per-route real-zoom receipts)
- [Phase 178]: 178-07: StatCard font-role receipt compares the story with the production Admin gallery (same CSS bytes); no serif reproduces so no story or setup change; ledger invariant asserts no pending or partial row
- [Phase 178]: 178-11: P1 -help id family scoped to assigns-*-help (preview-backdrop-help is a different control); P4 collisions derived from ScenarioLabel.humanize/1 alone
- [Phase 178]: 178-08: operator timeout projection uses the count method (889 x 311 / 230 = 1203 s, within the 1440 s margin); the 20 minute sandbox-owner lifetime is a second bound with about 300 s of margin
- [Phase 178]: 178-08: the three axe 'scan deliveries' timeouts were fixed (replayable row), not recorded as pre-existing, so plan 178-09 has no recorded advisory reds
- [Phase 178]: 178-08: candidate_sha 2bdf18161182beeb286435b556f26e205976e658 frozen after a full local gate; demo_app lock refreshed for floki 0.38.5 and mailglass_admin publish allowlist refreshed
- [Phase 178]: 178-09: hosted run stopped on new advisory failure (Demo Browser Evidence missing @playwright/test for storybook-axe.test.cjs); draft PR #317 open, CI Green + Guard Release Trigger success; no cost disposition; 178-10 precondition fails
- [Phase 178]: Move the Playwright require into verifyStoryAccessibility and guard every CI node --test entry file. — The pure helpers can load in the Demo Browser Evidence job without installing mailglass_admin or moving the test out of its evidence lane; the new contract models each CI job's installed roots and fails on eager package loads.
- [Phase 178]: Count only timestamped Playwright summaries in timestamped GitHub logs, while preserving untimestamped local summaries. — The untimestamped lines after GitHub's notice header repeat list-reporter counts, so excluding them fixes hosted double counting without changing local CI=1 log parsing.
- [Phase 178]: Measure a failed Operator Browser Gate only from an exact run-and-job advisory-red record. — This enables honest cost measurement for a title that 178-17 classified as advisory while preserving success requirements for Demo, Support and CI Green and refusing unmatched, timed-out or cancelled results.
- [Phase 178]: Limit the Demo lock refresh to phoenix_html 4.3.0 to 4.4.0, as named by the locked-dependency check.
- [Phase 178]: Keep phase_164_repository_truth_test.exs:261 as the sole documented local-only CI exception; do not change its unrelated repository-truth contract.
- [Phase 178]: Keep UIQ-06, UIQ-07 and UIQ-08 hosted-dependent rows pending until hosted verification covers the re-frozen candidate.
- [Phase 178]: A fresh user-originated approve-all reply authorized the fast-forward push, draft PR 317 body update, and one ci.yml dispatch for candidate 255422cbe6e16c570ccb465246c2394fa3190866.
- [Phase 178]: The PR and dispatch runs both failed in Demo Browser Evidence and Hex Audit; keep hosted acceptance pending until plan 178-17 classifies the evidence.
- [Phase 178]: Do not continue Plans 178-18 or 178-19 on candidate 255422cbe6e16c570ccb465246c2394fa3190866. — Both approved attempt-1 hosted runs failed the required Hex Audit because phoenix_html 4.3.0 is flagged by EEF-CVE-2026-117645; Demo Browser Evidence also failed in both runs. Plan 178-17 requires an honest stop and prohibits hosted cost disposition after either red. Resolve the failures, freeze a new candidate, and obtain fresh approval before another hosted run.
- [Phase 178]: Keep the checkout on main; record gsd/v2.10-ui-repairs-storybook as the future remote target ref.
- [Phase 178]: Reuse the saved cold/warm pilot only after selected-source digests match the committed recovery bytes.
- [Phase 178]: Keep hosted, preview, and owner authority unset; UIQ-06/07/08 remain open.
- [Phase 178]: Owner approved exactly three one-time hosted operations for candidate f5138e94cd32daf29720f794cf3fbb464c3f1b86; the conditional preview was not launched after the dispatch workflow finished with an advisory failure.
- [Phase 178]: Preview Capture Advisory is advisory in ci.yml, but this new missing-inotify-tools setup failure lacks a prior source classification, so Plan 178-22 stopped with the failure preserved.
- [Phase 178]: Keep hosted cost not_measured and UIQ-06, UIQ-07 and UIQ-08 open; do not run Plans 178-23 or 178-24.
- [Phase 178]: Cycle 04's D-12 placement disposition is scoped to the preapproved review cycle; all measured overages, counts, and gates remain visible.
- [Phase 178]: The single preview attempt is consumed after the required demo/login return route returned HTTP 302; UIQ-08 stays open until a newly approved preview passes routes and markers.
- [Phase 178]: Refresh only the demo nimble_options lock entry to 1.2.0; keep the separate cowlib advisory visible.
- [Phase 178]: A consumed Cycle 06 preview approval does not transfer to changed source; any future preview needs a new candidate, current exact-source CI, and fresh bounded approval.
- [Phase 178]: Keep UIQ-08 open because local dependency installation and compilation do not establish a working owner preview.
- [Phase 178]: Stop Cycle 07 after the required Support Contract Admin failure; do not dispatch, retry, rerun, or launch a preview.
- [Phase 178]: Leave Cycle 07 cost unmeasured and preview-ineligible; Plans 23–24 and UIQ-08 remain blocked/open.
- [Phase 179]: delivery_class/1 ships in Phase 179 over a map with a :status key, honouring delivered_at, bounced_at and terminal when present; the three-field operator row limitation (bounce then open reads Sent) is pinned by a named test and handed to Phase 182
- [Phase 179]: MailglassAdmin.Copy keeps one sanctioned status_badge fallback (Unknown) because gallery_live renders a nil specimen; strict Copy and StatusMap readers raise for nil and :subscribed
- [Phase 179]: Status atom universe is 26 (25 badge atoms plus :subscribed); Not sent is a pre-send block only and no library code writes Delivery.status :suppressed
- [Phase 179]: Brand pin verifier is scripts/brand_pin.exs tested from core test/scripts (never under lib/mix/tasks); offline verify is merge-blocking, the TLS-verified online check is advisory
- [Phase 179]: The /brand/ and /mailglass-brand/ ignore rules live in brandbook/.gitignore; the root .gitignore stays untouched because phase 164 audits every line of six ignore files
- [Phase 179]: brand pin owned-dir listing walks with File.ls and lstat so hidden files and symlinks count as unlisted; no .gitattributes is added
- [Phase 179]: [179-04] Trademark gate: allowed only when not blocked, before expires, and (clear with register_checked true, or a populated owner_override); the committed record stays caution with register_checked false — Research assumption A4 adopted; expiry applies to the override path too; a clear or register claim without register evidence is an invalid record, not a soft deny.
- [Phase 179]: [179-04] owner_override must be mirrored by an identical acknowledged constant in the test, and agent-named by values are rejected even when acknowledged; owner-only authorship is a runbook review rule — A test cannot observe who authored a commit, so the control is the mirrored constant plus the agent-name rejection; the authorship rule is stated for reviewers in TRADEMARK-SEARCH.md.
- [Phase 179]: 179-02: Brand v2 compat policy lives at repo-root docs/ (no tarball change); api_stability.md links it by absolute URL; policy test parses the table strictly, verifies by seven kinds, and adds a reverse check over Mailglass.Operator.*
- [Phase 180]: 180-01: scan exclusion is @source not inline("prose") (inline form, not a path exclusion) — A path exclusion of copy.ex would drop four real classes (badge-primary, hero-bell-slash, hero-envelope-open, hero-hand-thumb-up); the inline form also covers any future file and leaves priv/static byte-identical.
- [Phase 180]: 180-01: bundle drift compare lives in non-shipped dev/ MailglassAdmin.AssetsCheck; the shipped assets.build task delegates via Code.ensure_loaded? and apply/3 — Tailwind is an only: [:dev, :test] dep, so the shipped task must not reference it at compile time; the Hex publish allowlist stayed unchanged (mailglass.publish.check --allowlist-only exit 0).
- [Phase 180]: 180-01: contract test asserts drift shape for the removed-prose case, not the literal 139137/136877/74051 sizes — Literal sizes would turn every legitimate token or copy change (Phase 181) into required-lane churn; the measured numbers are recorded in 180-01-SUMMARY.md instead.
- [Phase 180]: 180-01: D-07 ordering deviation held - emulated linux/amd64 cmp identical now; real ubuntu-latest proof is the first support_contract_admin run on the phase PR (run ID still to be appended) — Same sha256-verified Tailwind 4.1.12 binary and CPU architecture as ubuntu-latest; the repo keeps one open PR at a time. Fallback if CI bytes differ: pin the check to the CI platform, never loosen the compare.
- [Phase 180]: 180-02: delete every nested data-theme (D-11); html in layouts/root.html.heex is the sole theme owner, enforced by a required-lane static scan plus document counts (1 for light/dark, 0 for system)
- [Phase 180]: 180-02: Preview frame toggle is a wrapper with color-scheme + background: Canvas around a light-pinned iframe, never a token set; visible change moves from whole panel to email stage
- [Phase 180]: 180-02: gallery duplicate ids floored at 39 (182 before collapse), not asserted zero; remaining ids are component-owned and deferred (deferred-items.md item 3)
- [Phase 180]: Browser theme matrices load the gallery once per theme (cookie + emulated OS + goto); System is no cookie with the OS emulated dark
- [Phase 180]: Pinned e2e test titles and test.setTimeout bounds stay (timeout_evidence_ci_contract_test, bucket_a_coverage_test); theme loops moved inside existing tests
- [Phase 180]: Preview axe cell test (structural.spec.js:2655) times out when axe scans a settled Preview page (script-disabled email iframe stall ~30s); recorded in deferred-items.md item 4, test not edited
- [Phase 180]: 180-04: before-catalog bound to the repository by working-tree bytes (app.css sha256 + root layout blob), LIVE or a superseded.json naming the current bytes; no git objects, no ci.yml change (D-24 refined)
- [Phase 180]: 180-04: delivered-no-open case mapped to pm-demo-invite-001 because the receipt row answers HTTP 400 on its non-UUID replay webhook_event_id (deferred-items.md item 6); DemoData untouched
- [Phase 180]: 180-04: a discarded warm-up screenshot precedes every catalog capture so the double capture is byte-identical; seed runs on the in-harness fallback because exec mix run hits eaddrinuse
- [Phase 181]: [Phase 181-01] Designed token values use one rounding rule, Contrast.composite/3 with Elixir round/1; tokens.json stores that output and token_parity_test recomputes it — A value that does not reproduce is a red test rather than a judgment call; the eleven designed values (link-hover, overlay, selected, eight *-bg tints) are two-book-hex composites
- [Phase 181]: [Phase 181-01] Roles with no admin CSS consumer stay contrast-checked through role-level admin pairs, and a test proves app.css and lib never read them — The $description tag "unreferenced by admin CSS; contrast-checked as <pair id>" cannot rot: a later consumer turns the test red until the tag and pair are updated
- [Phase 181]: 181-02: brand_pin extend verb is the only entry for new assets; it also refuses a pinned entry that no longer equals its zip member — BRTOK-03 no-hand-edit-of-the-pin prohibition then rests on extend, not on verify alone
- [Phase 181]: 181-02: fonts embedded at compile time behind a closed allow-list (allowed_fonts/0); font-bold maps to the 600 face via --font-weight-bold; no font-synthesis-weight guard — All three families ship a 600 face, so font-bold at 600 never synthesizes; a retired name, an OFL text and a traversal are empty-body 404s
- [Phase 181]: 181-02: tabular numerals via a time,td base rule plus the Tailwind tabular-nums utility on the two mobile email list containers — Covers every desktop row and mobile card row without redefining Tailwind's utility
- [Phase 181]: GlyphScan returns one {line, text} pair per non-empty line for both :ex and :heex so every glyph finding names its exact line
- [Phase 181]: U+000D in the gallery raw-MIME specimen is an exact reasoned allow-list entry, not a widening of the 170-code-point subset literal; the subset stays equal to the six woff2 cmaps and is bound to their sha256 values in brand.pin.json
- [Phase 181]: Opacity-modified colour utilities in admin lib are keyed by utility string: seven composite rows (base-content and secondary over base-100 and base-200, both themes, >= 4.5) and three reasoned sub-3:1 edge exemptions whose carrying pair must exist; only a stale exemption is red
- [Phase 181]: Label text takes the secondary role through a zero-specificity :where(.label) rule in @layer utilities (daisyUI draws .label at a 60% mix, 4.2:1 on Sand); a contract guards every daisyUI text colour that mixes with transparent
- [Phase 181]: The axe producer scan is unchanged; a run that scanned a dialog mid fade-in was discarded and re-run, hardening is deferred (deferred-items.md item 3)
- [Phase 182]: 182-01: operator outcome_groups lifecycle flags are true-or-nil (CASE WHEN ... THEN true END in group_by and select), never false, because StatusMap reads any non-nil value as a recorded fact — A false bounced_at would classify every group Failed; the DB-backed core test proves the producer never emits false
- [Phase 182]: 182-01: pinned pane-mark geometry lives in brandbook/status-marks.json (outside pin-owned brandbook/v2); Components.status_mark/1 carries a literal copy and a required-lane test compares the two — brand_pin_test treats brandbook/v2 as owned and the Hex package ships lib, priv/static and docs only, so lib cannot read the repo file
- [Phase 182]: 182-01: BRADM-01 and BRADM-02 stay open in REQUIREMENTS.md after plan 01 (shared-ID gate); summary counts a complained-only row under Awaiting confirmation, not Needs attention — Sibling plans 182-02..05 declare the same requirement IDs; delivery_class returns sent for a complaint with no delivery problem (D-07)
- [Phase 182]: 182-02: suppression-reason parity with the core enum is held by phase182_cause_contract_test, not a compile-time check, because Mailglass.Suppression.Entry is not exported by the core boundary; reject-reason parity stays a compile-time raise — A newer core reason renders an unrecognised-reason sentence instead of crashing; the contract goes red in the required lane when the enums drift.
- [Phase 182]: 182-02: delivery_badge is a thin wrapper over the status_badge mark branch, keyed on an explicit context: :delivery; inbound failed keeps hero-x-circle — An atom-only gate would turn an inbound mailbox failure into a delivery failure mark.
- [Phase 182]: 182-02: a send-time failure reads 'Sending failed before a successful handoff to the provider.'; a provider bounce or rejection with a nil reason reads the fixed fallback; an unloaded or unreadable history shows neither — The fallback would be false when the history was simply not read (Quick view) and not literally true for a send-time failure (R1).
- [Phase 182]: 182-03: a timestamp's copy control is named 'Copy <visible time> (copies the exact UTC value <exact>)' so it contains the visible text (WCAG 2.5.3) and the copied value (Phase 176 P10) — Server and localizer write the same two parts, and the plan's name without the exact value broke P10.
- [Phase 182]: 182-03: the status grid persists 160 rows (last_event_type is NOT NULL); the 10 nil-last-event cells render in memory, 170 in all, computed from the live enums — A nil last_event_type cannot be stored, so the contract renders those rows through the components.
- [Phase 182]: 182-03: the zone comes from display_parts/1 and the date-time span ends in a real space; <time> elements are pinned to Components.timestamp/1 by a source rule — A formatter that loses the zone must show on every screen, Floki drops whitespace-only nodes, and a render scan cannot see an unrendered component.
- [Phase 182]: 182-03: a false lifecycle flag is guarded at the producer, not by the screen scan — The screen renders a false flag consistently as Failed, so only a read-model test sees it; proven by a core mutation (restored).
- [Phase 182]: 182-04: the Activity gloss replaces the old subtitle, and the document title follows the screen (Activity on the list, Admin on the overview) — One line under the h1 keeps the verdict above the fold at 375px; a tab named Admin for every Operator view says nothing.
- [Phase 182]: 182-04: words detectors refuse a match touching a word character or a hyphen; hover and screen-reader text count as words — An Account id such as browser-tenant is adopter data (418 false hits); help sentences are still sentences. A hyphenated word like tenant-scoped would escape, accepted.
- [Phase 182]: 182-04: the Mailer trigger label is the plain name (WCAG 2.5.3), the identity is shown in full beside the tooltip, and the plain name never comes from a nil, blank or nameless value — Production stores the module only (C-9); a name is derived from the stored text on binaries, never an atom.
- [Phase 182]: 182-04: a nil orphan count no longer draws the Tier-1 card (nil > 0 is true in Elixir); the Failed webhook attempts card has the same gate, deferred — A real defect found by planting a nil count; the sibling is out of scope and logged in deferred-items.md.
- [Phase 182]: 182-05: the structural title assertion follows the screen: Activity on the Activity screen, Admin on the Health overview, Inbound on the Inbound list — 182-04 made the document title follow the screen, so one /Admin/ on the Activity screen would fail a correct product; the Admin assertion is mutation-proven (title reverted to Operator turns it red)
- [Phase 182]: 182-05: advisory e2e drift that kept a spec from its word pins was fixed in the spec, not excused as pre-existing — collapsed Technical details (182-02), the second timestamp (182-03) and the Activity gloss were deliberate; every advisory lane the plan ran ended green (operator 135 and 137, demo 111, navigation test 9)
- [Phase 182]: 182-05: lane runs rewrite tracked archived PNGs under .planning/milestones; restore with git checkout -- <paths> and never stage them — structural, phase169-journey and the demo evidence run overwrite v2.9 phase 168, 169 and 172 artifacts; logged in deferred-items.md
- [Phase 182]: 182-06: a schema-invalid judge verdict is discarded and a fresh judge replaces it, never edited; the after-catalog review gate is the one gate rule (unverifiable rejects dropped, a lone reject stands unless a third judge passes, any known-bad pass is red)
- [Phase 182]: 182-06: the after-catalog was judged in three iterations; rubric clarifications for locked decisions (Queued qualifier, event names) were made only with a recapture under a new id and fresh judges
- [Phase 182]: 182-06: after-1a0b741-20261116T004020Z is bound to the current app.css and root layout; a later bundle or layout change must add its superseded.json in the same change
- [Phase 183]: Owner authorized one fresh full favicon catalog capture pass after source-only WebKit diagnosis; no retry if that pass fails (2026-11-16).
- [Phase 183]: Keep ExDoc 0.40.4, Lato, and its native class-driven theme; add only syntax color CSS and a small class-driven logo selector.
- [Phase 183]: Keep the trademark announcement gate independent from package publication readiness; the caution record remains denied for announcement.
- [Phase 183]: Preserve canonical CLAUDE.md and PRODUCT.md for owner review and do not introduce dependencies.
- [Phase 183]: Keep real generated-output checks outside default root discovery and require an explicit output root.
- [Phase 183]: Build each package once in the existing required docs job and reuse outputs for validation.
- [Phase 183]: Preserve the Chromium launch failure as unverified behavior; no download or second attempt.
- [Phase 184]: A fresh plan must verify the pinned candidate commit and expected tree as local Git objects; current checkout HEAD/tree need not equal that historical base.
- [Phase 184]: Phase 184 is stopped and retired without closing a requirement; Plans 184-56 and 182-07 are status superseded. Older Plan 56, D-66 and Cap-and-WIP text in this file is historical. — Owner agreed on 2026-11-25 that the recovery-route loop was spinning its wheels
- [Phase 183]: BRDOC-02 keeps one browser run: a local verify_brand_docs.sh --browser pass on a clean commit; exact-candidate and same-output custody wording is dropped; it is not a CI gate — The browser sentence was added during Phase 184 scoping; one run is cheap and keeps the check
- [Phase 185]: BRADM-01 and BRADM-07 close in Phase 185 (at most 5 plans); the other 11 open requirements close through ordinary commits and CI — Course correction: one operator job end to end, owner reviews running screens
- [Phase 185]: 185-01: the password-reset Flow story reuses the Delivery investigation theme owner, so the pinned Storybook review-JS hash is unchanged
- [Phase 185]: 185-01: no product screen changed; at 375x812 the verdict top measured 585.6px on both histories, so the order checkpoint was not raised

## Quick Tasks Completed

| Date | Task | Outcome |
|------|------|---------|
| 2026-09-16 | [dispose the 14 open dependabot PRs](quick/260916-g7k-dispose-the-14-open-dependabot-prs/SUMMARY.md) | Open PRs 15 → 1. All 13 dependabot PRs were single-lockfile bumps colliding on 3 lockfiles; consolidated into one refresh (#260 → `753a840c`) and closed as superseded. #222 (Hex release proposal) deliberately left open. |
| 2026-09-16 | [scope release-please core exclude-paths](quick/260916-i5g-scope-release-please-core-exclude-paths-/260916-i5g-SUMMARY.md) | Core package was rooted at `.` and claimed `scripts/`, `.github/`, `dev/`, `test/`, `reference/`, `ci/`, `test_js/`, so tooling commits registered as core library features. `exclude-paths` widened 5 → 12 tracked entries (#263 → `ff52bb66`). Empty proposal #222 (2.6.0/2.6.0/2.3.0, zero adopter payload) closed. Same defect class as RELH-01. |
| 2026-09-16 | [add a release-target ledger close-out path](quick/260916-ldh-add-a-close-out-path-so-a-published-rele/260916-ldh-SUMMARY.md) | Nothing in the pipeline ever *wrote* the ledger, so every real release stranded it and failed `release-please` closed (`proposal_identity_mismatch`; the 2.5.0 strand ran ~4 weeks, 0/100 runs green). Added a non-authorizing `close-out` verb to `release_policy.exs` (can only ever emit `status: inactive`, re-validates its own output), an evidence-gated `release_policy_close_out.sh` (live Hex proof, checksums read from the API and re-verified, tag must resolve), and an in-memory self-heal in the capture control reporting `release_target_closed_out`. Publishing stayed `contents: read` — no new permissions. Stacked on #266. |

## Deferred Items

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| deferred_items | Phase 174/deferred-items.md (v2.10): Windows ledger row 48 mismatch | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 176/deferred-items.md (v2.10): old replay copy assertion; later recorded as fixed | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 176/deferred-items.md (v2.10): old browser assertions for replaced layout and replay action | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 176/deferred-items.md (v2.10): later record says earlier browser failures were fixed as spec drift | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 176/deferred-items.md (v2.10): deferred formatting, Credo, and existing axe aria-selected findings | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 177/deferred-items.md (v2.10): pre-existing Deliveries axe cases time out opening replay | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 177/deferred-items.md (v2.10): pre-existing test, formatting, Credo, and browser findings | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 178/deferred-items.md (v2.10): demo lock drift blocks fresh isolated launch | acknowledged | 2026-11-02 | v2.10 |
| deferred_items | Phase 178/deferred-items.md (v2.10): Phase 174 checker expects scenarios added by later phases | acknowledged | 2026-11-02 | v2.10 |
| debug_sessions | delivery-detail-overflow-168 | diagnosed | 2026-10-26 | v2.9 |
| debug_sessions | operator-browser-gate-pr302 | awaiting_human_verify | 2026-10-26 | v2.9 |
| seeds | SEED-261010-gad (operator date range and live filters) | dormant | 2026-10-26 | v2.9 |
| seeds | SEED-261010-hjp (inbound filters auto-apply and live search) | dormant | 2026-10-26 | v2.9 |
| deferred_items | Phase 168/deferred-items.md (v2.9): both entries record resolution in 168-02 | acknowledged | 2026-10-26 | v2.9 |
| deferred_items | Phase 171/deferred-items.md (v2.9): no open items; two assertions updated | acknowledged | 2026-10-26 | v2.9 |
| seeds | SEED-008-delivery-absence-detection | active | 2026-09-19 | v2.8 |
| uat_gaps | Phase 76/76-HUMAN-UAT.md (v1.7) | partial | 2026-09-19 | v2.8 |
| uat_gaps | Phase 22/22-HUMAN-UAT.md (v0.4) | superseded | 2026-09-19 | v2.8 |
| uat_gaps | Phase 16/16-HUMAN-UAT.md (v0.3) | partial | 2026-09-19 | v2.8 |
| verification_gaps | Phase 76/76-VERIFICATION.md (v1.7) | human_needed | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): emitted-body warning | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): migration-module redefinition warnings | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): upgrade migration down-test | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): schema-isolation down-test | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): isolated five-file mailglass-axis artifact | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): RepoTest config-schema-drift record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): SchemaPrefixHardeningTest record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): PersistenceIntegrationTest record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): Igniter Rewrite.Error record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 143/deferred-items.md (v2.2): tenancy app-env leak record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 134/deferred-items.md (v2.0): pre-existing format drift | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 134/deferred-items.md (v2.0): pre-existing Credo warning | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 137/deferred-items.md (v2.0): trust-lane contract record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 137/deferred-items.md (v2.0): reference-baseline lock regeneration | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 118/deferred-items.md (v1.14): preview asset rebuild drift | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 121/deferred-items.md (v1.14): selected_delivery warning | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 122/deferred-items.md (v1.14): Plan 122-01 compile warning | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 122/deferred-items.md (v1.14): Plan 122-03 preview reshoot | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 123/deferred-items.md (v1.14): pre-existing compile warning | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 116/deferred-items.md (v1.13): operator-browser matrix failures | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 44/deferred-items.md (v1.1): package build directories ignored incompletely | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 09/deferred-items.md (v0.2): test-suite failure record | acknowledged | 2026-09-19 | v2.8 |
| deferred_items | Phase 11/deferred-items.md (v0.2): pre-existing Credo findings | acknowledged | 2026-09-19 | v2.8 |
| Scope lock | CI efficiency overhaul (SEED-006) | Deferred outside v2.7 | 2026-08-21 | v2.7 |

## Session Continuity

Last session: 2026-12-02T04:08:00.482Z
Stopped at: Phase 190 complete, ready to plan Phase 191
Resume file: None

Previous stop: Phase 184 recovery loop, stopped by the owner-approved course correction (see .planning/V2.11-BACK-ON-TRACK.md). Older Plan 56, D-66 and Plan50-audit-status text in this file is historical.
Current work: v2.11 re-baselined on 2026-11-25. Phase 184 is stopped and retired. #331 and #335 are merged. 14/27 requirements are complete; the other 13 are sorted in REQUIREMENTS.md.

Next actor: Run /gsd-plan-phase 185. Do not run any Phase 184 route, Plan 184-56, or /gsd-execute-phase 182 or 184.

## Historical operator next steps — superseded 2026-11-02

- Plan 29 fixed the local login redirect probe and passed its offline regression test; the independent review found no blockers.
- The candidate, PR, required checks, and cost disposition remain unchanged from Cycle 04. The prepared Cycle 05 checkpoint requests one local Docker preview plus bounded read-only URL/marker verification; no hosted action is included.
- Cycle 05's only approved invocation stopped before Compose because Git could not create the detached candidate worktree. No candidate record or Docker resources were created; the owner demo was untouched.
- The likely worktree blocker is the delegated executor's read-only `.git` boundary; its scoped staging also failed with `Operation not permitted`. The launcher hid Git stderr, so this remains an inference.
- Plan 30 exposed Git worktree errors and passed its offline test. Cycle 05 remains consumed.
- Cycle 06 is consumed: the candidate failed during startup because its demo lock was stale after the same-day nimble_options 1.2.0 release; candidate-only teardown completed. Do not rerun candidate 8e501960bc975ed44b632ba5c74522e0c5d66f8c. UIQ-08 remains open. Any next preview requires a new exact candidate, current exact-SHA CI evidence, and fresh bounded approval.

### Historical blockers — superseded 2026-11-02

- UIQ-08 remains open. Cycle 04's route failure and Cycle 05's pre-Compose stop are both preserved; neither approval authorizes another launch.
- Cycle 06 preview authority is consumed. Do not rerun the old candidate. Plan 31 local lock repair passed; keep UIQ-08 open. The primary context must commit Plan 31, freeze a new exact-source candidate with current required CI, then obtain fresh bounded approval before any preview operation.
- Cycle 07 stopped on required Support Contract Admin failure for candidate 13451885d680b0f28d80792518dcd1733c8ec0e6 after seven attempt-1 workflows; its dispatch was withheld, cost was not measured, and no preview launched. Plan 33 fixed the local projection-time regression but did not freeze a hosted candidate or renew authority. Plan 34 must first recheck remote/PR/release-ledger identity read-only, then seek fresh separate hosted and conditional-preview approval for Cycle 08. Plans 23–24 remain blocked until matching Cycle 08 hosted/cost proof and its approved preview pass.
- Cycle 08 is stopped on the required Inbound Test failure at architecture_port_test.exs:48: records.ex now uses the shared Mailglass.Clock, but its architecture allowlist admits only Mailglass.Tenancy. Both schema advisory suites failed the same assertion. CI Demo Browser Evidence passed. The candidate is at the remote target and PR head; the PR body still describes Cycle 07 because the approved body edit was withheld at the failure gate. Do not retry Cycle 08. Add the clock to the architecture allowlist, validate locally, then create a new candidate and obtain fresh exact-SHA approval. Cost remains unmeasured; no preview launched; Plans 23–24 and UIQ-06/07/08 remain blocked/open.
- Cycle 09 candidate 5ad5329a6d0f17da0edce3af6b4a987bc3219023 adds the shared clock to the inbound architecture-port allowlist and passed its local checks. Plan 36 used one fast-forward push, one PR body update, and one dispatch; all eight attempt-1 workflows passed. Exact-SHA browser and count evidence passed. The source-bound cost record supports the measured overage only for this preapproved owner-review cycle. PR #317 remains draft and `main` is unchanged. Plan 37 used the separately approved attempt 2; Buildx could not write activity metadata and the preview never became healthy. Candidate teardown and owner-demo comparison passed, and evidence copies are hash-verified. Do not relaunch under Plan 37. UIQ-08 remains open and Plan 24 is blocked; a successor plan should set `BUILDX_CONFIG` under a unique `/private/tmp` directory and verify the `desktop-linux` builder identity before any new launch ([Docker docs](https://docs.docker.com/build/building/variables/#buildx_config)). Cycle 08 remains byte-identical.

## Operator Next Steps — 2026-11-18

- Candidate b5a3c48 was pushed once to `gsd/v2.11-phase182-admin-evidence`; run 44233067082 was its single approved attempt. CI Green, Demo Browser Evidence, Operator Browser Gate, and the core docs output contract failed. The Demo artifact lacks `phase174/cost.json`; there is no formal cost disposition, and runner time exceeded the +10-minute cap by 14.68 minutes. No preview or PR occurred; `origin/main` remains at the approved base.
- **Next actor: owner.** The Phase 182-07 plan excludes implementation changes, and its one-dispatch authority is consumed. Approve a revised scope before local repairs or another candidate. Recommended route: fix deterministic failures, run cheap checks before focused tests, diagnose browser failures without retries, then authorize at most one new exact-SHA dispatch under the existing +5-minute wall / +10-minute added-runner caps with no overage. Preview only if all exact-SHA hosted and cost gates pass. Preserve the favicon capture stop, one-open-PR limit, and all owner WIP.

- The unchanged default root mix test finished with 7 failures out of 2,448; baseline attribution is unknown, and it was not rerun after the owner chose preserve-and-continue. First-failure details are in `183-03-SUMMARY.md`.

### Blockers
None

## Operator Next Steps

- Start the next milestone with /gsd-new-milestone
