# Milestones

## v2.11 Brand v2.0 Adoption (Shipped: 2026-12-02)

**Phases completed:** 6 phases (179, 180, 181, 182, 183, 185), 27 plans executed and complete (Plan 182-07 was superseded and never executed, so it is not counted; 28 plan files exist). Phase 184 was stopped and retired 2026-11-25 and is not counted. GSD's generated figure (7 phases, 81 plans, 90 tasks) counted every Phase 184 recovery plan and was corrected by hand against the audit's phase list. Task counts are not recorded.

**Requirements:** 27/27 complete (audit `passed_with_debt`, 2026-12-02, against `main` at `94b9e057`). Closeout type: override_closeout (open debt below disclosed, not acknowledged through the CLI; Phase 184's verification gap and debug session are retired work, not milestone scope).

**Delivery:** [#331](https://github.com/szTheory/mailglass/pull/331) (`969f0ee0`), [#335](https://github.com/szTheory/mailglass/pull/335) (`224903c0`), [#337](https://github.com/szTheory/mailglass/pull/337) (`2d2ade4c`), [#338](https://github.com/szTheory/mailglass/pull/338) (`94b9e057`). Nothing was published to Hex by this milestone and no `v2.11` tag exists. Release proposal #325 pre-dates #337 and #338.

**Key accomplishments:**
- One tested atom-to-class table (26 atoms, six classes, no catch-all) and one label table that `status_badge` and `outcome_badge` now read from, bound by a source-derived universe test, a three-layer copy contract with a recorded five-step mutation run, and a DB-backed proof that "Not sent" is a pre-send block that persists nothing.
- Brand book v2.0 pinned by full commit and zip sha256 with a four-asset manifest, proven by an offline hermetic tamper suite that names each failure cause, an advisory TLS-verified online check, and a reviewed expected-hash update procedure.
- Honest trademark and name search record (caution, registers not checked) behind a pure fail-closed announcement gate with evidence invariants, a clock-free 30-test suite proven by eight mutations, and a 15-minute owner runbook with checked URLs.
- BRPOL-04 now consistently identifies the owner-approved v2.0.1 archive, with a fresh offline pin/tamper result and unchanged historical records.
- `mix mailglass_admin.assets.build --check` rebuilds the admin bundle with the pinned Tailwind 4.1.12 into a temp file and byte-compares it to the committed `priv/static/app.css`; it is the first step of the required `verify.support_contract.admin` lane, backed by a 26-case mutation-proven contract test, after a one-line `@source not inline("prose")` directive cleared the 2,260-byte drift Phase 179 copy text had introduced.
- `<html>` is now the only element that carries the admin theme attribute: five nested owners (shell, two shell callers, the Preview html/text tab panels, two gallery specimen wrappers) were deleted, the Preview frame toggle became a `color-scheme` + `Canvas` wrapper, and a 23-case required-lane contract test counts the attribute in every dead-render document (1 for light or dark, 0 for system) and statically scans `mailglass_admin/lib` for nested owners and token re-declarations.
- A 37-case Playwright spec now shows in a real browser that `<html>` alone owns the admin theme on five surfaces for every cookie x OS combination (computed tokens and color-scheme on the shell, pane, quick-view dialog, gallery specimen and toast equal `<html>`'s), the Preview frame backdrop paints rgb(255,255,255) or rgb(18,18,18) independent of the admin theme, and every structural, flow, gallery and persona spec that pinned a nested theme attribute was reworked to the root-owner contract; the full operator browser suite is 353 passed with one unrelated axe-cell timeout recorded, not edited.
- An 80-capture "before" catalog (8.88 MB of PNG, aria sidecars, `manifest.json` carrying the source commit and content identities) of every current admin route and overlay on the Northstar, Fjordline and Helios fixtures plus ten delivery cases, produced by a re-runnable driver that refuses a dirty tree and a stale server, and validated in the required lane by a 48-test, mutation-proven manifest test that binds it to the repository through working-tree bytes only.
- Brand v2.0 colours in the admin through a hand-maintained 41-role token map (39 colour + 2 logo roles) proven in all three compiled CSS blocks, plus a dependency-free WCAG 2.2 contrast contract with coverage guards and the three book `never` rules
- Six brand v2 woff2 and three OFL texts enter the admin only through a new idempotent `brand_pin.exs extend` verb, are embedded at compile time behind a closed allow-list, drive Funnel Display / Atkinson Hyperlegible Next / Atkinson Hyperlegible Mono with `font-bold` at 600, and are proven local, listed and pinned by a static required-lane contract
- The four rendered arrows become drawn heroicons or plain words, every rendered middle dot becomes a bullet, one AST scan proves admin lib text stays inside the 170-code-point subset of the six pinned woff2 (bound to their sha256 values), and every opacity-modified colour utility is now a contrast-checked composite or a reasoned exemption
- The admin draws the pinned brand v2 typemark inline so it follows the page theme, ships the pinned logo and favicon byte for byte, fixes the one contrast regression the colour swap caused (daisyUI's 60% label text), proves host email defaults did not move, and regenerates the axe baseline once with no `color-contrast` rule
- Additive core projection (bounced_at, terminal, delivered_at, complained_at, suppressed_at) so a bounce followed by an open is Failed and counted under Needs attention, plus the five brand pane marks pinned from the book zip and rendered by an attribute-only `Components.status_mark/1`.
- Three adopter packages now ship pinned theme-aware README and ExDoc identity, enforce lowercase prose, and verify real package payloads without changing public APIs or email defaults.
- The caution gate remains fail-closed, the v2 design handoff is ready for owner review, and the corrected favicon passes independent three-engine raster validation.
- Three-package ExDoc verification now builds into an owned temporary root and runs behind the existing required Docs Warnings as Errors check.
- A typo bounce now reads Failed with its recorded cause in a new Storybook Flow and in the mounted admin in a real browser (light, dark, 375px), and no retained delivery story reads as undetermined.

**Known gaps and debt carried forward** (full list: `.planning/milestones/v2.11-MILESTONE-AUDIT.md`):
- Password-reset dark and 375 px browser checks run only in the advisory Operator Browser Gate; moving them to a merge-blocking lane is the owner-chosen follow-up (Phase 185 deferred item 8).
- Flaky Storybook theme test in Demo Browser Evidence (item 7); Full detail heading order (item 6); owner-review findings no comment asked to change (item 5); local-only issues (items 1 to 4).
- Favicon in real Safari tab chrome unobserved; live hex.pm/HexDocs rendering of an unpublished candidate unobserved.
- Trademark: announcement and any TM symbol stay blocked until the owner records the USPTO/TMview/WIPO register pass (record expires 2027-05-12). The social-preview upload is an owner action (`SOCIAL-UPLOAD-CHECKLIST.md`).
- Phase 184 retired: its receipts, `.git/info/exclude` entries and modified tracked files are uncommitted owner state; its tracked files moved to `milestones/v2.11-phases/184-close-admin-and-docs-browser-evidence-gaps/` on 2026-12-05 (`git mv`, history preserved), so `.planning/phases/` is empty.
- Pre-close `audit-open` listed 11 open items (1 debug session, 1 verification gap and 8 deferred items from Phases 184 and 185, 1 seed). None was acknowledged through the CLI, so they will resurface at the next close.
- **Disposition of those open items (recorded 2026-12-05; a written decision, not a CLI acknowledgement, so `audit-open` will still list the ones marked carried):**
  - Phase 184 verification gap (`184-VERIFICATION.md`, `gaps_found`) and the Phase 184 debug session: **retired**. Phase 184 closed no requirement and no 184 route will be resumed.
  - Phase 185 deferred items 1 to 4 (zoom-preview teardown hang, Storybook "System" theme on a dark OS, one flaky focus check, one demo evidence start failure): **no work**. Each is a local or one-off flake with no failing contract behind it.
  - Phase 185 deferred items 5 to 8 (owner-review findings no comment asked to change, Full detail heading order, flaky Storybook theme test, moving the password-reset dark and 375 px checks into a merge-blocking lane): **carried into the next milestone** (see ROADMAP "Carried into the next milestone").
  - Seed `SEED-261125-3n1` (agent-facing CLI and authenticated API): **dormant candidate**; plant it again only with an owner-approved scope.

---

## v2.10 UI Repairs & Faithful Storybook (Shipped: 2026-11-02)

**Phases completed:** 5 phases, 76 plans, 117 tasks

**Key accomplishments:**
- Delivery and Inbound investigation/recovery now preserve exact targets, Account authorization, truthful outcomes, and useful retained evidence.
- Direct filters, ordinary Inbound contact evidence, readable Health, and coherent Account navigation now behave consistently across connected routes.
- Preview authoring is clearer, and Storybook uses production components and shared hooks with retained accessibility and fidelity scenarios.
- Exact-candidate hosted checks, cost receipts, and independent verification make the final review evidence reproducible.

**Audit:** `tech_debt`, no blockers; 31/31 requirements, 5/5 phases, 15/15 integration paths, and 7/7 end-to-end flows passed. All five phases are Nyquist-compliant ([audit](milestones/v2.10-MILESTONE-AUDIT.md)).

**Closeout type:** `override_closeout`.

**Known verification overrides:** 9 newly acknowledged, 34 carried forward from prior closes (see `STATE.md` Deferred Items).

### Known Gaps / Tech Debt

- Phase 176 retains review findings on Storybook theme wiring, browser timing reliability, payload-size wording, address parsing/spoof cues, filter synchronization, and stale-state details, plus deferred focus, zoom, accessibility, and copy polish.
- The demo grants logged-in operators `support_lead` and does not model per-user Account membership denial; connected tests cover the host authorization seam and changed-Account deny-before-read behavior.
- Phase 178's fake-Docker wrapper test does not independently prove embedded startup or volume ownership; retained cold/warm runtime and exact-candidate evidence cover the runtime path.
- Cycle 09 runner-minute use exceeded budget by 8.43 minutes on the PR run and 6.5 minutes on dispatch. This one-cycle disposition does not change the standing budget; details are in `RETROSPECTIVE.md`.

---

## v2.9 Operator, Preview & Email UI Refinement (Shipped: 2026-10-26)

**Phases completed:** 7 phases, 43 plans, 82 tasks

**Key accomplishments:**
- Shared operator workspace (168): Account context with URL-scoped switching, a named appearance picker shared with Preview, the approved 4px spacing grid, and readable Health/Deliveries at narrow, desktop and 200% zoom.
- Outbound investigation and recovery (169): exact Delivery history, one current suppression match, latest-event status badges, responsive Quick view and exact-target replay that keeps list context.
- Inbound investigation and recovery (170): tenant-scoped replay eligibility with exact-target revalidation ahead of host authorization, on the same Quick view / Full detail pattern.
- Developer Preview (171): full Mailable + scenario identity on mobile, type-preserving scalar edits, clear stale-output state, keyboard-operable tabs for all four output representations, and preview width/backdrop independent of Admin appearance.
- Recipient output (172): public HEEx email components with an AtlasDesk invoice example, readable plaintext generation, and truthful unsubscribe GET pages with the POST protocol unchanged.
- Delivery evidence (173, 173.1): fail-closed browser capture checkpoint and owner-accepted candidate 4ed3ada1 (CI 34/0); demo outbound replay now succeeds end to end, with a required-lane auth-actions contract test.

**Audit:** tech_debt, no blockers. 28/28 requirements, 7/7 phases, integration 11/14, flows 6/7 ([milestones/v2.9-MILESTONE-AUDIT.md](milestones/v2.9-MILESTONE-AUDIT.md)).

**Closeout:** override_closeout. All 7 VERIFICATION.md reports are `passed` (173 by 3 owner overrides), but the readiness projection marks them `stale` because later phases and PR #307 touched covered files; the milestone audit re-derived every verdict at 44219dfe.
Known verification overrides: 6 newly acknowledged, 28 carried forward from a prior close (see STATE.md Deferred Items)

### Known Gaps / Tech Debt
- F7: the demo does not mount `mailglass_router_routes`, so email unsubscribe link to page is not exercised end to end in the demo (library covered by core tests).
- Inbound Quick view, replay modal and filters are parallel copies of the Operator components (UXF-07).
- Admin Gallery/Storybook omits several v2.9 components (UIQ-01); feeds SEED-009 fractal storybook.
- Dead LiveView handlers `close_detail`, `nav_record`, `toggle_theme` in operator_live.ex and inbound_live.ex; theme-preservation doc drift in operator/shell.ex.
- 173.1 review IN-01 / IN-02 open.

---

## v2.8 Truthful Repo (Shipped: 2026-09-19)

**Phases completed:** 2 phases, 10 plans, 26 tasks

**Closeout type:** `override_closeout`.

**Known verification overrides:** 28 newly acknowledged, 0 carried forward. These are legacy records
from archived milestones, retained as deferred-item disclosures in `STATE.md`; v2.8 itself has no
requirement, integration, or flow gap. The v2.8 audit's remaining items are monitoring/tech debt:
natural CI cache restoration, external three-push observation, and one out-of-scope stale comment.

**Key accomplishments:**

- Widened `verify.support_contract.admin` from a 9-file allow-list to a directory-scoped run (325 newly-executed tests, 0 failures) and gave `mailglass_admin` a measured ExCoveralls coverage floor demonstrated to fire on regression.
- Turned the required `core_deterministic_suite` lane's anti-vacuity suite floor from advisory to enforced by setting `MAILGLASS_SUITE_FLOOR: "1"` in `ci.yml`, and added a mirrored occurrence-count drift guard so the env line can't be silently deleted.
- Rewrote both cowlib advisory entries from a stale "not yet fixed" framing to a permanent-refusal framing with a 6-month `recheck_by` extension, defusing the 2026-10-26 Hex Audit calendar time bomb truthfully — no upgrade exists and no date-override escape hatch was added.
- Deleted the release-please early return so the already-tagged-SHA push skip is reachable again, and wrapped both proposal-path `gh api` calls plus the action step in a bounded 60/120/240s classify-and-retry loop — but the acceptance criteria for both requirements are inherently post-merge and remain explicitly pending, not verified, at the close of this plan.
- An isolated CI build now proves the demo app's Hex pins resolve and compile (after refreshing the frozen 2.0.0 lock to the current 2.6.0/2.6.0/2.3.0 line, which the tracked lock could not previously compile against), and `docs/ci-cache-isolation.md` demonstrates by construction that trust-lane cache cross-contamination is structurally impossible — with real CI-observed evidence still pending a post-push run.
- post-publish-smoke gains a ledger-status-peeked baseline resolution path so its daily cron can pass between releases, and repo-hygiene's cannot-check now exits a distinct nonzero code from blocked with a PR predicate that only fires on stale age or a failing required check.
- Corrected three false release-mechanics claims in MAINTAINING.md/CONTRIBUTING.md (stale exclude-paths count, "hands-free" publish fan-out, mandatory fix(inbound): floor bump) and added the never-before-written Release Close-Out runbook — every correction pinned by a new ExUnit assertion in `test/mailglass/docs_contract_test.exs`, with two of the three pins proven to fail against a live mutation (config-array widening, script rename) rather than assumed to work.
- Corrected CLAUDE.md's two false release-mechanics claims (a stale `==` sibling-pin instruction contradicting the file's own line 24, and an auto-merge claim the workflow no longer honors) and made the already-shipped `guides/upgrading-to-v2_0.md` discoverable from README.md plus honestly labeled in CHANGELOG.md — all four corrections pinned by new ExUnit assertions, two proven against live mutations.
- Brought `guides/migration-from-swoosh.md`'s sibling-version pin under the release-time sed resync so it can never drift from a hand-maintained test literal again (the Phase 125 pin-drift shape), corrected a false "exact pin" claim in the compatibility guide, rejected the dead `css_inliner: :none` validation surface at the schema level, and corrected two code-adjacent docs (`outbound.ex`'s moduledoc, `api_stability.md`'s injected-forms list) to match what the code actually does — every correction pinned against source, not proofread.

---

## v2.7 Repository Stewardship & Operational Hygiene (Shipped: 2026-09-15)

**Delivered:** A clean, quiet, trustworthy maintenance posture — every workspace and Git object accounted for, every release and hygiene control emitting truthful pass/blocked/cannot-check/pending evidence, and repository truth derived from exact immutable Git authority. No product expansion, no speculative refactoring, no ceremonial release.

**Phases completed:** 5 phases, 75 plans, 92 tasks

**Stats:** 288 files changed; 52,699 insertions / 1,739 deletions; 321 commits over a 26-day window (2026-08-21 → 2026-09-15).

**Git range:** `06ac996c` → `532301a3`

**Archives:** `milestones/v2.7-ROADMAP.md`, `milestones/v2.7-REQUIREMENTS.md`, `milestones/v2.7-MILESTONE-AUDIT.md`, `milestones/v2.7-phases/`

**Release:** none — repo-artifact milestone. Package versions unchanged at `mailglass` 2.5.0 / `mailglass_admin` 2.5.0 / `mailglass_inbound` 2.2.0. No tag was created: the milestone-close section manifest excludes `git-tag` by design (165-FINALIZATION.md §2).

**Key accomplishments:**

- Every one of 1,849 non-sentinel workspace and Git-object identities now carries content/reachability evidence, exactly one safe disposition, and a verified recovery anchor — closing on an explained canonical `main`, a zero-action cleanup queue, and no consumed original evidence.
- Release-please, post-publish recovery, and repository hygiene each serialize a single truthful `pass` / `blocked` / `cannot-check` / `pending` artifact before their failure boundary, so malformed or absent upstream output becomes inspectable evidence instead of an escaped exception — with no expansion of release authority anywhere.
- Protected exact-digest releases now require a freshly queried GitHub repository-admin dispatcher before any privileged PAT-backed validation, merge, release, or sync checkout, and find scheduled CI by the detached checkout's immutable SHA.
- The historical SQLSTATE 57014 was recovered but did not recur across three exact-SHA attempts or the complete current suite, so Phase 163 preserved the 1,000-run invariants and installed sanitized failure-only recurrence evidence rather than speculating a repair; five exact browser test owners were bounded title-locally without weakening global policy or coverage.
- Repository truth now accepts tracked claims only through one exact NUL-delimited stage-0 Git-index identity, rejecting unresolved merge stages, symlinks, and non-regular objects at the production seam with bounded public diagnostics.
- Finalization authority is an externally installed, human-approved mode-0500 command with authenticated provenance, exercised rollback, a physically authenticated BEAM runtime, and separate hermetic repository and controlled-host CI lanes — and Phase 165 reordered the lifecycle so the milestone archive precedes terminal capture, binding terminal proof to protected exact-SHA evidence through a fail-closed runbook.

**Closeout type:** `override_closeout`.

**Known verification overrides:** 0 newly acknowledged, 0 carried forward. The pre-close artifact audit reported 27 open items (23 deferred items, 3 UAT gaps, 1 verification gap); every one belongs to an already-archived milestone (v0.2, v1.1, v1.13, v1.14, v2.0, v2.2) and none to Phases 161–165. They were deliberately **not** acknowledged into v2.7 — suppressing them here would attribute archived-milestone debt to this milestone, the same truthful-attribution reason v2.7 excluded legacy quick tasks. They remain open against their own milestones.

**Known gaps:**

- Requirements: none. All 16 v2.7 requirements (WSPC-01..04, AUTO-01..05, DTRM-01..04, TRTH-01..03) are satisfied 16/16 under three-source cross-reference; the canonical audit reports phases 5/5, integration 16/16, flows 5/5, Nyquist compliant across all five phases.
- `init.manager` projected Phases 161 and 165 as `verification_status: stale`, so a strict `verified_closeout` was unavailable. Both VERIFICATION.md records are `status: passed` (161: 21/21, 165: 5/5). The staleness is a timestamp heuristic firing on the completion-metadata commits the runbook itself mandates — the only files post-dating 165's verification are `.planning/ROADMAP.md`, `.planning/STATE.md`, `.planning/PROJECT.md`, and `.planning/state.json`; both source commits predate it. Accepted as an override, not an unverified phase.
- Phase 165 accepted five code-review findings (CR-01, CR-02, CR-03, WR-01, WR-02) as known risk after three escalating review passes; each was fixed in iteration 2 and flagged "requires human verification" for lifecycle-acceptance, terminal-pass, installation-transition, cleanup-state, and one-shot-receipt semantics.
- Repository hygiene remains policy-blocked by 14 open PRs — accepted operational debt recorded in ROADMAP scope, STATE Lifecycle Authority, and PROJECT policy. Not a release authorization.
- SEED-006 (CI efficiency overhaul) deferred outside v2.7 on 2026-08-21 as a pull-gated backlog seed. Legacy quick tasks excluded from v2.7 because they cannot be truthfully attributed to it.
- `verify.artifacts` reported two literal-pattern false negatives in Phase 162 (Plan 09 `checkout --detach` spelling, Plan 10 "post-merge" prose); confirmed pattern artifacts, not stubs.

**Post-archive outcome:** the archive was integrated to protected `main` as
`79247dafbb3b2d3a56114127e1e96e62cbcf33db` (PR #257) with the required attempt-1 push CI green
(`CI` / `push` / `main` / exact SHA / attempt 1 / success). **v2.7 closes archived without terminal
proof.** `165-FINALIZATION.md` §6-7 additionally require all three registered scheduled controls to
report `completed/success` at that SHA; all three fail closed by design on the 14 open PRs this
milestone accepted as permanent debt (`repo-hygiene`: "14 open PR(s) require disposition";
`post-publish-smoke`: `scheduled_target_not_published` for the authorized-but-unpublished PR #222;
`release-please`: `proposal_identity_mismatch` on that same proposal). Every remedy — closing those
PRs, publishing a release, or relaxing the controls' fail-closed semantics — is on the runbook's own
Forbidden Operations list, so §6-7 are not achievable under current policy and are not pending work.
The terminal report was always ignored-only evidence, never the milestone deliverable.

---

## v2.6 Engineering Quality Ratchet (Shipped: 2026-08-21)

**Delivered:** A truthful, bounded, cycle-free package family whose migration, merge, release, and exact-Hex adopter paths are all executable and fail closed.

**Phases completed:** 6 phases, 41 plans, 21 tasks

**Stats:** 397 files changed; 35,481 insertions / 3,760 deletions; six-day implementation, release, and closeout window.

**Git range:** `7f728d38` → `f1387192`

**Archives:** `milestones/v2.6-ROADMAP.md`, `milestones/v2.6-REQUIREMENTS.md`, `milestones/v2.6-MILESTONE-AUDIT.md`, `milestones/v2.6-phases/`

**Release:** `mailglass` 2.5.0 / `mailglass_admin` 2.5.0 / `mailglass_inbound` 2.2.0; protected publication and exact-Hex adoption passed from immutable tag SHA `0f0b0686`.

**Key accomplishments:**

- Real core/inbound migration wrappers now support explicit Repos, safe initial/live/offline upgrades, byte-exact legacy repair, and both shared-schema rollback orders.
- Outbound and inbound execution is atomic, privacy-safe, replayable, and structurally bounded across concurrency, caches, retrieval, retries, retention, and database work.
- Runtime/configuration ownership and sibling integration ports are explicit and cycle-free while stable v2 façades remain compatible.
- One deterministic local `mix ci` command matches the protected merge surface and fails closed on missing, skipped, stale, or malformed required evidence.
- A production-shaped generated host certifies install, upgrade, delivery, rollback, and rerun behavior against repository packages and exact Hex artifacts.
- The protected pipeline published the additive three-package family and independently verified its immutable smoke-artifact evidence.

---

## v2.5 B2C Alpha Adoption Certification (Completed: 2026-08-04)

**Delivered:** Fresh certification that the public `mailglass` 2.4.1, `mailglass_admin` 2.4.1, and
`mailglass_inbound` 2.1.2 package family is ready for first-adopter integration at the library boundary.

**Phases completed:** 1 phase, 1 certification run

**Result:** Local package-shaped and exact-Hex generated-host journeys each passed all eight stages;
core/provider/docs/schema/optional-runtime contracts and the 101-test safety-only admin suite passed.
No source defect or package release was needed. Adopter-owned DNS, provider, auth, preference, alerting,
and deployment gates remain mandatory before live traffic.

**Audit:** `milestones/v2.5-MILESTONE-AUDIT.md`

---

## v2.4 Outbound First-Adopter Correctness (Shipped: 2026-08-04)

**Delivered:** A correct, private, durable single-recipient outbound path with atomic one-click suppression and production-shaped exact-Hex release proof.

**Phases completed:** 5 phases, 32 plans, 32 tasks

**Stats:** 231 files changed; 25,267 insertions / 1,094 deletions; 52,123 lines across current Elixir library source; two-day implementation and release window.

**Git range:** `0177a5cf` → `82493d63`

**Archives:** `milestones/v2.4-ROADMAP.md`, `milestones/v2.4-REQUIREMENTS.md`, `milestones/v2.4-MILESTONE-AUDIT.md`, `milestones/v2.4-phases/`

**Release:** `mailglass` 2.4.1 / `mailglass_admin` 2.4.1 / `mailglass_inbound` 2.1.2; immutable candidate `587c9d1a`; protected publish and exact-Hex post-publish journeys passed.

**Key accomplishments:**

- Resolver-aware outbound preflight normalizes unstamped SingleTenant messages to `"default"` while keeping every custom tenancy context fail-closed before outbound effects.
- Shared outbound preflight now accepts exactly one untouched native envelope recipient and rejects invalid recipient/body shapes with bounded errors before any outbound side effect.
- Renderer-owned body precedence now preserves authored plaintext, supports text-only messages, and applies validated plaintext/CSS switches identically in direct, sync, async, and preview consumers.
- Public adopter documentation now describes the tested default-tenant, one-recipient first-send and shared-renderer contract while fencing durable-envelope and dispatch behavior to later phases.
- A versioned, integrity-checked private outbound envelope now persists before the canonical Oban job, backed by prefix-qualified V06 payload storage.
- Single and batch Oban sends now commit a private immutable payload, public delivery and event facts, and the canonical queued job as one prefix-aware transaction.
- Durable worker jobs now recover immutable tenant-scoped Payloads first, while explicit Oban enqueue fails closed unless its canonical queue is configured.
- A callable durable-deployment preflight now rejects non-durable Task.Supervisor, requires the canonical Oban queue, and leaves normal development/test boot unchanged.
- Durable Oban, explicit non-durable TaskSupervisor, canonical queue, and private transport-state claims now agree across all active outbound source and adopter seams.
- Lossless, bounded V1 durable envelope codec with immutable attachment bytes and persisted adapter-route dispatch.
- Dedicated Postgres catalog proof now verifies V06 payload DDL remains prefix-bound, preserves legacy metadata without backfill, and rolls back/re-applies exactly.
- A real disabled-mode Oban job now proves retries send the private V1 payload and its original route after mutable rendering and tenancy state change.
- A direct production-graph Elixir runtime now proves selected-Oban `deliver_later/2` fails closed with a typed result and no durable, queue, provider, or Task fallback effects.
- Sync and real queued Oban delivery now send the same envelope-normalized provider input through one canonical adapter handoff.
- Closed, conservative outbound outcome classification that preserves Swoosh compatibility while excluding raw provider material from safe projections.
- Prefix-safe V07 payload lifecycle schema with explicit tombstone states and lossless-only downgrade protection.
- Durable outbound dispatch now claims private payloads before external I/O, atomically tombstones accepted payloads, and maps closed outcome classes to safe worker behavior.
- Finite payload retention and fail-closed recovery semantics with deterministic, explicit-tenant tombstone pruning.
- Tenant-explicit bounded payload pruning works manually everywhere and through an honest optional Oban maintenance worker.
- Executable adopter guidance now states Mailglass's at-least-once provider boundary, reconciliation-first uncertainty policy, and finite private-payload lifecycle.
- Payload-first durable dispatch now terminalizes every no-Payload row as `legacy_payload_missing`, with preserved public provenance and no metadata-to-adapter reconstruction.
- One-click POSTs now atomically converge a delivery-keyed unsubscribe event with an immutable, stream-scoped suppression while preserving exact privacy no-ops.
- One-click unsubscribe now emits bounded lifecycle and broadcast effects only after a newly created convergence commits, while real concurrent replays and send preflight stay tenant- and stream-isolated.
- Executable public guidance now locks atomic canonical event plus stream suppression convergence, byte-empty outcomes, and compatible best-effort lifecycle effects.
- Per-package reachable-tag release selection and a credential-free prepublish gate now bind every publish attempt to an auditable candidate.
- The ledger-approved candidate shipped through GitHub's protected environment, and the exact public packages passed generated-host, trust, docs, and retirement checks.

---

## v2.3 B2C First-Adopter Readiness (Shipped: 2026-08-02)

**Delivered:** An opinionated and observable B2C first-adopter path, published as core/admin 2.4.0 with inbound 2.1.1 proven compatible and intentionally unchanged.

**Phases completed:** 4 phases, 8 plans, 18 tasks

**Stats:** 203 files changed; 9,916 insertions / 988 deletions; 49,643 lines across current Elixir library source; one-day ship and verification window.

**Git range:** `53211e8b` → `d5ab78ab`

**Archives:** `milestones/v2.3-ROADMAP.md`, `milestones/v2.3-REQUIREMENTS.md`, `milestones/v2.3-MILESTONE-AUDIT.md`, `milestones/v2.3-phases/`

**Key accomplishments:**

- Published and package-tested the decisive B2C stream, suppression, single-tenant, pacing, tracking, and sibling-ownership guide.
- Added a stable post-commit provider-feedback event with `%{count: 1}`, PII-free metadata, and replay convergence.
- Made tenant-scoped outbound operator state refresh live without reloads or URL-state loss, with explicit foreign-tenant rejection.
- Published `mailglass` and `mailglass_admin` 2.4.0 through protected automation while leaving `mailglass_inbound` at 2.1.1.
- Passed a clean public-Hex consumer install, boot, HTTP 200 check, and five-stage trust journey for 2.4.0/2.4.0/2.1.1.

---

## v2.2 CI Signal Integrity & Supply-Chain Hygiene (Shipped: 2026-07-31)

**Delivered:** Trustworthy CI and release signals: classified lanes, fail-closed dependency audits, a repaired and release-gating core suite, and honest drift/recovery automation.

**Phases completed:** 4 phases, 30 plans, 63 tasks

**Stats:** 84 commits over 4 calendar days; 213 files changed; 43,287 insertions / 1,072 deletions in the milestone range; 93,998 lines across current Elixir source and tests.

**Git range:** `dd761f83` → `ba0f4b28`

**Archives:** `milestones/v2.2-ROADMAP.md`, `milestones/v2.2-REQUIREMENTS.md`, `milestones/v2.2-MILESTONE-AUDIT.md`, `milestones/v2.2-phases/`

**Key accomplishments:**

- Wired the first `ci.yml` lane that can observe registry drift at all: a new `Mailglass.CIYaml` parser module, a `lane_classification_drift_test.exs` meta-test proven both to detect real drift and to fail loud on injected drift, and a `verify.ci_lane_contract` alias invoked from a real `mix_task_tests` CI step — so `publish-hex.yml`'s `REQUIRED_LANES` diverging from `Mailglass.CILanes.required_lanes/0` now blocks a Hex publish.
- Wrote the standalone, milestone-independent `.planning/TOOLING-DEFECTS.md` recording the `phases.clear` archive-omission defect (TOOL-01) with its refuted-mitigation evidence, amended `TRUTH-09`'s text in `.planning/REQUIREMENTS.md` to the three-bucket classification model this phase ships, and corrected `CONTRIBUTING.md`'s five-wrong-context branch-protection claim to the true two contexts — closing HIST-01 and reconciling two of the phase's five disagreeing registries with zero CI or code changes.
- Renamed nothing, split one job in two: `credo_strict` keeps its display name and now runs only Credo, while the new BEAM-free `conformance_gates` job carries the three design-system shell gates, so a failed CI run's job list names what actually failed.
- `Mailglass.CILanes` gains a four-bucket classification axis (required/advisory-classified/publish-gating/structural, 24 lanes total) orthogonal to its existing parity axis, and `gate-ci-green` reads it through one `classify/1` instead of a naming-convention regex — bound together by four set-equality meta-tests with a demonstrated fail-loud property.
- Nine new assertions on `test/scripts/lane_classification_drift_test.exs` (7 → 16 tests) make "no `ci.yml` job sits unclassified" a build-breaking fact: a set-equality drift assertion, exact-count anti-vacuity guards, a posture guard on `publish-hex.yml`'s required-lane loop, a negative control, and five hazard-specific guards (prefix non-collision, exactly-one-bucket under a `classify/1`-mirroring helper, matrix-lane required-array exclusion, byte-exact charset, and drift/2 order-independence) — three of them demonstrated to fail on injected real-file mutations, then reverted.
- Rewrote `MAINTAINING.md` § "Required Checks" into one 24-row job-classification/disposition table bound to `Mailglass.CILanes` by a markdown-table parser, then closed Phase 141 with a live GitHub verification run (24/24 jobs, correct classification, correct branch protection, correct archive counts).
- `Mailglass.SupplyChain.AcceptedAdvisories` is now the ONE source both `mix mailglass.publish.check` and `mix mailglass.audit --kind hex|deps` (new, CI-wired) read, with alias-aware suppression and D-10's expired/unused staleness checks — `hex_audit` and `deps_audit_advisory` in `ci.yml` both call the new task instead of bare `mix hex.audit`/`mix deps.audit`.
- All 13 named dependabot PRs individually dispositioned via serial `gh pr update-branch` + poll-to-green (12 merged, 1 closed with a recorded lockfile-conflict reason), live-verified zero indeterminate auto-merge-armed dependabot PRs remain, and maintainer PR #132 confirmed out of VULN-02 scope.
- Recorded live-CI evidence that `Hex Audit` is green because the shared allowlist suppressed two genuinely-detected cowlib advisories, plus a local negative-control proof that the allowlist fails closed — satisfying D-14's blocking gate in front of 142-04's merge-gating promotion.
- Hex Audit and Deps Audit (renamed from "Deps Audit Advisory") promoted from publish-gating/advisory to merge-gating in one atomic commit — nine D-05 edit sites across ci.yml, ci_lanes.ex, publish-hex.yml, MAINTAINING.md, and two drift meta-tests, with continue-on-error deleted so the promotion actually blocks PR merges.
- Added `## Dependency Advisory Triage` to MAINTAINING.md — names szTheory as the reader of raw `mix hex.audit`/`mix deps.audit` output across all three Mix projects, on a weekly-plus-red-signal cadence, with severity-tiered response windows (14/30 days, no forced LOW deadline) that mirror the existing Security Response SLA's honesty, and states plainly that Dependabot cannot auto-file a Hex transitive-dependency fix requiring a parent-package bump — the `hpax` precedent this milestone closes.
- A GenServer ExUnit formatter that inventories all three Ecto Sandbox leak classes (pool-mode, schema-config drift, baseline-table teardown) at every `async: false` module boundary via genuinely read-only probes — built as a tracer slice, then corrected mid-review when a coordinator checkpoint proved the first probe implementation was itself a silent auto-heal.
- Added `required_only`/`deadline_minutes` to `gate-self-test.yml` and a named `never-appeared` outcome, then dispatched it for real: `CI Green` reported `success` on an injected failing test because none of its seven `needs` jobs runs the root test suite — confirmed live, not just by static read, and corrected from the probe's own misleading "does not enforce halt-on-failure" framing to the precise "structurally blind to test regressions" mechanism.
- HARNESS-01's evidence artifact — a written mechanism account citing the already-confirmed CI causal chain (run 30464215272/job 90617762038) and independently reproducing it locally in `mailer_case.ex`'s leak window, backed by two committed pre-fix ledgers that both recorded zero boundary-probe violations despite genuine live Class A/B/C failures — a direct confirmation, not a contradiction, of the boundary-only blind spot 143-01 flagged in advance.
- `Mailglass.TestSupport.SandboxOwnership.checkout!/1` makes the confirmed acquire/raise/lost-release ordering bug structurally impossible to re-type, backed by a deterministic mechanism-level regression test that pins all four causal-chain branches and four helper-contract behaviors against the real `Mailglass.TestRepo` pool — plus a genuine, empirically-reproduced Rule 1 fix to a benign async settle-delay in the new `assert_manual!/3` discovered while writing that test.
- The two confirmed Class C leak windows (mailer_case.ex, webhook_idempotency_convergence_test.exs) are closed by construction via `SandboxOwnership.checkout!/1`, the bare `schema_axis_boot_order_test.exs` checkout is migrated rather than allowlisted, and all four discarded `:already_shared` no-op mode calls are deleted with their comments corrected — plus a genuine Rule 1 fix widening the release-verification settle window for a heavy-churn caller the migration itself surfaced.
- All nine `:auto`-mode files (three property tests, four schema-isolation/divergence files, and the two D-12-designated non-trivial-teardown migration files) now acquire and release pool-wide `:auto` mode exclusively through `SandboxOwnership.unsandboxed_module/1`, with the reverse-`on_exit`-ordering guarantee empirically confirmed rather than assumed, and every pre-existing schema-restoration failure encountered along the way traced back to the parent commit before being left untouched for plan 143-07.
- Class B closed via a restore-first `with_schema!/2` seam (used by 4 files, including a live drift source discovered mid-plan in `repo_test.exs`); Class A closed via unconditional, verified baseline restoration; both `--warnings-as-errors` blockers and the "down reverses the move" root cause fixed; post-fix full-suite runs on both schema axes report zero violations across all four tracked leak classes with more tests executing than the pre-fix baseline, not fewer.
- `Mailglass.Credo.NoRawSandboxOwnership` forbids raw `Ecto.Adapters.SQL.Sandbox` ownership calls under `test/` outside the sanctioned door, proven reachable before it was trusted, proven to actually fire against a real positive/negative fixture corpus, and proven against the whole tree — closing the prevention half of HARNESS-01's two-layer recurrence guard by migrating the three remaining raw call sites rather than allowlisting them.
- Built `Mailglass.TestSupport.SuiteFloor` (counts + exclusion-allowlist + signature-tally policy, read exclusively from `ExUnit.after_suite/1`) and `SuiteTruthFormatter.signature/1` (the closed-atom-set, structural-only failure classifier with its mandatory `:already_shared` laundering-guard pair), then caught and fixed two real bugs live — a false-positive allowlist direction and an architecturally-dead cross-process read — before either shipped, backed by 23 negative controls that drive the same pure functions the real path calls.
- The numbers stopped being placeholders. Per-schema executed floors of 1576 (public) and 1575 (mailglass) and a skipped ceiling of 7 are pinned from the two green Elixir 1.18.4 / OTP 27 legs of Advisory Matrix run `30568802513`, enforcement is live on both full-suite steps, and a suite that loses one test file now exits non-zero while ExUnit still reports `0 failures`.
- `advisory-matrix.yml`'s two Core Full Suite jobs no longer share a name. `Mailglass.CIYaml.expanded_matrix_job_names/1` reads the seven runtime lane names GitHub actually reports, a third disjoint registry axis records what each one blocks, `MAINTAINING.md` documents them under its own heading, and eleven drift assertions bind all three — every one of them shown to fail by reintroducing the defect it targets.
- None, and none was required.
- Task 3.
- Two independent leaks share one idiom.
- Decision: fix the test, not the production code.
- The directed diagnosis is refuted.
- The last red lane's failure was a clock disagreement, not an ownership leak: `@moduletag timeout: :infinity` lifted ExUnit's clock and left db_connection's 120s `:ownership_timeout` in place, and pool-wide `:auto` offers no per-module lever to raise it. The property now takes a shared, non-transactional checkout with its own ten-minute bound — full 1000 runs intact — and the gating 1.18.4/OTP 27 toolchain is now runnable locally, which is how every number in this summary was measured.
- Shared shell outcome handling makes both branch-protection workflows fail honestly and proves their real verify/reassert path hermetically.
- Repo hygiene now reports only canonical `DRIFT:` output as branch-protection drift and treats missing tooling, credentials, and inaccessible verification as non-successful cannot-check outcomes.
- The real admin conformance executable now expands finite computed Heroicon names, rejects unresolved dynamic expressions, and proves both outcomes in self-cleaning isolated fixtures.
- Linked publish and smoke workflows now share one static non-cancelling lock, with executable proof that all three Hex packages retain successful no-op retries.
- The existing minute-17 recovery path is now mechanically pinned and documented with its bounded delay, idempotent branches, and safe manual fallbacks.

---

## v2.1 Postgres + Admin URL Hardening (Shipped: 2026-07-08)

**Delivered:** Focused schema-prefix no-search-path hardening plus admin asset hard-refresh/deep-link proof, with no product expansion.

**Phases completed:** 3 phases, 9 plans, 18 tasks

**Known deferred items at close:** 1 (see `STATE.md` Deferred Items)

**Key accomplishments:**

- Webhook replay and unsubscribe replay now prove configured-schema behavior under hostile search_path and use explicit raw callback prefix opts.
- Inbound replay raw-repo extension points now preserve facade defaults and pass explicit schema prefix opts when a raw repo is supplied.
- Fake adapter and webhook reconciler projection writes now pass explicit schema prefix opts, with a registered Credo guard blocking raw repo recurrence.
- `mix verify.schema_prefix` now runs the fail-closed schema-prefix proof, while the dual-schema advisory matrix is documented as broad canary coverage.
- Mount-rooted admin stylesheet href proof across preview, gallery, operator, inbound, query, render-error, and alternate macro-mounted first HTML routes.
- Playwright hard-load proof that admin CSS/fonts resolve from default and alternate mount roots with applied Inter typography and token-backed computed styles.
- Focused schema-prefix and admin asset proof evidence for v2.1 closeout claims
- DOC-01 now matches the Phase 139 admin asset proof, with a narrow docs-contract guard against stale limitation wording
- Active v2.1 planning truth reconciled with a passed Phase 140 verification report and explicit `/gsd-complete-milestone 140` handoff.

**Archives:** `milestones/v2.1-ROADMAP.md`, `milestones/v2.1-REQUIREMENTS.md`, `milestones/v2.1-MILESTONE-AUDIT.md`

---

## ✅ v2.0 Postgres Schema Isolation (Shipped: 2026-07-04)

**Phases completed:** 6 phases (132–137), ~20 reqs — **mailglass 2.0.0 / mailglass_admin 2.0.0 / mailglass_inbound 2.0.0 live on Hex** (see `milestones/v2.0-MILESTONE-AUDIT.md`)

> First breaking major: default all mailglass domain tables into a dedicated `mailglass` Postgres
> SCHEMA (was `public`) via runtime facade-injected `prefix:` (NEVER `SET search_path` — decision 3),
> with a `config :mailglass, :schema, "public"` opt-out and a `mix mailglass.upgrade.v2_schema` codemod;
> `citext` stays in `public`. MIGR-05 keystone proven: the append-only immutability trigger fires
> (45A01) under a non-public schema with no search_path pin. The linked 2.0/2.0/2.0 release needed heavy
> fix-forward: PR #119's first full-body CI of the never-pushed 132–136 body surfaced ~7 cross-phase
> regressions (a 4-round `/gsd-debug` campaign fixed them — incl. a REAL `webhook/ingest.ex`
> missing-`prefix:` bug the isolation test harness's `search_path` had MASKED, the decision-3/MIGR-05
> validation point). After merge, the publish fan-out surfaced 3 packaging defects (core file-allowlist,
> inbound `priv`/allowlist, admin's stale `~> 1.1` inbound pin), each recovered via force tag-move +
> `workflow_dispatch` re-publish (verify via Hex API, not run status). Consumer smoke green; reference
> baseline advanced to `~> 2.0`. Full narrative: `debug/resolved/schema-isolation-regressions.md` +
> `137-RELEASE-BLOCKED-DEBUG-SCOPE.md` + memory `project_v2_0_release_blocked`.
> Tracked follow-up: bucket-(b) ~48-file test-fixture `search_path` sweep (Core Full Suite Advisory
> stays the known persistent flake until then).
> (Scope counted directly from phases 132–137 to avoid `milestone.complete` 999.x inflation.)

## ✅ v1.15 Release-Pipeline Efficiency & Contributor DX (Shipped: 2026-07-02)

**Phases completed:** 7 phases (125–131), 26 reqs — **mailglass 1.11.0 / mailglass_admin 1.11.0 / mailglass_inbound 1.6.0 live on Hex** (see `milestones/v1.15-MILESTONE-AUDIT.md`)

> Infrastructure/DX hardening milestone: killed the exact-pin release dance (keystone `{:mailglass,
> "~> 1.10 and >= 1.10.2"}` shipped on Hex in inbound 1.6.0 — the first release with loosened sibling
> pins), closed the local↔CI parity gap with tiered `mix ci.fast`/`mix ci`/`mix ci.browser` aliases, fixed
> inbound test determinism (retired `--seed 0`), hardened cache keys + PLT self-healing, and added
> supply-chain hygiene (dep audit, actionlint, OSV-staleness forcing function). Zero product-behavior
> change; D-23 convergence holds. The release ceremony dogfooded the hardened pipeline end-to-end.
> Milestone audit `status: passed` — 26/26 requirements, 7/7 phases.
> Inbound 1.6.0 carries `{:mailglass, "~> 1.10 and >= 1.10.2"}` — NOT `== 1.11.0` (the keystone
> LD-2 decoupling is live on Hex; the floor stays `>= 1.10.2`, not bumped to 1.11.0).
>
> (Scope counted directly from phases 125–131 to avoid `milestone.complete` 999.x inflation.)

## ✅ v1.14 Operator IA & Lived-Experience Redesign (Shipped: 2026-06-30)

**Phases completed:** 7 phases (118–124), 15 reqs — **mailglass 1.10.1 / mailglass_admin 1.10.1 / mailglass_inbound 1.5.3 live on Hex** (see `milestones/v1.14-MILESTONE-AUDIT.md`)

> Top-down JTBD/IA-led operator-surface redesign with an adversarial persona-critic review loop
> (inverts the prior bottom-up/structural-gate method), then a linked-version release. Milestone
> audit `status: passed` — 15/15 requirements, 7/7 phases. The release ceremony required a large
> in-flight fix-forward: the v1.14 body's first real CI run surfaced 7 operator-browser-gate
> regressions (2 real a11y bugs + 3 stale specs + 1 CI-only gallery overflow) and a plug CVE; the
> publish gate then surfaced a coordinated EEF dependency-security advisory wave
> (cowlib/cowboy/postgrex/phoenix/mint/req/decimal). All fixable deps were bumped; 2 **unfixable**
> cowlib advisories were accepted via a narrow documented allowlist in `publish.check`'s hex.audit
> gate. The original 1.10.0/1.10.0/1.5.2 cut (tags at `f0c84ec0`) never published and recovered as a
> patch **1.10.1/1.10.1/1.5.3**. Inbound re-pinned `{:mailglass, "== 1.10.1"}` (D-13). Full narrative:
> `threads/v1.14-release-paused-dep-security-wave.md` + `debug/resolved/operator-browser-gate-v114.md`.
> (Scope counted directly from phases 118–124 to avoid `milestone.complete` 999.x inflation.)

## ✅ v1.13 Admin Design-System Stress Test & UX Uplift (v3) (Shipped: 2026-06-21)

**Phases completed:** 9 phases (109–117), 41 reqs — **mailglass 1.8.0 / mailglass_admin 1.8.0 / mailglass_inbound 1.5.0 live on Hex** (see `milestones/v1.13-MILESTONE-AUDIT.md`)

> Bottom-up fractal admin design-system uplift (foundation → primitives → forms → app shell →
> data display → composed groups → motion → WCAG 2.2 AA ratchet), then a linked-version MINOR
> release. Milestone audit `status: passed` — 41/41 requirements, 9/9 phases. Inbound re-pinned
> `{:mailglass, "== 1.8.0"}` (D-05/D-13). Two real admin fixes shipped in 1.8.0 (mobile back-button
> focus ring; preview frame-theme independence). Publish unblocked via a `mix deps.unlock --all`
> fix in publish-hex.yml (mailglass 1.8.0 → premailex ~> 1.0 vs the stale sibling lock).
> (Scope counted directly from phases 109–117 to avoid `milestone.complete` 999.x inflation.)

## v1.12 Adopter Onboarding & Day-2 Confidence (Shipped: 2026-06-17)

**Phases completed:** 5 phases (104–108), 11 plans — **mailglass 1.7.0 / mailglass_admin 1.7.0 / mailglass_inbound 1.4.0 live on Hex**

> Friction-removal + the first real linked-version Hex release since 1.6.2 (2026-06-12),
> NOT feature growth (D-23 convergence holds; D-28 actually cut the release vs. prepare-only).
> Moves the accumulated v1.7–v1.12 polish (admin IA/design-system, brand adoption, installer
> DX hardening, onboarding docs, inbound replay-modal a11y) from `main` to Hex adopters.
> Milestone audit `status: passed` — 13/13 requirements, 5/5 phases. Inbound exact-pin re-pinned
> to `{:mailglass, "== 1.7.0"}` (D-13 / REL-02).
>
> (Stats note: true v1.12 scope is 5 phases / 13 requirements, counted directly from phases
> 104–108 to avoid the known `milestone.complete` CLI inflation that also counts the 999.x backlog.)

**Key accomplishments:**

- **Phase 104 — Installer fail-closed + webhook doctor (INSTALL-01..04):** `mix mailglass.install` now fails closed (`Mix.raise`, non-zero exit) on an unmanaged `Plug.Parsers` conflict — closing the silent-production-401 footgun — with a `--force` escape hatch that inserts Mailglass's managed parser block above the existing one, plus a new `Mailglass.Installer.Doctor` / `mix mailglass.doctor` static three-state webhook-wiring scan. Tests-first (RED → GREEN).
- **Phase 105 — Onboarding docs (DOCS-01..04):** config-first README quickstart that copy-pastes and runs; `getting-started.md` ends on a `## Next steps` arc; new `guides/learning-path.md` first-week index; `migration-from-swoosh.md` opens with the value-prop pitch (and the stale `~> 0.3` pins bumped to `~> 1.6`). All docs-contract gated.
- **Phase 106 — Day-2 guides (OPS-01/02):** `guides/production-go-live-checklist.md` (deliverability/`mail.doctor`, webhook wiring, secrets, Oban sizing, per-tenant routing, suppression, telemetry) and `guides/errors-and-troubleshooting.md` (unified map of all ten error structs). Registered in `mix.exs` extras + Guides and docs-contract gated.
- **Phase 107 — Inbound replay-modal a11y parity (A11Y-01, ex-v1.11 WR-03):** operator-style focus-trap + Escape-to-close on the admin inbound replay modal, with a Playwright structural assertion and a bundle-clean gate.
- **Phase 108 — Release cut + milestone closeout (REL-01/02):** cut the real linked-version Hex release (1.7.0/1.7.0/1.4.0), re-pinned inbound + admin to `{:mailglass, "== 1.7.0"}`, confirmed Hex resolution + post-publish-smoke green, and archived the milestone. Pushing the never-CI'd v1.12 body before merging surfaced and fixed six genuine pre-flight CI regressions (format, installer-smoke-vs-fail-closed, dialyzer no_return, two ex_doc/docs.check doc issues, a responsive-split Playwright strict-mode locator).

**Release posture:** SHIPPED (D-28). Release commit `0411d485`; PR #84. Publish fan-out raced (one run per release event); all three packages verified live on Hex; post-publish-smoke green on re-dispatch.

**Follow-up (non-blocking):** harden `publish-hex.yml` `gate-ci-green` `isAdvisory()` so "Demo Browser Evidence" (a non-required lane) is classified advisory by name like the other advisory lanes — see `milestones/v1.12-MILESTONE-AUDIT.md`.

---

## v1.11 mailglass_admin Design-System Uplift (Shipped: 2026-06-16)

**Phases completed:** 10 phases (94-103), 42 plans

> Adopter-visible-quality milestone under the D-23 convergence rule (recorded as
> D-27) — NOT feature growth. Admin UI only (3 surfaces). **Release posture:
> prepare-only — no Hex release cut**; versions remain 1.6.2 / 1.6.2 / 1.3.1.
> Milestone audit `status: passed` — 34/34 requirements, 10/10 phases, 16/16
> integration paths, 7/7 E2E flows. Nyquist coverage `partial` (informational; all
> 10 VERIFICATION.md files passed).
>
> (Stats note: true v1.11 scope is 10 phases / 42 plans, counted directly from
> phases 94-103 to avoid the known `milestone.complete` CLI inflation that also
> counts the leftover v1.10 91-93 dirs and the 999.x backlog.)

**Key accomplishments:**

- **Phase 94 — Token re-baseline (TOKEN-01..05, RATCHET-03):** `mailglass_admin/assets/css/app.css` now consumes the canonical `brandbook/tokens.css` `--mg-*` two-tier tokens as the single source of truth — daisyUI theme vars reference `var(--mg-*)` with no duplicate hex literals; borders draw in the border role (not the accent), cards sit on `surface-raised`, and dark muted/error/primary-content were fixed to WCAG AA on their actual surface. A fail-closed ExUnit token-parity test breaks the build on any brand-token drift, and the tightened conformance + motion grep gates (`text-lg/xl/2xl`, arbitrary `tracking-[…]`, `ease-in`, layout-property transitions) landed FIRST so the swap couldn't regress silently.
- **Phase 95 — Idempotent quality ratchet v2 (RATCHET-01/02/04/05):** stood up a committed per-`component × pillar × theme` score baseline (meet-or-beat), one carried-forward `GAP-NN` register with stable IDs + run-ids and a sev≥3 anti-churn citation gate, a Playwright structural-assertion layer (focus rings, ARIA, ≥44px touch targets, font-weight ∈ {400,700}, accent-on-allowlist, reduced-motion), and an LLM-scored 18-cell PNG matrix writing `docs/ui-baseline-scores.json` (PNGs gitignored — no pixel-diff).
- **Phase 96 — Research dossier (RESEARCH-01..05):** five parallel-subagent dossiers under `.planning/research/v1.11/`, each ending in an adversarially-synthesized LOCKED DECISION block the build phases consumed without re-reading the body — 14 MOTION-LD, 9 IA-LD, 22 STATE-LD, 8 DARK-LD, and 16 COPY-LD locked decisions (Emil Kowalski motion, gov.uk IA, component-state matrices, dark-mode pitfalls, thoughtful-maintainer microcopy).
- **Phase 97 — Cross-surface component layer + gallery (COMP-01..03, GALLERY-01/02):** Level-1 uplift of every shared component (icon/logo/flash/badge/status_badge/shell/orientation_strip/nav_link/theme_toggle/tenant_chip) on-brand in both themes across the full locked interaction-state matrix, plus a dev-only component gallery LiveView (`/dev/mail/gallery`, dev live_session only) with stable `data-testid` cells feeding the ratchet's structural layer.
- **Phases 98-100 — Three-surface fractal uplift (GROUP/PAGE/RESP/FLOW/A11Y + GROUP-02/03 + PAGE-03):** Operator `/ops/mail` got master-detail IA, full happy/error/boundary seed coverage, and 390/768/1440 responsiveness (CR-01/02/03 nil-guards folded in); Inbound `/ops/mail/inbound` — the heaviest lift — gained a summary-backed overview tier and scannable token-clean RoutingTrace/EvidenceCard layouts that preserve PII/raw-payload boundaries by default; Preview `/dev/mail` gained full dark-mode chrome at parity (the previewed email keeps its own independent dark toggle). Every surface validated end-to-end against its real JTBD flow.
- **Phases 101-103 — Global passes + idempotent closeout (COPY-01, MOTION-01/02, CLOSE):** a global "thoughtful maintainer" microcopy pass (data-driven voice_test, "Oops" banned across all 3 surfaces); a motion uplift within the hard constraints (`--ease-symmetric` token, real enter/exit asymmetry via `phx-remove`, connection-state `.mg-skeleton`, CSS-only `@view-transition` PE, `prefers-reduced-motion` collapsing all motion); and a closeout that flipped all open GAP rows to fixed, armed the meet-or-beat ratchet (36/36 cells, 15 improved, zero regressions), confirmed all 6 CI gates green (56 + 236 + conformance + conformance-advisory + motion + 54/54 Playwright), and staged the linked-version release ceremony prepare-only.

**Release posture:** prepare-only — no Hex release cut by this milestone. One PENDING ceremony action documented: inbound exact-pin re-pin (`{:mailglass, "== <NEW_CORE_VERSION>"}`) after the Release Please PR merges, the only manual action before a real publish (D-13, deliberate divergence from the Phase 79 precedent because the target version is unknowable pre-PR).

**Accepted tech debt (non-blocking, advisory):** conformance grep forward-fragility + token_parity dark-theme regex fragility (Phase 94 WR-01/02); ease-in gate same-line pathological case, stale `structural.spec.js:943-944` comment, inbound replay modal missing operator-style focus-trap + Escape handler (highest-priority follow-up), `phx-remove` exit literal `duration-150` vs token (Phase 102 WR-01..04).

---

## v1.10 Brand Adoption (Shipped: 2026-06-13)

**Phases completed:** 3 phases (91-93), 9 plans

> Repo-artifact milestone — no Hex release cut by these commits (brand/docs use
> non-release-triggering types; HexDocs wiring ships with the next natural release).
> Milestone audit `status: passed` — 10/10 requirements, 3/3 phases, 5/5 integration
> seams, 4/4 E2E flows, Nyquist compliant on all phases.
>
> (Stats note: `milestone.complete` over-counted by including the dormant 999.x backlog
> dirs; true v1.10 scope is 3 phases / 9 plans, corrected here per the known CLI inflation.)

**Key accomplishments:**

- **Phase 91 — Folder adoption:** the v1.9 fable brand book became canonical `brandbook/` via `git mv`; the codex book was removed from the active tree (history preserves it at frozen baseline `09a84dd4`); CLAUDE.md + `mailglass_admin/docs/design-system.md` brand pointers reconciled to `brandbook/brand-book.md`; the v1.9 quality gate re-passed 9/9 on the new path with scoped-diff and release-safety evidence.
- **Phase 92 — README + social surfaces:** the root README now opens with `brandbook/examples/readme-header.svg` (sealed-flap header, GitHub light/dark safe); `brandbook/examples/og-card.png` (2400×1260, under GitHub's 1 MB limit) committed as the milestone's only binary, with Settings-UI-only social-preview upload steps documented.
- **Phase 92 — Admin wordmark:** the admin placeholder wordmark was replaced with a font-free, theme-safe sealed-flap `currentColor` lockup rendered inline by `Components.logo/1`; the rebuilt bundle passed the `verify.preview` bundle-clean gate with logo-asset regression tests banning live text/font dependencies.
- **Phase 93 — HexDocs wiring (HEXD-01/02):** ex_doc `logo:`/`favicon:` wired into all three packages' `docs/0`, pointing at canonical `brandbook/` assets via relative paths, with explicit `width`/`height` added to the SVGs for ex_doc 0.40.x; `mix docs` renders verified locally for all three (inert on hexdocs.pm until each package's next natural release).
- **Phase 93 — Release hardening (RELH-01):** belt-and-suspenders guard against the 1.6.x accidental-release pattern — `exclude-paths` on the root `.` package plus a new required `guard-release-trigger` PR lint (with an offline 6-case fixture) that fails any bump-triggering PR whose changes are entirely under brand/planning paths.
- **Phase 93 — Version reconciliation (RELH-02):** the 1.6.x aftermath reconciled to released truth **1.6.2 / 1.6.2 / 1.3.1** — in-repo manifest/`@version`/dep pins advanced from stale 1.6.1/1.6.1/1.3.0, remote 1.6.x tags fetched and kept, inbound exact-pin bumped via the `fix(inbound)` dance, CLAUDE.md + STATE.md corrected.

**Accepted follow-ups (documented, not blockers):** register `guard-release-trigger` as a required branch-protection check once a PR has exercised it (GitHub API can't register a check name until it has run once); HexDocs logo/favicon latency is by design (no forced release).

**Known deferred items at close:** 1 — `refresh-outbound-admin-ui-look-and-feel` todo (follow-up design-system milestone candidate, out of v1.10 scope). See STATE.md Deferred Items.

---

## v1.9 Brand Book Fable — A/B Brand System (Shipped: 2026-06-12)

**Phases completed:** 6 phases (85-90), 7 plans

**Milestone verification:** 22/22 requirements verified through per-phase
goal-backward verification (every phase has a `passed` VERIFICATION.md), the
Phase 90 consolidated gate re-proved every constraint on the final folder
state (9/9 checks, first run), and the maintainer approved the A/B
walkthrough with no punch list — the audit function was fulfilled by this
chain rather than a separate retroactive audit document.

**Key accomplishments:**

- Research-grounded differentiation brief: forensic codex audit (20 verified defect rows, 9 strengths, 6 killed false differentiators) locking 12 differentiators, the book outline, kill-list, and 21-file manifest before any artifact was authored.
- Contrast-proven two-tier token foundation (tokens.json + tokens.css) with complete 39-role light/dark parity, six computed fix hexes, four newly decided dark feedback backgrounds, and a 192-row script-computed WCAG matrix.
- The maintainer selected 4D "the sealed flap" through a four-round evidence-rendered tournament (8 options → 6 variants → color program → envelope-in-light exploration); the winner ships as a complete 8-asset, two-expression, mono-safe logo system with an OS-dark-adaptive favicon, now adopted under canonical `brandbook/assets/`.
- Self-contained fable brand book: a 77.7 KB file:// page whose theme toggle re-skins every specimen, whose 45-pair WCAG matrix is computed from the live tokens at runtime, with a fully keyboard-operable component gallery and a usage-rule-honoring logo system — plus the brand-book.md text master and README.
- All eight remaining manifest files shipped — landing + email HTML specimens, four portable SVGs, two copy libraries keyed to the seven domain nouns — slotted into the book's Specimens grid and proven with a three-iteration visual audit ending zero-defect.
- The complete fable brandbook folder (256 KB) passed all 9 scripted gate checks on the first run; maintainer sign-off: "I LOVE THE NEW BRANDBOOK."

**Deferred to a future milestone:** A/B winner adoption (folder rename,
README/HexDocs/social propagation, PNG export pipeline).

---

## v1.8 Brand System and Repo-Ready Brandbook (Closed superseded: 2026-06-11)

**Phases completed:** 3 of 5 phases (80-82), 5 plans; phases 83-84 superseded
(intent substantially satisfied out-of-band, residual gaps accepted)

**Closure mode:** Closed as **superseded**, not cleanly shipped. The milestone
audit verdict is `gaps_found` (`.planning/milestones/v1.8-MILESTONE-AUDIT.md`);
the gaps were accepted because an out-of-band session (frozen at commit
`09a84dd4`) completed the brandbook around the selected concept-07r identity,
and the v1.9 milestone ("Brand Book Fable — A/B Brand System") supersedes the
remaining work with a competing fable brand book, now adopted as canonical
`brandbook/`.

**Key accomplishments:**

- Row-addressable brand audit with required-surface stress matrix, stable BRAND-GAP register, and Phase 81-84 handoff gates
- Source brandbook and token guidance now preserve the Mailglass brand center, label draft assets honestly, and keep product admin UI mechanics separate from brandbook tokens.
- Three source-native logo directions and a criteria-based review artifact now give the maintainer visual evidence before final SVG approval.
- The maintainer checkpoint resolved out-of-band: concept-07r-no-idot-02-tighter-gap is the selected canonical identity.
- The selected 07r identity was promoted into the canonical asset set and the active brand docs were rewritten around it, out-of-band.

**Known gaps (accepted at close):**

- EXAMPLE-01/02, VOICE-01, REPO-01..03 never verified through GSD phases 83-84;
  partial out-of-band coverage only.

- `brandbook/assets/logo-primary.svg` wordmark is live `<text>` in macOS-only
  Avenir Next; degrades off-macOS.

- `brandbook/tokens.json` retains planning-language references to a contrast
  validation that never ran; dark tokens exist but are never demonstrated.

Known deferred items at close: 2 (pre-existing v1.7 bookkeeping artifacts for
Phase 76, already documented as resolved-downstream in STATE.md Deferred Items).

---

## v1.8 Brand System and Repo-Ready Brandbook (Active: 2026-06-05)

**Phases:** 5 phases (80-84)

**Goal:** Pressure-test the prompt-era Mailglass brand book and commit a
self-contained, source-control-friendly `brandbook/` system for docs, README
presentation, landing pages, tokens, SVG logos, visual specimens, voice, and
maintainer-safe marketing collateral.

**Scope:** This is a repo-artifact milestone, not product expansion. It does not
change public APIs, Hex package code, release workflows, or the implemented
admin design system.

**Status correction:** Commit `572f3eb2` created draft brandbook artifacts, but
v1.8 is not complete. The normal GSD discussion/phase/execute/verify lifecycle
still needs to run, starting at Phase 80. The draft logo SVGs are one direction,
not reviewed logo options.

**Target artifacts:**

- Static HTML brandbook
- Critical Markdown brand audit
- Concise source brand book
- JSON/CSS design tokens
- Editable SVG logo system
- SVG visual specimens
- Artifact hygiene and export policy

---

## v1.7 Admin UI — IA & Design-System Polish v2 (Shipped: 2026-06-05)

**Phases completed:** 6 phases (74-79), 22 plans

**Milestone audit:** `status: passed` — 19/19 requirements satisfied, 7/7 cross-phase seams wired, 3/3 E2E operator flows complete (`.planning/milestones/v1.7-MILESTONE-AUDIT.md`).

**Key accomplishments:**

- **Phase 74 evidence gate (zero code):** produced a scored gap register (surface × light/dark × 390/768/1440 × state), a frozen UI-SPEC with the canonical status-badge taxonomy table resolving the five-way `badge_class/1` conflict, a committed before-baseline screenshot set, and a full demo/e2e assertion-ripple inventory keyed to Phases 75-78.
- **Phase 75 IA & orientation:** generalized `Shell.orientation_strip/1` onto all three surfaces (Deliveries, Inbound, Preview) and added an in-library task-oriented Operator Overview landing at `/ops/mail/` via a `:overview` action in `OperatorLive.handle_params/3` — surfacing orphan-backlog / recent-failure / suppression-count health with **zero router-macro change**.
- **Phase 76 design-system hardening:** replaced all five divergent `badge_class/1` private copies with one unified `Components.status_badge/1` atom (icon+label, GAP-01..06 collapsed); migrated every admin HEEx file off the raw type/spacing scale onto v1 tokens; restructured the flat 2×2 support-card grid into a Tier 1/Tier 2 triage hierarchy; rebuilt+committed the bundle behind a self-contained `heroicons-inline.js` plugin.
- **Phase 77 motion polish:** fixed the `motion-reveal` re-fire bug with record-keyed detail-pane ids (GAP-19) so entrances fire once per selection not per patch; enforced `prefers-reduced-motion`, transform/opacity-only, ≤300ms discipline via a `check_motion_conformance.sh` grep gate.
- **Phase 78 seed expressiveness:** made every screen state reachable by a seeded URL — all 14 outbound statuses, every inbound outcome, each replay/reconcile state, orphan/failed-ingest rows, empty-tenant, and truncation-stress rows — with demo/e2e count assertions updated in the same commit and frozen baseline pins untouched.
- **Phase 79 closeout & release prep:** re-ran the full audit matrix vs the Phase 74 baseline, extended the Playwright suite to 10 green structural tests, passed conformance + bundle-clean gates, CLOSED all sev-4/5 gap-register rows (`79-GAP-CLOSEOUT.md`), and staged the linked-version release ceremony (inbound exact-pin `== 1.4.5` → `== 1.5.0`, prepare-only — pipeline owns publish).

**Known deferred items at close:** 2 (Phase 76 human-UAT/verification artifacts left in `partial`/`human_needed` state — both resolved downstream by Phases 77 + 79 and the milestone audit; see STATE.md Deferred Items).

---

## v1.6 Inbound 1.0 Release and Truth Lock (Shipped: 2026-06-02)

**Phases completed:** 3 phases, 6 plans, 5 tasks

**Key accomplishments:**

- Exact inbound 1.0.0 release-truth proof with blocker-only root docs/runbook corrections
- Inbound RELEASE-RECORD and RELEASE-CHECKLIST authored under prepare-and-stage posture: mix mailglass.publish.check (exit 0) and stability_contract test (6/0) captured; all post-publish fields (Hex, HexDocs, smoke, 60-minute) marked pending/not run

---

## v1.5 Demo Evidence and Click-Around Confidence (Shipped: 2026-06-02)

**Phases completed:** 4 phases, 8 plans, 14 tasks

**Key accomplishments:**

- Demo app now has executable local-vs-Hex dependency modes with current published constraints, and reference-host scope lock blocks rich-demo drift.
- Compose demo now enforces Phoenix health readiness and deterministic Playwright dependency setup for reliable click-around and browser evidence runs.
- Phase 67 now has executable deterministic reset proof plus a one-command `verify.phase67` lane and bounded `demo_browser_evidence.v1` wording for demo-only adoption evidence.
- Deterministic Northstar fixture corpus now seeds six outbound and four inbound named stories with replay lineage plus a repo-root quick gate.
- Preview mailers now expose deterministic, realistic scenario props and copy, and six scenario contracts are pinned at the public `Mailglass.Message` seam.
- Guided Northstar dashboard hub copy now points maintainers into real preview/outbound/inbound surfaces with explicit destructive reset wording and focused controller proof.
- Canonical demo docs now pin quickstart, click-path, seeded stories, reset semantics, and boundary claims with executable ExUnit contract checks.

---

## v1.4 Inbound Stability Lock (Shipped: 2026-06-01)

**Phases completed:** 4 phases, 12 plans, 22 tasks

**Key accomplishments:**

- Semantics-first inbound stability inventory with package-local docs-contract guards for stable, testing, internal, and deferred seams
- Inbound runtime seam metadata now reflects package-line truth (`0.1.0` and `0.2.0`) for compiled-doc contract proofing.
- Stable inbound structured-error and operator task modules now expose truthful `0.2.0` `since` metadata without widening direct invocation guarantees.
- Aligned inbound testing helper compiled-doc metadata to the truthful `0.2.0` package line across fixtures, ingress drivers, assertions, and mailbox case template.
- Inbound docs contract now fails closed on structured-error type-set drift, stale dep pins, and stable-surface over-claims while preserving explicit deferred-language mentions.
- Inbound now owns one authoritative compiled-doc stability proof lane, and root `verify.stability_contract` delegates to that package-owned support-contract alias.
- Canonical inbound adoption and compatibility flow now routes all stability guarantees through the inbound API stability inventory.
- Inbound operator, testing, and admin trust docs now explicitly lock command semantics, process-local assertion behavior, and replay trust boundaries without promoting internal APIs.
- Inbound adoption and compatibility wording is now executable: docs-contract and Tier 1 checks fail closed on canonical-path or compatibility-topology drift.
- Operator/testing/admin trust semantics are now fail-closed in both package-local docs-contract tests and root Tier 1 docs checks.
- Promoted `mailglass_inbound` to `1.0.0` with aligned source/manifest/README truth, operational release notes, and refreshed candidate-version publish evidence.

---

## v1.3 Adopter Trust Proof (Shipped: 2026-05-31)

**Phases completed:** 7 phases, 18 plans, 29 tasks

**Key accomplishments:**

- A committed maintained Phoenix host baseline now boots with Ecto wiring and a deterministic README-backed boot contract for HOST-01.
- HOST-02 is now mechanically enforced by locking the reference host to stable public seams and adding a fail-closed contract test for forbidden internal coupling.
- HOST-03 is now enforced by a committed scope contract plus deterministic required/forbidden token tests that prevent trust-proof drift into second-product expansion.
- Shipped one canonical `mix verify.reference_host.journey` entrypoint backed by a deterministic stage runner and fail-closed contract tests that preserve the Phase 57/58 trust boundary.
- Delivered deterministic fixture/checkpoint evidence for the trust runner, including `trust_runner.v1` schema output, stable ordering/hash semantics, and fail-closed checkpoint validation for downstream trust lanes.
- Postmark webhook evidence now proves the maintained reference-host route verifies before tenant, persistence, or execution work.
- No-match routing diagnosis evidence now completes the verify-first webhook plus operator troubleshooting trust checkpoint.
- Added `trust_lane_repo_head` and clean-baseline trust lanes, registered repo-head in branch-protection `REQUIRED_CHECKS`, and uploaded 90-day `trust_runner.v1` checkpoint artifacts for release evidence.
- Post-publish smoke now runs the published-version trust journey, guards fresh published installs against hackney regressions, and closes the smoke tracker automatically after green CI evidence.
- Maintainer release docs now require green trust evidence, describe hands-free publish accurately, and have deterministic tests preventing stale gate drift.
- Reference-host docs now explicitly state a usage-proof-only boundary and route stable guarantees to canonical api_stability inventories, with deterministic Phase 61 token checks enforced in the existing trust-runner contract test.
- Maintainer, webhook, troubleshooting, and operator trust-entry docs now route guarantee semantics to canonical stability inventories and executable contract lanes without widening public contract scope.
- Phase 61 trust-entry docs are now fail-closed under deterministic checker and ExUnit contract assertions for canonical stability routing, non-contract framing, and internals-as-guarantee overreach.
- Reference host release-line proof now resolves the v1.3 sibling packages from Hex and fails closed on stale Hex versions.

---

## v0.4 Roadmap: mailglass (Backfilled: 2026-05-29)

**Note:** Synthesized from archive snapshot by `/gsd-health --backfill`. Original completion date unknown.

---

## v0.3 : Webhook Coverage Complete (Backfilled: 2026-05-29)

**Note:** Synthesized from archive snapshot by `/gsd-health --backfill`. Original completion date unknown.

---

## v0.1 : Validation Release (Backfilled: 2026-05-29)

**Note:** Synthesized from archive snapshot by `/gsd-health --backfill`. Original completion date unknown.

---

## v0.2 Production-Credible Core (Shipped: 2026-04-28)

**Phases completed:** 5 phases, 29 plans, 41 tasks

**Key accomplishments:**

- Replace dead workflow_run-with-head_branch gate with on: release: types: [published] across both publish workflows, and add mix hex.info idempotency guard so workflow reruns cannot double-publish.
- Scan before execution:
- Bash-loop generalization:
- One-liner:
- AsyncAdapter behaviour (5th first-class behaviour) + CitextProbe extraction: eliminates Task.Supervisor sandbox ownership leaks and citext OID flakes; PR-A foundation landed; PR-B advisory lane added; PR-C gate flip awaiting szTheory soak sign-off
- Credo step
- 1. [Rule 3 - Refactoring] Internal usage of `Message.new` migrated to `Message.build`
- Phase:
- Enforced v0.2 API stability via a CI script scanning for Swoosh type leaks and documented the official freeze policy.
- Phase:
- 1. [Rule 3 - Blocker] Fixed struct compile deadlock between Message and Stream
- RFC 8058 unsubscribe config, lifecycle seam, and Phoenix.Token URL service with raw-secret rotation fallback
- Message-aware outbound compliance now injects RFC 8058 unsubscribe headers atomically and strict lint blocks any ad hoc header mutation path.
- Core RFC 8058 unsubscribe controller with standalone GET confirmation, replay-safe POST event append, and lifecycle-aware transaction composition
- Added the core router macro for RFC 8058 unsubscribe routes, backed by compile-time collision detection and route reflection tests.
- Read-only `mix mailglass.gen.unsubscribe` checklist with strict CLI parsing, canonical router instructions, and live route-preflight guidance
- StreamData coverage now proves unsubscribe secret rotation, expiry, URL hardening, stream header gating, and one-click POST replay convergence.
- Adopter-facing RFC 8058 setup, replay, rotation, and DKIM verification guidance with load-bearing docs smoke coverage
- Webhook ingest now projects complaint, unsubscribe, and hard-bounce events into idempotent suppression rows through a centralized helper and replay-convergence property coverage
- A targeted Credo check now fails when webhook ingest moves suppression writes ahead of the durable event append and projector path
- Soft-bounce escalation now has an Oban-backed worker, a direct evaluation helper, and the V03 storage slot needed for its event-window query
- Tenant-scoped suppression rebuild via a shared resync service and strict `mix mailglass.suppressions.resync` contract
- Structured suppression preflight errors with reason/source/expiry context plus explicit non-PII telemetry for blocked sends and webhook auto-adds
- Tenant-scoped suppression removal now rejects complaint and unsubscribe rows, complaint expiries are blocked before insert and in Postgres, and the webhook guide documents why complaint suppression outlives deletable source evidence.

---

## v0.5 Adoption Hardening (Shipped: 2026-05-03)

**Phases completed:** 4 phases, 7 plans

**Key accomplishments:**

- `mix mailglass.gen.mailable` generator implemented using Igniter for boilerplate-free scaffolding of mailable modules and HEEx templates.
- Comprehensive `Mailglass.TestAssertions` suite added, providing high-signal helpers for verifying outbound delivery, async webhook outcomes (delivered/bounced), and HTML content matching.
- Multi-bucket per-domain rate limiting implemented with `Mailglass.RateLimiter`, ensuring reputation protection with transactional bypass safety for critical emails.
- First-party Webhook Troubleshooting Guide and Upgrading Guide published to address common adopter friction points.
- Hardened `mix mailglass.install` with dry-run support, conflict detection, and improved dependency management.

---

## v0.6 Production Maturity (Shipped: 2026-05-05)

**Phases completed:** 3 phases, 9 plans

**Key accomplishments:**

- Replay and reconcile operator flows now resolve exact tenant-safe targets before adopter-owned destructive-action authorization and preserve audit cleanliness on stale-auth denials.
- Replay and repair wording is unified across the operator header, modal, timeline, and audit surfaces with explicit availability, outcome, and effect states.
- Reconcile now has one honest contract across Oban and Oban-less installs, including a truthful `mix mailglass.reconcile` fallback and aligned maintenance docs.
- Incident support now includes a canonical operator guide, a tenant-scoped support-summary read model, masked overview cues, and exemplar drilldowns into webhook and timeline evidence.
- Verification now relies on explicit root/admin support-contract authorities and three named required CI buckets, with only manual branch-protection verification and non-blocking boundary warnings accepted as closeout debt.

---

## v1.0 Stability Lock (Shipped: 2026-05-06)

**Phases completed:** 4 phases (35-38), 12 plans

**Key accomplishments:**

- Canonical core/admin stability inventories with explicit stable / internal / sibling-package-only classification, backed by compiled-doc and docs-surface verification.
- Explicit `1.x` compatibility/deprecation guide and a canonical latest-`0.x` to `1.0` upgrade path, both folded into existing repo-native verification lanes.
- Semantic Tier 1 drift checks, canonical testing and admin trust docs, and a repo-root `verify.stability_contract` proof entrypoint.
- Committed release-rehearsal artifacts (install + upgrade evidence), explicit release checklist/record, and Hex publish posture ready for live cutover.
- Accepted closeout debt: partial Nyquist bookkeeping for Phase 35, non-blocking boundary warnings in support-contract lanes, manual GitHub branch-protection verification.
- **Live publish: 2026-05-07** — `mailglass` 1.0.0, `mailglass_admin` 1.0.0, `mailglass_inbound` 0.1.0 published to Hex.pm via Phase 44.5 ceremony. See `.planning/phases/044.5-v1-0-1-1-release-ceremony/044.5-RELEASE-RECORD.md`.

---

## v1.1 Inbound Core Slice (Shipped: 2026-05-06)

**Phases completed:** 6 phases (39-44), 17 plans (12 product + 5 audit-gap closure)

**Key accomplishments:**

- Opened `mailglass_inbound` as the first sibling-package expansion past `v1.0` — canonical `%InboundMessage{}` struct, narrow router DSL, and mailbox behaviour with locked `:accept` / `:reject` / `:ignore` / `{:bounce, reason}` outcomes.
- First-party Postmark inbound ingress: verify-first plug, sealed normalization seam, and duplicate-safe persistence of both normalized canonical data and raw provider source for replay/debug truth.
- First-party SendGrid inbound ingress: post-commit mailbox execution, SendGrid-specific dedup, and honest replay over stored truth that never re-pretends a stored message is a fresh provider event.
- Operationally credible async execution: Oban-backed inbound worker plus bounded `Task.Supervisor` fallback when Oban is absent, canonical adoption / install / testing / operator docs, and repo-root release-proof coverage for the new sibling package.
- Execution verification chain restored end-to-end: Phase 43 recovered `39-VERIFICATION.md`, `40-VERIFICATION.md`, replaced the plan-check `41-VERIFICATION.md`, and added `41-VALIDATION.md`; Phase 44 recovered `42-VERIFICATION.md` and reconciled `REQUIREMENTS.md` / `STATE.md` / `ROADMAP.md` so the v1.1 audit re-ran with `status: passed`.
- Accepted carry-forward debt only — no new closeout debt introduced. Conductor-style dev UI, Mailgun / SES / `gen_smtp` relay ingress remain deliberately deferred so the first inbound milestone stays narrow and supportable.

---

## v1.2 Inbound Production Confidence (Shipped: 2026-05-26)

**Phases completed:** 10 phases (44.5, 45-50, 50.5, 50.7, 51), 42 plans

**Live publish: 2026-05-26** — `mailglass` 1.2.0, `mailglass_admin` 1.2.0, `mailglass_inbound` 0.2.0 published to Hex.pm via Phase 50.5 ceremony. See `.planning/phases/50.5-v1-2-release-ceremony/50.5-RELEASE-RECORD.md`. Sandbox install proof (`mix phx.new` + `~> 1.2` / `~> 0.2` deps + `mix compile --warnings-as-errors`) passed within the 60-minute window.

**Key accomplishments (9 REQ-ID categories):**

- **TELE** (Phase 45) — `MailglassInbound.Telemetry` span surface at `[:mailglass_inbound, :ingress|route|execution|persist, *]` with PII-free whitelisted metadata; per-tenant PubSub topics via `PubSub.Topics`; never-raise `MailglassInbound.MIME` parse seam over the optional `Mailglass.OptionalDeps.GenSmtp.decode/2` (returns `{:ok, _}` or `{:error, %MIMEError{}}`); StreamData 1000-replay convergence property guarantees idempotent execution.
- **MIME** (Phase 45) — Package-local `MailglassInbound.MIMEError` defexception; depth-guarded never-raise contract verified against malformed MIME.
- **MGUN** (Phase 46) — `MailglassInbound.Ingress.Providers.Mailgun` HMAC-SHA256 ingress with `SignatureError` no-recovery contract, dual body-mime/parsed mode, fingerprint dedupe via `unique_constraint`.
- **SESI** (Phase 46) — `MailglassInbound.Ingress.Providers.SES` SNS X.509 verification + S3 fetch (SSRF-guarded); `MailglassInbound.S3Fetcher` behaviour with `ExAwsS3` + `Fake` adapters; `MailglassInbound.OptionalDeps.ExAwsS3` gateway (first optional deps since the v1.0 STACK lock; `--no-optional-deps` lane intact); `S3FetchError` transient/permanent mapping.
- **ITEST** (Phase 47) — Hex-public Testing helpers under one ExDoc group: `MailboxCase` (ExUnit case template, `async: false`, ETS sandbox), `TestAssertions` (4 matcher styles + outcome + routing + negative), `Test.Ingress` (real persist+sync-execute driver), `Fixtures` (code-built Postmark/SendGrid/Mailgun/SES-SNS payloads incl. a signed SNS minted from an ephemeral RSA-2048 keypair through the real `CertCache` — no `.eml`/`.pem` files on disk).
- **IGEN** (Phase 47) — Three Igniter generators: `mix mailglass.gen.{mailbox,inbound_router,inbound_route}` (idempotent Sourceror-zipper edits, `--dry-run` free).
- **IADM** (Phase 48) — `MailglassAdmin.InboundLive` mountable admin UI at `/inbound` (list, detail, timeline, routing-trace views; tenant-gated replay confirm modal); `MailglassAdmin.OptionalDeps.MailglassInbound` runtime gateway so admin works with or without inbound.
- **IOPS** (Phase 49) — `mix mailglass.inbound.{doctor,replay,prune}` operator tasks (three-state exit codes; `--tenant` required for replay; typed "yes" confirmation for prune; `--dry-run` / `--yes` for cron); `MailglassInbound.RateLimiter` three-bucket limiter (tenant / sender_domain / recipient); `InboundMessage.Signals` suppression-flag-only contract at `.signals.suppression_flagged` (no auto-bounce, Deviation D-49-21).
- **IDOC** (Phase 50) — Six adopter guides under `mailglass_inbound/docs/`: install, testing, operator, mailgun, ses, routing-debug; extended `mix mailglass.docs.check` to enforce all six.
- **CLOSE** (Phases 44.5 and 51) — Live `v1.0`/`v1.1` publish closeout, Phase 35 Nyquist reconciliation, branch-protection repo truth, citext race fix, boundary cleanup, and explicit WR-01..WR-06 dispositions.

**Known deferred items at close:** 1 (see `STATE.md` Deferred Items)

**Residual follow-up (non-blocking):**

- release-please-action v5 + `GITHUB_TOKEN` anti-recursion still forces `workflow_dispatch` for downstream publish fanout.
- Admin publish still needs an explicit Hex-index wait on inbound when sibling packages release in parallel.
- `SEED-003-ecosystem-integrations` remains dormant for a future milestone rather than being treated as partial `v1.2` scope.
