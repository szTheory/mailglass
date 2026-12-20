# Phase 184: Close Admin and docs browser evidence gaps - Discussion Log

> **Audit trail only.** Decisions are captured in `184-CONTEXT.md`.

**Date:** 2026-11-18
**Phase:** 184-Close Admin and docs browser evidence gaps
**Areas discussed:** Candidate route, browser/runtime strategy, scope and stops

---

## Candidate route

| Option | Description | Selected |
|--------|-------------|----------|
| Up to three gap plans | Separate plans for several existing phases | |
| One scoped closure plan | One Phase 184 plan and one new candidate route | ✓ |
| Preserve the cap | Leave the observed code and evidence gaps open | |

**Owner's choice:** Authorize scoped candidate route and follow the recommendation.
**Notes:** Exactly one Phase 184 plan; keep Phase 182-07 blocked and unchanged.

## Browser/runtime strategy

| Option | Description | Selected |
|--------|-------------|----------|
| Add or update dependencies and browser images | Expand package/runtime surface | |
| Reuse pinned browsers and fix runtime seams | Keep versions and use existing Docker browser path | ✓ |
| Skip browser evidence | Leave current journey and same-output contracts unverified | |

**Owner's choice:** Follow the recommended bounded route.
**Notes:** Diagnose preview target creation without retries or weakened assertions; use supported Node for the Admin runner; preserve Phase 174's Node 18 / Playwright 1.60 contract.

## Scope and stops

**Selected:** One exact-SHA hosted dispatch, only after local preflights. Require all CI gates, formal cost receipt, test-count match, and +5 minute wall / +10 minute runner ceilings before preview. Preserve the favicon recapture stop and prohibit merge, release, deploy, tag, or archive.

## The agent's discretion

Select the smallest code and workflow changes that satisfy the approved boundaries and existing project patterns.

## Deferred ideas

None.

## Recovery authorization after the 184-01 stop

**Date:** 2026-11-18

**Owner's choice:** Follow the recovery recommendation and authorize one additional Phase 184 plan and fresh candidate route.

**Scope:** Add plan 184-02 only, increasing the v2.11 cap from 25 to 26. First create/test the evidence verifier, capture complete baselines, and prove a no-install/no-pull candidate-owned read-only dependency snapshot. Then allow one exact-SHA push and dispatch, with the existing +5 minute wall / +10 minute runner ceilings and preview only if all phase gates pass.

**Stops preserved:** Do not retry or change the 184-01 route; no further plan/route, retry/rerun, cost overage, favicon capture, Phase 182-07 reopening, owner-WIP edits, or owner-demo disturbance.

## Authorization for candidate-absent verifier repair

**Date:** 2026-11-18

**Owner's choice:** Authorize one new, narrowly scoped Phase 184 plan to fix and verify the candidate-absent `verify-all` defect reported by plan 184-02.

**Scope:** Add plan 184-03 only, raising the v2.11 cap from 26 to 27. Use retained helper/test sources in an isolated temporary work area and a synthetic local lifecycle fixture. Verify `verify-all` after the synthetic candidate has been removed. Preserve the 184-02 failure copies and receipts byte-for-byte.

**Stops preserved:** This authorization does not include real dependency snapshots, Mix, source/product repairs, browser or container launches, push, dispatch, CI, preview, or a new exact-candidate route. Plan 184-02 remains consumed; no further plan expansion is authorized.

## Authorization for one fresh bounded candidate route

**Date:** 2026-11-18

**Owner's choice:** Follow the recommendation to raise the cap by one and close the remaining Admin/docs evidence gaps through one fresh scoped plan and candidate route.

**Scope:** Add plan 184-04 only, raising the v2.11 cap from 27 to 28. Start from exact base `a295e9a950e14d7ce3ec9456f31fbda864933580` / tree `55274beccd045fff361aead1732b14e5e00d587f`. Allow one candidate branch push, one exact-SHA workflow dispatch, and one conditional isolated preview/review after all existing checks and the formal cost gate pass. Use fresh complete route baselines and a route-specific verifier; the 184-03 synthetic helper is not proof for the new route.

**Stops preserved:** No retries/reruns or second route; +5-minute wall / +10-runner ceilings; no package/browser install or image pull; preserve Phase 182-07 and favicon stops, owner WIP, owner-demo services, and the occupied one-open-PR limit; no main push, PR creation/modification, merge, release, deploy, publication, archive, or tag. Failed or ambiguous gates block later effects; exact task-owned cleanup remains required.

## Authorization for production-path repair and one fresh route

**Date:** 2026-11-18

**Owner's choice:** Follow the synthesized recommendation after plan 184-04 stopped before candidate allocation.

**Scope:** Authorize exactly plan 184-05, increasing the v2.11 cap from 28 to 29, and at most one fresh candidate route. Preserve the exact base/tree from D-19 but use a fresh route branch, root, verifier, and evidence namespace. Fix lazy recipe selection in a fresh copy of the controller and test the default production selector plus acquisition entrypoint offline. Before candidate allocation, prove every required route stage has a real executable path and fail-closed attempt/cleanup handling; fixture-only stages do not pass. If any required path or gate fails, stop before allocation and do not retry.

**Stops preserved:** Plan 184-04 remains consumed and immutable. Preserve the exact base/tree, +5-minute wall / +10-runner limits, no retry/rerun, no install/image pull, Phase 182-07 and favicon source-hash stops, owner WIP, owner-demo services, occupied PR limit, and no main push, PR changes, merge, release, deploy, publication, archive, or tag. D-20 records the complete boundary; it supersedes D-19 only for the plan cap and availability of this separate route.

## Authorization for the Plug lock/security recovery route

**Date:** 2026-11-19

**Owner's choice:** Follow the recommendation to prepare one narrow, fresh route using the existing lock-only update as source material.

**Scope:** Authorize exactly plan 184-06, increasing the v2.11 cap from 29 to 30, and at most one exact-candidate route. Current remote `main` was observed at `c94fcdda32c73c93628b840f0b6b9feafe43cb17`. The existing lock-only commit `32dba23e97afe964e6e763c35288df69b71f223e` is 295 commits ahead of that base and must not be promoted directly; apply only its reviewed lockfile changes in a fresh isolated checkout of current `main`. Require Plug 1.20.4 or later in all five workspaces, inspect resolver changes, and exclude major `idna` 8 absent compatibility evidence. Cheap static preflight, dependency isolation, one push/dispatch, browser/count/cost gates, conditional preview, zero retries and the existing resource limits remain mandatory. This plan can diagnose/resolve dependency CI but cannot claim that the Admin journey or same-output docs browser requirements are closed without their own observed evidence.

**Stops preserved:** Plan 184-05 remains consumed. Keep #325 unchanged and do not create or modify a PR while it is open. Preserve owner WIP, owner-demo services, Phase 182-07 and favicon stops, +5-minute wall / +10-runner ceilings, no installs/image pulls, no main push, merge, release, deployment, publication, archive, or tag. One additional route only; no retry/rerun. D-21 supersedes D-20 only for the plan cap and separate route authorization.

## Source ancestry correction for the authorized route

**Date:** 2026-11-19

**Evidence:** A direct read of `refs/heads/main` reports `b0b9cf0dd65aa3547b746fc0134e77e1777dd4e2` / tree `65a42e9236abbdb2c578a973cb3595990bce2951`; #325's base remains `c94fcdda32c73c93628b840f0b6b9feafe43cb17`. The approved candidate `a295e9a950e14d7ce3ec9456f31fbda864933580` / tree `55274beccd045fff361aead1732b14e5e00d587f` is a separate descendant of c94 with the Phase 184 candidate work. The lock-only commit `32dba23e97afe964e6e763c35288df69b71f223e` is its ancestor, and no lockfiles change between 32dba and a295. The candidate includes Plug 1.20.4 and telemetry 1.4.3 in all five workspaces, Demo Bandit 1.15.0, and Host plug_crypto 2.2.1.

**Plan adjustment:** Build one fresh isolated route from reauthenticated a295 (not c94/current main alone), preserving its product source and already-reviewed lock updates. Reuse the 184-05 controller logic only in a fresh 184-06 namespace; do not reuse receipts, counters, roots, or the old branch tip. Do not transplant broad owner WIP or unrelated main changes; the b0b9 action-pin is unnecessary unless the exact push/dispatch path proves it is used. Cheaply verify base/tree, file scope, dependency versions, and route readiness before Mix/browser/hosted effects. This corrects the source-base assumption in D-21 without expanding its one-plan/one-route authorization or relaxing any gate. The one-open-PR rule still forbids changes to #325.


## Authorization for one additional offline snapshot preparation

**Date:** 2026-11-19

**Owner's choice:** Follow the recommended path after the D-23 preparation was cleaned without an eligible handoff.

**Scope:** Authorize one additional, nonrenewable offline preparation (D-24) from the existing sealed a295 five-lock proof, using a fresh preparation namespace and marker. This does not add a plan or candidate route and does not consume or expand the existing one-route, one-push, one-dispatch, or conditional-preview limits.

**Order and limits:** First build and independently verify a fresh candidate-free route controller, current same-job Node 22 evidence, exact script/mount/argv fixtures, and a disposable snapshot-handoff path. If any prerequisite fails, leave the D-24 marker absent. If eligible, use only already-cached Hex archives; do not repeat the GitHub ref/tree/blob/lock preflight, download packages, run `mix deps.get`, install packages, edit workflow/owner WIP, or change dependency versions. Keep both D-23 ledgers immutable. Any real D-24 snapshot transfer must use an authenticated post-prep offer and ownership receipt; the active route finalizer reconciles both custody ledgers. Preserve #325, the Phase 182-07 and favicon stops, zero retries, resource/time limits, and all prohibitions on merge/release/deployment/archive/tag.


## Phase 184-06 candidate-free readiness stop

**Date:** 2026-11-19

**Observed:** The one bounded read-only query for the latest Demo job log (run `44437512978`, job `135270042393`) returned truncated output; no complete raw log or request receipt was retained. The historical Node proof is from run `44261984013` and does not satisfy the current same-job image/runtime/mount gate. The fresh candidate-free route controller and handoff readiness are incomplete.

**Disposition:** Do not repeat the query under the current one-query limit. D-24 is authorized but unspent; its marker and scratch root are absent. The candidate route, push, dispatch, preview and review remain unspent. Preserve all prior limits and stops. See `184-06-D24-READINESS-STOP.md` and `184-06-route-ready-retained/production-readiness.json`.

## Authorization for one final gap-closure plan and route

**Date:** 2026-11-19

**Owner's choice:** Follow the recommendation to add one scoped Phase 184 plan and one bounded candidate route.

**Scope:** Authorize plan 184-07 and at most one fresh exact-candidate route from the approved a295 source, raising the v2.11 cap from 30 to 31. This supersedes earlier no-more-plan wording only for 184-07.

**Stops preserved:** D-24 remains consumed and nonrenewable; this decision does not authorize a new dependency snapshot prep or use of owner dependencies under D-15. All prior source, cost, retry, PR, owner-WIP, Phase 182-07, favicon, and no-merge/release/deployment/archive/tag limits remain. If candidate-owned snapshots are absent, stop before Mix and hosted work without consuming the route.

## Plan 184-07 preflight disposition

**Date:** 2026-11-19

The plan review corrected the docs-container input contract, evidence-output list, and cheap-check order. Before source edits or Mix, the candidate must have authorized candidate-owned read-only dependency snapshots under D-15. D-24's retained ledger proves its four snapshots were removed, and the fresh candidate root is absent. Owner dependency directories exist but cannot be used under D-15. No new preparation was authorized at that checkpoint, so 184-07 stopped before Mix and hosted effects. Its route allowance remained unspent; no source, browser, GitHub, preview, PR, or product effect occurred. D-26 below supersedes that blocked preparation status.

## Authorization for one fresh candidate-only dependency preparation

**Date:** 2026-11-19

**Owner's choice:** Authorize one new cached-only candidate snapshot preparation so the already-approved 184-07 route can proceed.

**Scope:** One fresh dependency snapshot preparation under plan 184-07, using already-cached Hex archives and the previously sealed a295 five-lock proof. It adds no plan or route, and D-24 remains consumed.

**Stops preserved:** Do not use D-24 snapshots, markers, ledgers, or preparation outputs, or owner dependency trees. No network, downloads, installs, `mix deps.get`, image pulls, or source-preflight replay. Verify lock checksums, extraction safety, complete inventories, read-only snapshot permissions, owner isolation, and candidate-owned build paths. Clean only the new preparation's resources on any stop; retain the existing one-push/one-dispatch/conditional-preview limits.


## Authorization for one new browser-failure gap plan and route

**Date:** 2026-11-19

**Owner's choice:** Continue in this context with one new plan and route beyond the exhausted cap, based on the preserved 184-07 patch.

**Scope:** Authorize exactly plan 184-08, raising the v2.11 cap from 31 to 32, and one fresh exact-candidate route. Diagnose the final 184-07 exit-134 failure before any integrated browser invocation; do not rerun the 184-07 one-shot check. Use a fresh route namespace and the a295 source/tree plus the hash-verified 184-07 patch. One fresh candidate-owned cached-only dependency prep is permitted if Mix is needed, without network, download, install, image pull, or shared owner dependency use. Route execution may include at most one candidate push and exact-SHA dispatch, plus the conditional preview/review only after inherited CI, browser, count, privacy, and +5/+10 cost gates pass.

**Stops preserved:** Do not reuse 184-07 temporary resources or receipts; no retry/rerun within the new route; keep #325, owner WIP, owner-demo services, Phase 182-07 and favicon stops unchanged. No PR mutation, main push, merge, release, deployment, publication, tag, or archive.

## Authorization for one final dependency and evidence route

**Date:** 2026-11-19

**Owner's choice:** Follow the recommendation to add one scoped gap-closure plan and one fresh exact-candidate route.

**Scope:** Authorize exactly plan 184-09, raising the v2.11 cap from 32 to 33, and one fresh route based on sealed a295 plus the hash-verified patch from 184-08. Refresh only existing Swoosh/idna packages in all five locks (target Swoosh 1.30.0 and idna 8.0.0), with focused compatibility checks and no new dependency. This narrowly permits retrieving those package releases and resolver metadata; all other dependencies come from verified candidate-owned caches. Fix the Leex compilation write failure through a candidate-owned writable build view while keeping canonical snapshots read-only. Include only minimal formatter corrections for the two 184-08 findings if they still fail the whole-checkout check. Add the deterministic test for the already-open concurrent-render verdict/cause-isolation row if it remains open in the sealed candidate; this does not reopen Phase 182-07. Use fresh route evidence and counters.

**Stops preserved:** One candidate push and exact-SHA dispatch maximum; same-output docs browser evidence uses only the existing pinned image and does not add a browser install/image pull or broaden the required CI graph. Loopback preview and reviews only after all inherited CI, browser, artifact/count, privacy and +5/+10 cost gates pass. No retries, PR changes, merge, release, deployment, publication, archive, or tag. Keep #325, owner WIP and demo services, Phase 182-07 and favicon stops unchanged. A failed or ambiguous gate ends this route without retry.

## Pre-allocation security-scope clarification

The candidate-free advisory readback found pre-existing Mint 1.8.0 and Req 0.5.18 findings in `reference/demo_app` and `reference/host_app`, plus other Host-only advisories. The required production Hex Audit scans Core/Admin/Inbound, which are the D-28 security gate. Source/config review found the planned Demo path uses the fake mail adapter with Swoosh's HTTP API client disabled, and no direct Req/Mint calls in the planned Demo/Host journeys. D-28 does not authorize a broader reference-package refresh. Keep the five-lock integrity and no-new-advisory checks; require the established production audit to pass; retain the existing Demo/Host findings as explicitly unresolved carry-forward evidence. Do not describe those reference locks as clean or as accepted risk. Route remains unallocated until this clarification passes independent plan review.

## Authorization for the Hex registry cache repair

**Date:** 2026-11-19

**Owner's choice:** Authorize the recommended narrow follow-up plan and one fresh route after the 184-09 route stopped at Core's offline resolver.

**Scope:** Authorize exactly plan 184-10, raising the v2.11 cap from 33 to 34, and one fresh candidate route. Correct the route controller to copy the existing Hex `cache.bin` schema 5 instead of `cache.ets` schema 3. Candidate-free checks must verify all 124 exact locked archive version/checksum records and exercise Hex 2.6.0's real offline open/prefetch path with the route's exact repo URL against a disposable copy; a repo URL mismatch can purge records. The observed local schema 5 cache contains the required records. If schema, repo identity, record or byte checks fail, stop before allocation. If they pass, one fresh offline candidate route may resume the already-authorized D-28 package, local, hosted, cost and conditional-preview gates.

**Stops preserved:** No network cache hydration, new dependency, unrelated package upgrade, resolver/check retry, or reopening of the 184-09 route. Preserve D-28's exact candidate source/patch and Swoosh/idna limits; #325, Phase 182-07, favicon, owner WIP, owner-demo services, privacy, +5/+10, single push/dispatch, preview-after-gates and all no-merge/release/deploy/publish/archive/tag rules. No further plan or route after 184-10.

## One fresh recovery route after Plan 184-25

**Date:** 2026-11-21

**Owner's direction:** Cut losses, route around the obstacle, replan and follow the recovery recommendation.

**Scope:** D-47 authorizes exactly Plan 184-26 and one fresh route, increasing the v2.11 plan inventory from 50 to 51. It supersedes D-46 only for this scope. Plan 184-25 remains immutable and terminal; do not reuse its route namespace or retry its selectors. In fresh controller and independent verifier code, map only the documented `missing` state to the canonical `absent` manifest shape with explicit null size/hash; `file` requires exact size/hash; reject other states. Add cheap fixtures against both independent implementations for matching absent records, unknown states, malformed rows, and a path that appears after capture. Run those before the one full offline suite and candidate-free proof.

**Stops and effects:** Carry forward D-46's exact source/tree/patch and all bounded local, Node, Docker, candidate, hosted CI, cost, preview, privacy and exact cleanup limits. Allocate fresh Plan26 receipts, baseline, branch, route roots, project/task labels and source seal. A failure or uncertainty consumes Plan26; no retry/Plan27. Preserve 14/27 acceptance, owner WIP/demo, #325, Phase 182-07 and favicon stops; no PR mutation, main push, merge, release, deployment, publication, tag or archive. Inspect CI efficiency only if CI actually runs.

## One fresh recovery route after Plan 184-26

**Date:** 2026-11-21

**Owner's direction:** The milestone must be finished; explain the route limit plainly and keep moving with the concrete repair.

**Scope:** D-48 authorizes exactly Plan 184-27 and at most one fresh route, increasing the v2.11 plan inventory from 51 to 52. It supersedes D-47 only for this scope. Plan 184-26 remains immutable and terminal. Fix its orphaned duplicate test block and the independent verifier's path-base mismatch for pre-initialization evidence. Also fix the dependent invalid `controller.entryCount` read, missing validated-manifest return needed by seal validation, and mismatched selector-claim path basis. Run `node --check` on every new JavaScript file before any test. Independently review fresh source, then exercise both path forms, traversal rejection, return contracts and the Plan26 captured stop as inert fixture data. No Plan26 artifact is reopened.

**Stops and effects:** Carry forward the exact source/tree/patch plus all existing local, Node, Docker, candidate, hosted CI, privacy, cost, preview and cleanup limits. Use fresh Plan27 names, roots, project/task labels, custody, evidence and branch. First failure or uncertainty consumes the route; no retry or Plan28. Preserve the 14/27 audit, owner WIP/demo, #325, Phase 182-07 and favicon stops; no PR mutation, main push, merge, release, deployment, publication, tag or archive. Evaluate CI timing only if a CI run actually happens.

## One fresh bounded route after Plan 184-27

**Date:** 2026-11-21

**Owner's direction:** Finish v2.11, cut losses on the failed attempt, adjust the gameplan, and follow the recommended recovery. The owner had already authorized a new scope and said not to keep spinning on the old route.

**Scope:** D-49 authorizes exactly Plan 184-28 and at most one fresh candidate route, increasing the v2.11 plan inventory from 52 to 53. Plan27 remains immutable. In fresh files, fix the `path` shadow, make both independent validators handle the actual TAP-on-stdout/empty-stderr stop with exact command/status/TAP binding, preserve strict stderr checks for stderr failures, and fix the Python recorder's missing `sys` import. Add truthful positive and tamper fixtures for both validators. Allow at most three local-only correction cycles, then one full offline fixture suite and candidate-free admission before any live route effect.

**Stops and effects:** Carry forward D-46's exact source/tree/patch and all existing Node, Docker, candidate, hosted CI, privacy, cost, preview and cleanup limits, using entirely fresh Plan28 evidence, baselines, roots, branch and labels. No route selector, Node acquisition, Docker, candidate, push, CI or preview during local correction cycles. Once the one route starts, its first failed or uncertain gate consumes it; no retry. Preserve the 14/27 audit, #325, owner WIP/demo, Phase 182-07 and favicon stops, zero human UAT, and all prohibitions on PR mutation, main push, merge, release, deployment, publication, tag and archive. Review CI efficiency only after an observed run. Historical Docker Desktop attribution remains unresolved and does not block a new isolated task.
## One follow-up safety plan after Plan 184-28

**Date:** 2026-11-21

**Owner's direction:** Finish v2.11, adjust the gameplan as needed, and proceed with a new scope rather than keep retrying a failed route.

**Scope:** D-50 authorizes exactly one follow-up plan, 184-29. Plan 184-28 is terminal and immutable. Its one candidate route never started, so transfer the same at-most-one route allowance from D-49 without increasing the cumulative route count. Fix the confirmed `prepareRoute()` bypass by requiring the independently verified candidate-free stage and its exact report/verifier-receipt hashes, validating report identity and required claims, and rejecting forged/minimal reports before root creation. Add an adversarial allocation fixture. Also make the terminal reader independently replay the source-review stop that Plan28 could not verify. Use fresh Plan29 evidence and route identity; Plan28 files are reference-only. At most two local correction cycles, then one full offline suite and one candidate-free admission. No selector or live effect before independent admission.

**Stops and effects:** Carry forward D-46's exact candidate, source/tree/patch, privacy, cost, hosted, preview and cleanup limits. The route allowance remains at most one for the whole recovery and has not yet been used. Use fresh `phase184-29` project/task labels and task-specific roots. Stop after two failed/uncertain local cycles; the first failed/uncertain live route gate consumes the one route. Preserve all prior stops, owner WIP/demo, #325, Phase 182-07, favicon, and the 14/27 audit. No extra CI for profiling; inspect CI/CD timing only if an actual workflow runs. No retries, PR mutation, main push, merge, release, deployment, publication, tag, archive, or owner-checkout commits.

## One recovery plan after the Plan 184-29 invocation error

**Date:** 2026-11-21

**Owner's choice:** The owner replied “yes” to the recommendation for a fresh recovery scope, with the existing one-route maximum and independent proof required before route use.

**Scope:** D-51 authorizes exactly one fresh Phase 184 plan, 184-30, carrying forward the same cumulative maximum of one candidate route. The plan re-verifies all thirteen open BRADM/BRDOC rows: first recheck the ten source-level rows cheaply and add a focused check for the still-unverified concurrent-render behavior; then use the sole candidate route for BRADM-01, BRADM-07 and BRDOC-02 only after independent candidate-free proof. Keep 14/27 unchanged through separate independent verification and report-only reconciliation.

**Recovery and stops:** Plan29 is terminal; preserve its invocation failure and unverified one-time capture as history. Use fresh Plan30 sources, custody, cycle records, route identity and terminal evidence. Check the pinned Node and cycle environment before launching a recorder child. Honor the plan's exact maximum of two correction cycles; diagnose a first-cycle failure and use a fresh second cycle only if the plan allows it. Capture the final result once, at closeout, with an independently verifiable pre-init or route record. Carry forward D-46's candidate, privacy, hosted CI, cost, preview and cleanup limits; do not add dependencies, unrelated changes, a second route, or owner-checkout commits. Docker is not used for preflight and, if reached, follows the full baseline, Mailglass labels and task-only cleanup rules. Review CI timings only when an actual CI run occurs; do not add profiling runs.
## One replacement recovery plan after Plan 184-34

**Date:** 2026-11-22

**Owner's direction:** Follow the recommendation for one replacement plan focused on Plan34's two offline fixture failures, with at most one D-46 route if all offline gates pass.

**Scope:** D-58 authorizes exactly Plan 184-35, increasing the v2.11 inventory from 59 to 60, and at most one fresh D-46 candidate route after the full offline proof. Plan34 remains terminal and immutable. Plan35 must repair the synthetic asdf executable identity fixture and the missing authenticated baseline fixture for pinned-Python handoff. It must retain the existing fail-closed manager, baseline, interpreter, and environment checks.

**Stops:** Use fresh Plan35 sources, reservation, baseline, route identity, and evidence. Permit at most two private pre-freeze syntax/focused-fixture cycles, with one correction cycle only for a diagnosed in-scope failure; after freeze, any failure or uncertainty stops without edits or retry. The route remains conditional on frozen cheap checks, independent source review, the sealed offline suite, and candidate-free admission. If Plan35 halts, no further plan or route is authorized. Preserve the 14/27 audit, owner WIP/demo, #325, Phase 182-07, favicon stop, historical Docker attribution, privacy, exact cost/resource limits, and no-merge/release/deploy/publish/archive restrictions.

## Final recovery plan after Plan 184-35

**Date:** 2026-11-22

**Owner's direction:** Authorize one final Plan36 for the wrapped-error assertion and remaining baseline negatives, with at most one D-46 route only if every offline gate passes.

**Scope:** D-59 authorizes exactly Plan 184-36, increasing the v2.11 inventory from 60 to 61. Plan35 remains terminal. Plan36 must match the recorder's actual fail-closed wrapper in the missing-baseline negative test, then verify the changed/misbound negative cases while preserving the real baseline guard and positive pinned-Python handoff.

**Stops:** Use fresh Plan36 sources and evidence. Run syntax and focused baseline fixtures once before reservation; any failure stops with no retry. If green, freeze once and run the ordered cheap checks, independent source review, sealed offline suite, and candidate-free admission. At most one D-46 route follows only if every offline gate passes. If Plan36 halts, no further plan or route is authorized. Preserve 14/27, owner WIP/demo, #325, Phase 182-07, favicon and historical Docker stops, exact privacy/cost/resource limits, and no merge/release/deploy/publish/archive.

## One recovery plan after the Plan 184-36 halt

**Date:** 2026-11-22

**Owner's direction:** Take a step back, sanity-check the approach, and follow the evidence-based recommendation.

**Scope:** D-60 authorizes exactly one fresh Plan 184-37, increasing the v2.11 inventory from 61 to 62, and at most one fresh D-46 route if every offline gate passes. Plan36 remains terminal and immutable. The forensic review found (1) asdf 0.16.4 prints a header plus one valid selection row, while both Plan36 parsers counted both lines as data; (2) Plan36's successful asdf-manager-identity metadata event has no child-process receipt, but the generic verifier treated every such row as an untrusted failed-stop event. Plan37 must cover the actual captured output and the complete stop event through both terminal and outbound verification before any reservation.

**Stops:** Use fresh Plan37 sources, fixtures and evidence. Run the six source syntax checks and production-shaped focused fixture suite once before reservation; any failure or uncertainty stops with no retry. If it passes, reserve once, freeze once, then run the ordered cheap checks, independent source review, sealed offline suite, and candidate-free admission once each. At most one inherited D-46 route follows only after every offline gate passes. If Plan37 halts, no further plan or route is authorized. Preserve 14/27, owner WIP/demo, #325, Phase 182-07, favicon and historical Docker stops; retain exact privacy/cost/resource limits and no merge/release/deploy/publish/archive. Review CI timing only if a workflow actually runs; do not profile it with additional runs.

## D-64 continuation after Plan47's private source-row stop

**Date:** 2026-11-23

The fourth Plan47 private cycle stopped after seven of ten source rows passed. Read-only review confirmed that the three expected fragments did not match valid approved source. Plan48 uses the rendered mailer test's real assertions, the exact favicon producer JSON fields and snapshot relationship, and the independent package pre-publish and trademark announcement checks. Its private fixtures retain the negative cases. The unexecuted Plan47 draft remains historical.

D-64 already covers fresh scoped recovery and the conditional D-46 route. Plan48 must prove the complete source-row CLI and offline admission before that route can proceed. Independent Plan49 owns acceptance and any eligible local archive. The milestone remains at 14/27.

## D-64 continuation after Plan48's private fixture stop

**Date:** 2026-11-23

Plan48's second derivation passed, but the first Admin negative retained the required substring and stopped the fixture gate. Its exact retained receipt binds the source for history. Plan49 checks all altered responses before dispatch, restricts the fixture adapter to the approved patch and required ancestry metadata, and fixes the focused TAP consumer paths. It keeps the ten source rows, existing favicon stop and independent admission prerequisites. Plan50 owns the final reconciliation and any eligible local archive. No owner action is needed for the approved continuation.


## D-65 — Fresh Plan54 recovery after the Plan53 source-review stop

**Date:** 2026-11-24

The owner authorized continued autonomous recovery and directed us to stop repeating attempts that do not address the observed failure. Plan53’s terminal verifier confirmed a candidate-free stop at independent source review. The exact cause is that Node’s `sourceFiles()` omitted `184-53-preflight.py`, while the reviewer and independent Python verifier required the ordered eight-file set. Three independent reviews confirmed the mismatch and recommended deriving the snapshot from the reviewed-source list and adding pre-reservation parity and positive/negative validator checks.

Authorize Plan184-54 in a fresh namespace and one conditional inherited route only if its local, review, cost, privacy, and admission gates pass. Keep Plan53 evidence immutable; replace its source-review receipt with a new exact-source review. No recovery of the Docker Desktop deletion receipt is required before this isolated task. Preserve the historical unknown attribution; use a fresh labeled baseline if Docker is needed. Continue the milestone beyond this plan if another concrete gate fails, using a fresh diagnosis and plan within the owner’s standing direction. No merge, release, deployment, publication, tag, or archive is authorized.

**Bounded finalization authorized by the owner on 2026-11-24:** After two private proof cycles and review of the exact Plan54 source, use one final private proof cycle to add the recorder's ordered source-list parity check, correct the eight-file diagnostic, and clarify the D-46 conditional Node/Playwright acquisition wording. Do not expand functional scope. Preserve both earlier cycle results; if the final cycle fails or another issue appears, stop without further edits or retries. Add `status: halted` canonical summaries for already-spent Plans48 and 53 so GSD will not route back into them; keep each original terminal report and evidence unchanged. The existing single conditional D-46 route and all of its limits remain unchanged.

**Cycle03 invocation correction:** The first `check-port` invocation stopped at `empty_before_check_port` because the outer shell created `check-port.stdout.bin` and `check-port.stderr.bin` inside the cycle root before launching the preflight. No source manifest, test, reservation, or route effect was created. The 208-byte stderr is preserved at `/private/tmp/mailglass-phase184-54-private-cycle-03-2zyq94p8-attempt-01/stderr.bin` (SHA-256 `02ecf7989867c1f953a7de4d4934de24dcc0188563dcc876e5a0e75d45d83d0b`); its captured invocation and empty stdout are beside it. The Plan54 plan allows exactly one corrected invocation when this specific root-content setup error occurs before manifest creation; all output is now captured outside the private root. No source changes or further retries are authorized.

## D-66 continuation after Plan54's route-security review stop

Plan54 is terminal and immutable. Its private proof passed 8 fast checks, 37 Python checks, and 35 Node checks, but independent code/security reviewers found four blockers before reservation: curl inherited configuration and lacked a transfer-time cap; Docker pull/preview used ambient context rather than the inventoried daemon; workflow dispatch selected a mutable branch; and Python output containment accepted `..`. Details are in `184-54-SUMMARY.md`; official sources are in `.planning/research/brand-v2-adoption/PHASE-184-55-ROUTE-SECURITY-SOURCES.md`.

**Scope:** Continue under the owner's standing authorization with a fresh Plan55 namespace and up to two isolated pre-freeze correction cycles. Fix all four with direct regressions. Keep the existing D-46 candidate patch unchanged and add a separate hash-bound `ci:` commit limited to `.github/workflows/ci.yml`: optional `candidate_sha`, validated against `github.sha` in the existing root `changes` job before checkout. The route passes the reviewed SHA. All costly jobs stay behind `changes`; legacy dispatch with no pin keeps its current behavior. This adds no job, dependency, cache, or profiling run. Use curl >=8.4.0, `-q` first, streaming `--max-filesize`, no redirect/retry, and a loopback-only unknown-length transfer test. Pass captured Docker context explicitly on every CLI call and compare active context, endpoint settings, and daemon ID before/after mutations. Resolve paths and require a strict descendant; test traversal and symlink escape.

Run syntax and focused fixtures first, then exact-source code/security reviews, then the longer offline suite and candidate-free admission. If review findings require edits, use only remaining pre-freeze cycles in fresh roots and re-review changed bytes. No Docker mutation, external network, GitHub, candidate, push, or hosted CI during private proof; the narrow D-66 read-only baseline amendment below applies. At most one inherited D-46 push, one dispatch, and one isolated loopback preview after all gates. Review the existing telemetry after every actual CI/CD run, including a guard-stop run; do not run CI to profile. Preserve 14/27 and all privacy, cost, owner-demo, Phase 182-07, favicon, historical Docker, and no-merge/release/deploy/publish/tag/archive boundaries.

### D-66 amendment — exact pinned Docker output fixture

The current project-wide instructions require production parsers to be exercised on captured output from the exact pinned tool before a one-use reservation. Plan16 contains real Docker inventory output, but its retained evidence does not authenticate the exact Docker and Compose binaries Plan55 will pin. Amend D-66 narrowly: after cheap checks and exact-source reviews pass, allow one complete read-only Docker baseline during private proof, before reservation. Capture the pinned binary paths, hashes, versions, Compose version, context discovery, endpoint config, daemon identity, and complete raw output; run the production parser over those exact bytes before reservation. Inspect context metadata locally and query the daemon only for a local Docker Desktop Unix socket; stop before daemon access for SSH, TCP, remote, or unknown endpoints, without switching contexts or launching Desktop. The probe creates and removes no resource and authorizes no route effect. If Docker is unavailable, stop before reservation. After admission, take exactly one fresh complete labeled ownership baseline at the start of D-46's image/capacity stage, before image selection and any possible pull. Do not take a duplicate pre-preview baseline. Use the route's existing post-use inventories for cleanup and stop if an unrelated change has uncertain attribution. All other D-66 restrictions remain unchanged.
