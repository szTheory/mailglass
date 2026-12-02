---
phase: "185"
slug: "password-reset-investigation-reviewed-live"
# status lifecycle: draft (seeded by plan-phase) → validated (set by validate-phase §6)
# audit-milestone §5.5 distinguishes NOT-VALIDATED (draft) from PARTIAL (validated + nyquist_compliant: false) (#2117)
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-11-25"
---

# Phase 185 — Validation Strategy

> What gets sampled while the phase runs. Source: `185-RESEARCH.md` § "Validation Architecture".
> Governing limit: `.planning/METHODOLOGY.md` § "Verification Stays Smaller Than the Product". No new
> verification script, route, receipt or matrix (ROADMAP Phase 185, success criterion 5).

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (admin), Playwright 1.65.1 (admin e2e) |
| **Config file** | `mailglass_admin/mix.exs`, `mailglass_admin/playwright.config.cjs` |
| **Quick run command** | `cd mailglass_admin && mix test test/mailglass_admin/phase182_journey_test.exs test/mailglass_admin/quick_view_projection_test.exs` |
| **Full suite command** | `cd mailglass_admin && mix verify.support_contract.admin` |
| **Toolchain** | `ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27 ASDF_NODEJS_VERSION=22.23.3` |
| **Estimated runtime** | Not measured during research |

---

## Sampling Rate

- **After every task commit:** format check, `mix mailglass_admin.assets.build --check`, then the quick run.
- **After every plan:** the full admin suite. In plan 01, also the scoped browser tests.
- **Before `/gsd-verify-work`:** pull request CI green, and the two advisory lanes (Operator Browser Gate, Demo Browser Evidence) read explicitly. Neither is part of `CI Green`.

---

## Per-Requirement Verification Map

Task IDs are set by the plans. Rows are keyed by requirement and success criterion (SC).

| Requirement / SC | Behaviour | Test type | Lane | Command | Exists | Status |
|------------------|-----------|-----------|------|---------|--------|--------|
| BRADM-01 | search, summary count, verdict, next step | ExUnit LiveView | required | quick run | ✅ | ⬜ pending |
| BRADM-01 / SC2 | same journey in a real browser: light, dark, 375px | Playwright | advisory | `npx playwright test e2e/operator.spec.js -g "password reset"` | ❌ W0 | ⬜ pending |
| SC1 | flow stories render production components: ordinary, failure, unknown; never "undetermined" | ExUnit render | required | `quick_view_projection_test.exs` | ❌ W0 (extend) | ⬜ pending |
| SC1 | story pages load at their direct links | Playwright | advisory | Demo Browser Evidence job | ✅ (extend only if cheap) | ⬜ pending |
| SC3 | owner reviews the running screens | manual by design | n/a | runbook | n/a | ⬜ pending |
| BRADM-07 / SC4 | calibrated two-judge review, served SHA after restart | ExUnit over captured files | required | `after_catalog_manifest_test.exs`, `before_catalog_manifest_test.exs` | ✅ | ⬜ pending |
| SC5 | no new verification script, route or receipt format | diff review | n/a | n/a | n/a | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] a `phase182-journey` scenario clause on the existing test-only reset endpoint in `mailglass_admin/test/support/endpoint_case.ex`
- [ ] browser journey tests appended to `mailglass_admin/e2e/operator.spec.js`
- [ ] flow and fixture assertions in `mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs`

No framework install and no new package.

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Does the investigation read well on the running screens | SC3 | Design steering by the owner; behaviour stays automated (D-52) | Runbook with full URLs; each comment recorded with its outcome; one fix pass |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all missing references
- [ ] No watch-mode flags
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
