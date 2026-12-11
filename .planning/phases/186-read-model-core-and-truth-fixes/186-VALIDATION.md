---
phase: "186"
slug: read-model-core-and-truth-fixes
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-10"
---

# Phase 186 — Validation Strategy

> Per-phase validation contract. Source: `186-RESEARCH.md` § Validation Architecture.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (Elixir 1.18.4-otp-27), `Mailglass.DataCase` |
| **Config file** | `test/test_helper.exs`, `config/test.exs` |
| **Quick run command** | `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27; mix test test/mailglass/operator/delivery_absence_test.exs --seed 0` |
| **Full suite command** | `mix test --warnings-as-errors --exclude flaky --exclude migration_roundtrip` |
| **Estimated runtime** | quick ~10 s; full per `verify.cold_start` |

## Sampling Rate

- **After every task commit:** the touched test file, `mix format --check-formatted`, `mix credo --strict <changed files>`
- **After every plan wave:** `mix test test/mailglass/operator test/mailglass/components test/mailglass/credo test/mailglass/stability_contract_test.exs`
- **Before `/gsd-verify-work`:** full suite green with `--warnings-as-errors`, `mix credo --strict`, `mix compile --warnings-as-errors`; no "pre-existing failures" excuse
- **Max feedback latency:** 60 seconds for the quick command

## Per-Task Verification Map

| Requirement | Behavior | Test Type | Automated Command | File Exists |
|-------------|----------|-----------|-------------------|-------------|
| ABSM-01 | `dispatched_at` in `list_deliveries` and `get_delivery` rows; nil for queued | integration | `mix test test/mailglass/operator/deliveries_projection_test.exs` | extend |
| ABSM-02 | candidate set equals oracle over the status x event x terminal matrix; lookback clamp; N boundary inclusive; `:deferred` counted; opened/clicked excluded; sample cap 20; GetFluent fixture | integration | `mix test test/mailglass/operator/delivery_absence_test.exs` | W0 |
| ABSM-03 | stuck `:queued` separate, never summed; 15 min boundary | integration | same file | W0 |
| ABSM-04 | two-tenant isolation; blank tenant raises; no writes (source scan with teeth + row/event snapshots); `mailglass` schema leg | integration + contract | `mix test test/mailglass/operator/delivery_absence_contract_test.exs` and `test/mailglass/schema_isolation_integration_test.exs` | W0 / extend |
| ABSM-05 | EXPLAIN gate run on the real schema; `EXPLAIN-186.md` exists with a V07 decision line | script + contract | dev Mix task `mailglass.dev.explain_absence`; contract test asserts the artifact | W0 |
| TRUTH-01 | Outbound moduledoc names Reconciler and DeliveryAbsence, no false reconcile claim, callables exist | contract | `mix test test/mailglass/outbound_moduledoc_contract_test.exs` | W0 |
| TRUTH-02 | rendered-output assertions for `text-decoration`, fluid container, `mso-line-height-rule`; each mutation flips its detector | unit | `mix test test/mailglass/components/` | extend + new layout test |

## Wave 0 Requirements

- [ ] `test/mailglass/operator/delivery_absence_test.exs`
- [ ] `test/mailglass/operator/delivery_absence_contract_test.exs`
- [ ] `test/support/absence_fixtures.ex` (GetFluent-shape builder, reusable by Phase 187)
- [ ] `test/mailglass/outbound_moduledoc_contract_test.exs`
- [ ] layout and defense tests with a teeth block under `test/mailglass/components/`
- [ ] `dev/mix/tasks/mailglass.dev.explain_absence.ex` (no new ExUnit exclusion tag)

## Manual-Only Verifications

All phase behaviors have automated verification (D-52).

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
