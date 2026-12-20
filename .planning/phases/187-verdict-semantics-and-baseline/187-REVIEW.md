---
phase: 187-verdict-semantics-and-baseline
reviewed: 2026-12-11T00:00:00Z
depth: standard
files_reviewed: 15
files_reviewed_list:
  - lib/mailglass/operator/delivery_absence.ex
  - lib/mailglass/operator/delivery_absence/verdict.ex
  - test/support/absence_fixtures.ex
  - dev/mix/tasks/mailglass.dev.explain_absence.ex
  - docs/api_stability.md
  - guides/webhooks.md
  - test/mailglass/delivery_absence_verdict_docs_contract_test.exs
  - test/mailglass/dev/explain_absence_verdict_decision_test.exs
  - test/mailglass/explain_187_artifact_contract_test.exs
  - test/mailglass/operator/delivery_absence_contract_test.exs
  - test/mailglass/operator/delivery_absence_reads_test.exs
  - test/mailglass/operator/delivery_absence_unavailable_test.exs
  - test/mailglass/operator/delivery_absence_verdict_decision_test.exs
  - test/mailglass/operator/delivery_absence_verdict_scenarios_test.exs
  - test/mailglass/operator/delivery_absence_verdict_test.exs
findings:
  critical: 0
  warning: 3
  info: 4
  total: 7
status: issues_found
---

# Phase 187: Code Review Report

**Reviewed:** 2026-12-11
**Depth:** standard
**Files Reviewed:** 15 (tests skimmed for reliability only; no sleeps, skip tags or wall-clock use found)
**Status:** issues_found

## Summary

The locked decisions hold up. Every query carries both an explicit `tenant_id` where clause and `Tenancy.scope/2`. `guarded/3` in `verdict.ex` is the only rescue/catch site in `lib/` for this feature. Evidence and window contain counts, dates, booleans and the failed leg name only, so no PII. `Clock.utc_now/0` is the only time source. No writes happen. The `decide/2` fall-through raises, and I could not construct an input that reaches it. `:confirmed_flowing` needs `dispatched_short >= 1` plus both confirmation probes true. Silence precedence matches D-03. The `>` and `>=` choices on the thresholds are consistent with the documented semantics. The findings below are robustness and consistency defects, not safety-of-verdict defects.

## Warnings

### WR-01: Threshold options are silently clamped in the reads but reported unclamped in `window` and used unclamped in `facts/2`

**File:** `lib/mailglass/operator/delivery_absence.ex:261-265,388-395` and `lib/mailglass/operator/delivery_absence/verdict.ex:185,235-243`
**Issue:** `confirmation_query/2` clamps the horizon to 720 hours, and `window_context/1` clamps `lookback_hours` to 168. `Verdict.parse_opts!/1` accepts any positive integer. With `proof_horizon_hours: 2000` the probe still looks back 720 hours, `facts/2` counts `dispatches_in_horizon` over 83 days (the baseline holds only 60), and `window.proof_horizon_hours` reports 2000. With `stall_lookback_hours: 500` the judged and unconfirmed counts use 168 hours while `window` says 500. The verdict map then states thresholds it was not judged with, which breaks the documented promise that `window` lists the thresholds used. The mismatch can also let `unconfirmable` fire on dispatches the probe could never have matched.
**Fix:** Clamp once in `parse_opts!/1` (`proof_horizon_hours` to 720, `stall_lookback_hours` to 168, and `stall_recent_hours` to `proof_horizon_hours`), or raise `ArgumentError` for out-of-range values. Report the clamped values in `window/1`.

### WR-02: Confirmation probe has no upper bound at `as_of`

**File:** `lib/mailglass/operator/delivery_absence.ex:270-276`
**Issue:** The probe checks `delivered_at >= since` and `last_event_at >= since` but not `<= as_of`. Every other read bounds `dispatched_at <= as_of`. `as_of` is a documented caller option, used by fixtures and EXPLAIN. A historical `as_of` therefore counts delivered events that happen after it as confirmation, which can turn `:unconfirmable` or `:stalled` into `:confirmed_flowing` for a moment that was not confirmed. The candidate and judged queries have the same replay leak, since they read current status. The probe is the one that gates the only positive verdict.
**Fix:** Add `where: d.delivered_at <= ^window.as_of` to the probe. State in the `verdict/2` doc that candidate counts reflect current row state, not state at `as_of`.

### WR-03: Invalid threshold values silently fall back to defaults

**File:** `lib/mailglass/operator/delivery_absence/verdict.ex:352-358`
**Issue:** `stall_min_percent: 0`, a negative number, a float or `nil` is replaced with the default and no error is raised. Unknown keys raise, but wrong values do not. A caller who sets `min_dispatches: 0` to disable the floor gets 10 and no signal. The 186 `positive/3` helper has the same convention, but here the options are the public contract, and the verdict map reports the substituted value as if the caller chose it.
**Fix:** Raise `ArgumentError` for a key whose value is not a positive integer, or at least document the fallback in the `verdict/2` doc and `api_stability.md`.

## Info

### IN-01: `quiet/2` branch `confirmed_horizon == false` is unreachable

**File:** `lib/mailglass/operator/delivery_absence/verdict.ex:145`
**Issue:** `quiet/2` is reached only after `unconfirmable/2`, which catches `dispatches_in_horizon > 0 and confirmed_horizon == false`. When `dispatched_short >= 1` the horizon dispatches are always more than 0, so the `confirmed_horizon == false` half of the condition cannot matter. It is defensive code for a state the table already excludes (**Category:** necessity). Evidence: `unconfirmable/2` at lines 118-121 precedes it in `rule/3`.
**Fix:** Keep it only if intended as defence in depth, and label it as such. Otherwise reduce the condition to `confirmed_recent == false`.

### IN-02: D-06(a) is judged over 168 hours, not the 72-hour window

**File:** `lib/mailglass/operator/delivery_absence/verdict.ex:263-268`
**Issue:** D-06(a) specifies the unconfirmed share "in the 72h window". `gather/4` passes `lookback_hours: stall_lookback_hours` (168), so share and count are measured over seven days. It is documented as an option, but this is a deviation from the locked decision. A recent channel failure is diluted by six healthy days and is caught only by rule (b).
**Fix:** Record the deviation in the phase decisions or align the lookback with D-06.

### IN-03: `read_dispatch_baseline/1` returns unused fields; `:reader` option is undocumented

**File:** `lib/mailglass/operator/delivery_absence.ex:140-154` and `lib/mailglass/operator/delivery_absence/verdict.ex:342`
**Issue:** `window_start` and `today` are never read by `Verdict`. `facts/2` recomputes `today`. The `:reader` test seam is accepted through the public `verdict/2` opts and appears in neither the `@doc` nor `api_stability.md`'s option table. Any caller can swap the data source.
**Fix:** Drop the unused fields. Document `:reader` as test-only, or move it behind a `@doc false` entry point.

### IN-04: `dispatches_in_horizon` uses UTC day granularity while the probe uses hours

**File:** `lib/mailglass/operator/delivery_absence/verdict.ex:185,194-196`
**Issue:** `Date.diff(today, day) <= div(hours, 24)` includes whole days. A dispatch 30 days and 23 hours old counts as inside the horizon, and the 720-hour probe does not cover it. A tenant whose only dispatch in that range is that old, with no later confirmation, can be classed `:unconfirmable` by one day of rounding. In practice `silent` catches such tenants first, so this is cosmetic.
**Fix:** Note the day-granularity approximation in a comment next to `horizon_days`.

---

_Reviewed: 2026-12-11_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

## Fix status

Fixed: 2026-12-11 (gsd-code-fixer, in the main checkout; `workflow.use_worktrees` is false)

- WR-01 fixed: `Verdict.parse_opts!/1` clamps once (`proof_horizon_hours` to 720, `stall_lookback_hours` to 168, `stall_recent_hours` to the clamped horizon), so `window` reports the values used. Requires human verification (logic).
- WR-02 fixed: the confirmation probe now carries `delivered_at <= as_of`; the `verdict/2` doc and `docs/api_stability.md` state that candidate and judged counts reflect current row state. Mutation-checked: removing the bound fails the new historical `as_of` test.
- WR-03 fixed: any threshold option that is not a positive integer raises `ArgumentError`; the old "falls back to the default" test now asserts the raise.
- IN-03 partly addressed: `:reader` documented as a test-only seam. The `window_start` and `today` fields were kept because `delivery_absence_reads_test.exs` reads them.
- IN-01, IN-02, IN-04 not in scope.

Verification: `mix test test/mailglass/operator test/mailglass/delivery_absence_verdict_docs_contract_test.exs test/mailglass/docs_contract_test.exs --seed 0` passes (307 tests, 0 failures); `mix credo --strict` on touched files and `mix mailglass.docs.check` are clean. Ran in the main checkout.
