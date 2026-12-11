---
phase: 187-verdict-semantics-and-baseline
verified: 2026-12-11T00:40:00Z
status: passed
score: 5/5 must-haves verified
covered_files:
  - .planning/phases/187-verdict-semantics-and-baseline/187-01-PLAN.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-01-SUMMARY.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-02-PLAN.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-02-SUMMARY.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-03-PLAN.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-03-SUMMARY.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-04-PLAN.md
  - .planning/phases/187-verdict-semantics-and-baseline/187-04-SUMMARY.md
  - docs/api_stability.md
  - lib/mailglass/operator/delivery_absence.ex
  - lib/mailglass/operator/delivery_absence/verdict.ex
covered_digest: "v4:sha256:3e49659b92df7fa5045e43fc182cf5e3459131217eaa1d5eb6832a8e4122723f"
behavior_unverified: 0
---

# Phase 187: Verdict Semantics and Baseline Verification Report

**Goal:** Every tenant gets exactly one verdict from a closed, documented set in which silence, missing webhooks and read failures can never render as healthy.
**Status:** passed. **Re-verification:** No.

## Commands run

- `mix compile --warnings-as-errors`: clean.
- `mix format --check-formatted`: clean.
- `mix test` on test/mailglass/operator, delivery_absence_verdict_docs_contract_test, explain_187_artifact_contract_test, test/mailglass/dev, docs_contract_test, stability_contract_test and schema_isolation_integration_test with `--seed 0`: 340 tests, 0 failures.
- `mix mailglass.docs.check`: OK.
- `mix mailglass.stability.check`: passed.

## Success criteria

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | api_stability.md lists the closed set and says only `:confirmed_flowing` is positive | VERIFIED | `docs/api_stability.md` section "Delivery Absence Verdict Contract" has the 7-verdict table plus "Only `:confirmed_flowing` is positive". Pinned to compiled `verdicts/0`, `verdict_reasons/0`, `verdict_defaults/0` by `delivery_absence_verdict_docs_contract_test` ("documents the compiled verdicts, reasons and defaults", "teeth: the checker flags each kind of drift"). Closed-set grid: "the public set is exactly seven distinct atoms in the documented order". |
| 2 | 500 `:sent` rows and no confirmation gives `:unconfirmable`, never `:stalled` | VERIFIED | `delivery_absence_verdict_test` "500 sent rows over 14 days and no delivered anywhere is unconfirmable, never stalled"; scenario F2 (also with the stall count lowered); decision test "rule (a) numbers without any confirmation in the horizon are unconfirmable". |
| 3 | Below the sample floor gives `:insufficient_data`, never `:silent`; silence judged against the tenant's own history | VERIFIED | decision tests "six dispatches then five zero days is insufficient_data, never silent", "forty dispatches on two active days...", precedence "the floor outranks both silence and unconfirmability", the envelope and weekday-sender tests (per-tenant envelope), and F13 tenant isolation. |
| 4 | Twelve zero-send days give a non-positive verdict; an outage in the baseline does not teach silence is normal | VERIFIED | Decision tests "thirty daily days then twelve zero days is silent, never flowing", "sparse baseline with a five-day open run is silent", "a six-day prior outage widens the envelope but the cap keeps twelve zero days silent", "a nine-day prior gap is dropped from the baseline"; scenarios F3/F3b/F3c/F8/F9; boundaries for `gap_outage_days` (6 retained, 7 dropped) and `envelope_cap_days`. |
| 5 | A read failure or timeout gives `:unavailable`, never healthy | VERIFIED | `delivery_absence_unavailable_test`: per-leg failed reads map to `:unavailable`, including a real DB failure (NUL byte tenant id); a non-boolean probe is caught by the guard; a hole in the decision table raises rather than masking as unavailable; "unavailable is not positive and positive is exactly confirmed_flowing". `Verdict.guarded/3` is the single rescue and catch site. |

## Other checks

- Closed set in code, moduledoc and docs match (docs contract test passes; the moduledoc names every verdict).
- `.planning/research/v2.12-delivery-absence/EXPLAIN-187.md` exists and contains the V07 decision (skip) and the line `Cleanup: dropped mailglass_test_explain_187; pg_database count after drop: 0`. `explain_187_artifact_contract_test` and `explain_absence_*_decision_test` pass. The file itself notes the Cleanup line is self-attested, not CI-attested.
- Requirements ABSV-01..05 are each covered by the criteria above.
- No debt markers or stubs were found in the verdict modules, and the working tree has no phase-related uncommitted changes (only `.planning/state.json` is modified).

## Gaps

None. No human verification items; zero owner UAT per D-52.
