# Project Methodology

## Shift-Left Verification by Default

**Owner decision (D-52, 2026-10-08):** Treat human UAT as a last resort. Before presenting a GSD verification checkpoint, convert every machine-observable acceptance criterion into a deterministic test and run it. A testable criterion must not be handed back to the owner for confirmation. Record passing automation as verification evidence and do not reopen it unless the implementation or acceptance contract changes.

**Recommends:** Put each assertion at the cheapest boundary that proves the user-visible contract: unit/property tests for pure rules, ExUnit or integration tests for LiveView/server seams, Playwright for browser behavior and layout, and smoke or contract tests for host and provider boundaries. Use real controls and user-observable outcomes; include adversarial values, scope isolation, failure/empty/loading states, keyboard behavior, and relevant viewport/theme/motion variants. Prefer DOM, accessibility, layout, and geometry assertions over brittle pixel snapshots unless pixel rendering itself is the contract. Reuse the existing test stack and CI job first; add or promote a required CI lane only when recurring regression risk justifies its runtime and maintenance cost. Do not add a dependency or duplicate a test harness when the existing stack can cover the behavior.

**Apply when:** Planning, executing, reviewing, or verifying any phase. For recurring acceptance, ensure the test runs in CI and report whether that job is a blocking required check or an advisory check; do not present an advisory green as merge-blocking proof. Keep `human_needed` only for a criterion that remains irreducibly subjective or requires physical-device, legal, policy, or otherwise unavailable human judgment after reasonable automation. If a GSD workflow proposes a generic confirmation summary for criteria already covered by passing tests, record the evidence and continue without an owner checkpoint.

**Reaffirmed by the owner, 2026-10-27 (Phase 174):** Target zero human verification/UAT. Finish the automated verification and routine repairs rather than asking the owner to inspect deterministic receipts, supply a missing test descriptor, or accept avoidable UI defects. Agent visual inspection plus explicit layout/contrast/keyboard assertions can settle bounded UI review; an axe `incomplete` remains an axe `incomplete`, with supplemental proof recorded separately. A missing enforcement check is engineering work, not an owner decision.

**Prevent repeated UAT loops:** Each completed phase records the acceptance-to-test mapping, exact commands, current source identity, retained evidence, CI placement and any real limitations in its UAT/verification artifacts. Close covered rows with `source: automated`, clear stale human-needed state and route GSD to the next phase. Reopen only for a changed relevant implementation/acceptance contract or fresh failing evidence; do not rerun subjective sign-off for already-proved behavior or confuse historical evidence with current-source proof. Add recurring checks to existing CI lanes when their regression value justifies the cost; use one-time agent checks for one-time judgments. Preserve unrelated workspace edits.

**Verifier hand-off reconciliation (owner reaffirmation, 2026-11-17; Phase 183):** A verifier result of `human_needed` is a prompt to inspect the missing evidence, not an automatic owner hand-off. Before stopping, check each row against the current source, existing automated output, and available local browser/smoke tools. If an assertion is machine-observable, add or run the cheapest useful deterministic check, then record its command and current-source evidence in UAT as `source: automated` and use the shared GSD UAT predicate to clear the gate. If the candidate is not yet published, prove its source/package/generated-doc contract locally; do not publish or ask the owner to publish solely to satisfy UAT. Keep live-service behavior explicitly unobserved and move a read-only check into an existing post-publish workflow only when it has recurring value. Never claim that an external page or device was observed when it was not. Hand off only an irreducible judgment, physical/credential-bound action, legal/policy decision, or an authorization boundary that genuinely changes scope.

**Cheap checks before long runs:** Run the fastest relevant formatting, syntax, pin/manifest, and focused contract checks before a long suite, build, or browser process. Use their output to catch version, mount, endpoint, fixture, and port mismatches early. After a failure, inspect the failing case and its owned processes, fix the cause, then choose the narrowest retest that supplies useful evidence; do not rerun a full suite just to profile it.

**Budgeted candidate preflight:** Before spending a one-shot candidate or hosted allowance, preflight the exact full checkout and exercise the real production selector/entrypoint with cheap deterministic checks. Passing synthetic fixtures does not prove the production recipe or acquisition path is runnable. Preserve the owner's exact attempt, retry, cost and plan limits; this lesson grants no extra route. The [2026-11-18 handoff cross-check](research/brand-v2-adoption/SCRYPATH-HANDOFF-VERIFICATION-20261118.md) records the v2.11 evidence, token/UI coverage, Storybook boundary and open dependency follow-up.

**Judgment-tier prohibitions are not an owner hand-off (2026-10-27, Phase 175):** The GSD verifier routes every `verification: judgment` must-NOT prohibition to `human_needed` with "unverified-prohibition — human review recommended". This was the one remaining path that produced owner UAT after D-52, with eight rows in Phase 175. Copy, framing, and control prohibitions (no resend or receipt claims, no blame or policy-bypass wording, no all-clear or permanence claims, no retry pressure, no invented controls) reduce to forbidden wording or controls over a closed set of copy branches and rendered states. Author them as `verification: test` at spec/plan time. If judgment rows still appear, write a contract test that enumerates every branch and refutes each violation. Include a detector self-test against known-bad strings, and prove each prohibition red with a source mutation, then restore the source. The mutation step is required: in Phase 175 it caught a state the first pass never rendered. Template: `mailglass_admin/test/mailglass_admin/phase175_prohibition_contract_test.exs`. Then close the rows `source: automated`, run `phase uat-passed --uat-only`, and set VERIFICATION `status: passed`. Keep `judgment` only for a truly non-mechanizable constraint, and say why.

## Verification Stays Smaller Than the Product

**Diagnoses:** Milestones where checking scripts, receipts and recovery plans grow while user-visible work stops. v2.11 Phase 184 reached plan 56; an agent classed 41 of 49 stops as defects in the checking machinery. Sibling projects accrue, scrypath and threadline hit the same loop. Evidence, sources and how well each claim was checked: UI and brand lessons (`research/cross-project/UI-BRAND-LESSONS.md`, kept in the maintainer checkout until the owner reviews the quotes).

**Owner direction (2026-11-25):** The owner agreed Phase 184 was spinning its wheels and approved the recommended course correction.

**Recommends:**
- A second consecutive plan that changes only verification code or evidence stops the work: bring the owner a plain-language choice. No "proof of the proof" without a failing user-visible defect. (scrypath `BRAND-ADOPTION-PLAYBOOK.md` S22; adopted in its v1.46 GATE-02.)
- Use ordinary commits, one branch, one pull request and ordinary CI. No one-use routes, copied plan namespaces or immutable receipts as a precondition for retrying. After fixing a cause, retry. Owner approval is still required for publishing, merging and other outward or irreversible actions.
- One full gate per commit; at most two fix cycles per check, then narrow it or drop it. (playbook S23, from playstead.) Each new required check states when it will be deleted. (S26.)
- Verify only what is committed, from a clean checkout. "Preserve unrelated workspace edits" means never destroy them; it never means leaving wanted fixes outside what is verified. (threadline `RETROSPECTIVE.md:1027-1038`; playbook S25.)
- Slice UI work by one operator job, end to end: production renderer, an ordinary state and one meaningful failure or unknown, a mounted journey, then the owner reviews the running screens and one fix pass follows. Review steers design; behaviour stays automated (D-52).
- Stories call production components. Levels are Primitives, Patterns, Areas, Screens, Flows. A catalog row or story ID is not rendered evidence.
- Do not start with a coverage manifest or state grid, hash-bound screenshots, a width-by-theme matrix, a second gallery or an LLM scorer.

**Apply when:** Planning, executing, verifying or recovering any phase, and whenever a recovery plan is proposed.

## Decisive-By-Default Research Posture

**Diagnoses:** Workflows that repeatedly surface routine implementation tradeoffs to the user even when the codebase, ecosystem norms, and project goals already point to a coherent default.

**Recommends:** Research first, synthesize tradeoffs, and recommend a single coherent default that aligns with mailglass's Phoenix-first architecture, maintainer budget, principle of least surprise, and strong developer ergonomics. Default to writing the recommendation into phase context and planning artifacts without asking the user to choose among routine alternatives. Escalate only when a decision would materially alter public API, route/config contract, tenant trust boundaries, retention or audit semantics, long-term maintainer burden, or a user-visible workflow default the project owner is likely to care about directly.

**Apply when:** Any discuss, assumptions, research, or planning workflow encounters gray areas with strong ecosystem priors, existing repo patterns, or narrow contract-drift fixes where the main risk is indecision or unnecessary option sprawl rather than lack of information.

## Honest Surface Area

**Diagnoses:** Public examples, config schemas, or docs that imply a broader default behavior than runtime actually provides, or that expose speculative knobs before semantics are real and stable.

**Recommends:** Keep generated examples, config validation, and docs tightly aligned with actual runtime behavior. Prefer small honest surfaces over brochure-style comprehensiveness. Expand only when the new surface is real, documented, testable, and supportable.

**Apply when:** Working on installer output, public docs, config schemas, router macros, or any adopter-facing integration seam.

## Recommendation-First Synthesis

**Diagnoses:** Workflows that gather enough context to see the tradeoffs, but still hand the decision burden back to the user too early instead of synthesizing a coherent recommendation set.

**Recommends:** Research across local code, official docs, and strong ecosystem precedents; compare alternatives internally; then present one cohesive recommendation set that fits the project vision, maintainer budget, least-surprise UX, and long-term architecture. Prefer a single decisive recommendation over broad option menus. Shift this left in downstream workflows: default to one-shot synthesis and escalate only if the choice is likely to materially change public contract, user trust semantics, major maintainer burden, tenant-boundary guarantees, secret-handling posture, branch-protection/release posture, or other very impactful workflow behavior the project owner is especially likely to care about. When a workflow still needs to surface choices, it should present a recommended set first and treat the alternatives as exceptions to override, not as the default shape of the conversation.

**Apply when:** Discuss, assumptions, research, and planning workflows encounter multiple plausible approaches and enough evidence exists to recommend one without another interview round.

For release, upgrade, compatibility, and trust-contract phases, push this even
further left: default to one cohesive recommendation set and escalate only when
the choice is likely to materially change the public contract, irreversible
publish posture, security/trust semantics, or long-term maintainer burden.

## Compatibility Contract Ergonomics

**Diagnoses:** Compatibility, deprecation, and upgrade phases that discover
warnings-as-errors fallout, silent legacy aliases, or support-horizon ambiguity
too late, after docs and CI already disagree.

**Recommends:** For any phase that changes public contract, deprecations,
upgrade guides, release policy, or support matrix, planning should produce a
small deprecation-DX inventory before implementation starts:
- surface
- replacement
- warning channel
- `--warnings-as-errors` impact
- support-until version
- proof artifact

Prefer one canonical compatibility story, explicit support horizons, and the
narrowest honest promise that preserves a smooth upgrade path. Default to
decisive synthesis; escalate only if a choice materially changes the public
contract, long-term maintainer burden, or user trust semantics.

**Apply when:** Stability, compatibility, trust-doc, release, and upgrade
phases, especially in library work where strict CI adopters are part of the
intended audience.
