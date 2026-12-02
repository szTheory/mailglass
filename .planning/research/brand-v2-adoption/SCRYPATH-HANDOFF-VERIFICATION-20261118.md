# Scrypath handoff cross-check — 2026-11-18

Read-only review of `/tmp/scrypath-handoff-mailglass.md`. The handoff is a lead, not authority. This note keeps only claims that affect Mailglass planning, execution, or security. Evidence grades: **V** fetched primary source or directly observed behavior, **R** repository files/history, **U** unverified.

## Confirmed for this project

### Budgeted candidate work needs real-path preflight

- **Provenance:** Scrypath handoff, 2026-11-18; corroborated by `.planning/phases/182-admin-words-and-layout-one-job-first/182-07-CHECK.md`, `.planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-04-SUMMARY.md`, and `.planning/v2.11-MILESTONE-AUDIT.md`.
- **Evidence:** R. **Result:** confirmed for this project.
- v2.11 has 24 of 29 plans complete, four blocked, and one authorized/planned. The audited candidate range is 299 commits, not about 296. Phase 182 records that a whole-checkout format preflight would have caught two failures before the single permitted candidate; it also records tool-version and case-sensitive selector failures. Phase 184-04 passed synthetic fixtures but its production acquisition selector requested a receipt that did not exist, so it stopped before candidate allocation.
- **Use in future plans:** before spending a candidate/hosted allowance, preflight the exact full checkout and exercise the real production selector/entrypoint with cheap deterministic checks. Synthetic adapters do not prove production routing. This does not relax any owner-approved attempt, retry, cost, or plan limits.

### Before-catalog rebinding caused measurable planning churn

- **Provenance:** Scrypath handoff, 2026-11-18; Git history for `.planning/research/brand-v2-adoption/before-catalog/before-9eb9dee-20261115T022124Z/superseded.json` (commits `175cc6cf`, `54f942c8`, `fb796ce5`, `d19c0c6f`, `bd9cb2bb`, `5a41d299`).
- **Evidence:** R. **Result:** six marker/rebind commits landed on 2026-11-15; confirmed.
- **Use in future plans:** evaluate context-only before-catalogs or content-hash-based marker regeneration when designing a new evidence lifecycle. That is a hypothesis, not a proven fix; preserve the current v2.11 evidence contract and source identity.

### Token parity and optional Storybook compile guards are already substantive

- **Provenance:** Scrypath handoff, 2026-11-18; `mailglass_admin/test/mailglass_admin/token_parity_test.exs`, `reference/demo_app/lib/mailglass_demo_web/router.ex`, `reference/demo_app/mix.exs`, `reference/demo_app/assets/e2e/storybook-fidelity.spec.js`, `mailglass_admin/e2e/theme-ownership.spec.js`, and `mailglass_admin/e2e/flows.spec.js`.
- **Evidence:** R. **Result:** confirmed for this project.
- Token parity uses `brandbook/tokens.json` as the oracle, checks compiled light/dark/system blocks, rejects missing/extra roles and raw slot hexes, and includes planted bad-value/provenance fixtures. Browser contracts cover computed theme colors, theme changes and navigation/reload behavior. Optional Storybook router macros test `Code.ensure_loaded?` in the macro body before quoting the import, then emit `quote(do: nil)` when absent; PhoenixStorybook is dev-only.
- **Use in future phases:** extend these existing contracts; do not budget a second palette/parity system without a concrete uncovered state.

### Storybook advisory floor is satisfied; one reference lock is not

- **Provenance:** Scrypath handoff, 2026-11-18; [GHSA-55hg-8qxv-qj4p](https://github.com/advisories/GHSA-55hg-8qxv-qj4p), [GHSA-833p-95jq-929q](https://github.com/advisories/GHSA-833p-95jq-929q), [GHSA-mrhx-6pw9-q5fh](https://github.com/advisories/GHSA-mrhx-6pw9-q5fh), [Ecto GHSA-cxjx-vmm2-qr8r](https://github.com/elixir-ecto/ecto/security/advisories/GHSA-cxjx-vmm2-qr8r), [Plug GHSA-qj4r-jh2r-rw3f](https://github.com/elixir-plug/plug/security/advisories/GHSA-qj4r-jh2r-rw3f), and repository lock/config files.
- **Evidence:** V + R. **Result:** confirmed for this project, with scope caveat.
- The three Storybook advisories are real and fixed in 1.1.0; `reference/demo_app/mix.lock` pins 1.2.0 and the dependency is `only: :dev`. Its test endpoint binds loopback with `server: false`. The Admin package does not depend on PhoenixStorybook and its `lib/` has no PhoenixStorybook module references.
- Ecto GHSA-cxjx-vmm2-qr8r affects versions before 3.14.3. Root, Admin, Inbound, and demo locks use 3.14.3, but `reference/host_app/mix.lock` still pins 3.14.0. This confirms an affected dependency artifact, not that a reachable request path exercises the vulnerable query patterns. Plug is 1.20.4 in the five Mix locks checked, which is the fixed version for the cited Plug advisory.
- The Mix Dependabot entries cover `/`, `/mailglass_admin`, and `/mailglass_inbound`; they omit `/reference/demo_app` and `/reference/host_app`. Follow-up: [reference-host Ecto and reference-app dependency coverage](../../todos/2026-11-18-reference-host-ecto-security-update.md).

## Hypotheses to test

### Alternative before-catalog identity

- **Provenance:** Scrypath handoff, 2026-11-18; six local supersession commits above.
- **Evidence:** R for churn, U for remedy. **Result:** not checkable yet.
- Try context-only or content-hash-bound before evidence only in a future evidence design review. Decide whether it preserves review lineage and avoids stale-source claims before replacing the currently approved marker policy.

### Two possible small contract gaps

- **Provenance:** Scrypath handoff, 2026-11-18; `token_parity_test.exs` and `mailglass_admin/lib/`.
- **Evidence:** R. **Result:** hypotheses, not confirmed bugs.
- No explicit retired-hex deny-list was found in the token test; first establish that a retired value can still enter current token inputs before adding one. Also, there is no test forbidding a future PhoenixStorybook reference in `mailglass_admin/lib/`, although no such reference exists now. Add either contract only if the source inventory or a recurring regression risk justifies it.

### PhoenixStorybook 1.5 story advice is version-specific

- **Provenance:** Scrypath handoff, 2026-11-18, which cites source 1.5.0; local demo lock is 1.2.0.
- **Evidence:** R. **Result:** not checkable yet for the pinned version.
- Local stories use public `:component`/`:page` story forms and ordinary `~H`; do not generalize a 1.5.0 implementation claim to this 1.2.0 project without checking the pinned source when upgrading.

## Rejected or not applicable

### The Admin Storybook route and Axe JSON are not confirmed bugs

- **Provenance:** Scrypath handoff, 2026-11-18; `mailglass_admin/lib/mailglass_admin/controllers/assets.ex`, `mailglass_admin/test/mailglass_admin/assets_test.exs`, `mailglass_admin/mix.exs`, and `mailglass_admin/test/mailglass_admin/axe_baseline_test.exs`.
- **Evidence:** R. **Result:** contradicted.
- `/dev/storybook-hooks-*` is deliberately served and asserted by an asset test; `docs/axe-baseline.json` is a documented test baseline required by coverage tests. Both are included by the package allow-list. Shipping them is confirmed behavior, but the handoff supplies no evidence that either is inert or accidental. No product bug was found here; no bug todo was opened for these claims.

### The Ubuntu 26.04 warning does not describe the current demo browser install boundary

- **Provenance:** Scrypath handoff, 2026-11-18; `reference/demo_app/Dockerfile`, `reference/demo_app/assets/package-lock.json`, `scripts/run_demo_browser_evidence.sh`, and `mailglass_admin/package-lock.json`.
- **Evidence:** R. **Result:** contradicted as a blanket recommendation for this project.
- The demo browser is Playwright 1.60.0, but it is installed inside a pinned Debian Bookworm Docker image, not on the floating Actions host. The Admin browser uses 1.65.1. No current Mailglass failure on Ubuntu 26.04 was established; do not pin all workflows to 24.04 based on the handoff alone.

### Several survey claims have no Mailglass evidence

- **Provenance:** Scrypath handoff, 2026-11-18.
- **Evidence:** R/U. **Result:** mixed: contradicted for the commit count and stall framing; not checkable yet for the judge-run cost, action-pin parser, and repository-default permission claims; contradicted for the cloak dependency applicability.
- “About 296 commits” is stale/inexact: the audit records 299 for the candidate range. The current state is not an unrecorded stall: `.planning/STATE.md` and the milestone audit explicitly record blocked plans and gaps. No local evidence was found for the claimed ~45 judge runs per bundle, for a local `action-pins` checker with the described parser bug, or for repository-level default workflow permissions; do not carry those counts/configuration claims into plans. The claims about `cloak`/`cloak_ecto` do not apply because neither package appears in the checked lockfiles.
