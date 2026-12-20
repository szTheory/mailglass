---
phase: 187-verdict-semantics-and-baseline
plan: 02
subsystem: operator-read-model
tags: [verdict, decision-table, mutation-testing, postgres, property-grid]
requires: [187-01, 187-03, 187-04]
provides:
  - "test/mailglass/operator/delivery_absence_verdict_decision_test.exs (42 tests, pure, no database)"
  - "test/mailglass/operator/delivery_absence_verdict_scenarios_test.exs (18 tests, Postgres, explicit as_of)"
  - "recorded mutation run: 12 mutant runs over 11 mutants, all killed, all reverted"
affects: []
status: complete
actuals:
  tokens: 9550
  tasks: 3
  commits: 3
plan_head_before: 46cb180b
plan_head_after: b89ac21208ebd8704d73228088bc710b23cef642
tech-stack:
  added: []
  patterns: [independent oracle transcribed from the research truth table, sensitivity table keyed by every default, scripted mutation run with revert guard]
key-files:
  created:
    - test/mailglass/operator/delivery_absence_verdict_decision_test.exs
    - test/mailglass/operator/delivery_absence_verdict_scenarios_test.exs
  modified: []
key-decisions:
  - "The stalled-row guard and the unconfirmable-row horizon condition are redundant for coherent reads (row order already excludes the combination), so only a decide-level input with no dispatch inside the proof horizon separates them; that case is now a named test."
  - "F8 and F9 baselines use fewer than ten gaps on purpose: with ten or more, nearest-rank p90 ignores a single outlier gap and neither the cap nor the gap exclusion would be observable."
requirements-completed: [ABSV-01, ABSV-02, ABSV-03, ABSV-04]
---

# Phase 187 Plan 02: Mutation-proven fixture matrix, closed-set grid and mutation run Summary

The decision table is proven row by row and boundary by boundary: a pure matrix plus a 6,912-combination grid against an independently written oracle, the research fixtures F1 to F13 and F15 through Postgres, and a recorded run in which every one of eleven structural mutants turns named tests red. No library code changed.

## Tasks

| Task | Commit |
|---|---|
| 1 Pure matrix, boundary table, sensitivity table, closed-set grid | 94f7c5b4 |
| 2 Postgres scenarios and read-level sensitivities | 552e2baf |
| 3 Mutation run (surviving guard mutants forced one new test) | b89ac212 |

## Results

- Decision file: 42 tests; scenarios file: 18 tests. `mix test test/mailglass/operator` plus the docs contract, stability contract and moduledoc contract tests, `--seed 0`: 261 tests, 0 failures. `mix format --check-formatted` and `mix credo --strict` on both files clean.
- Grid: 24 bucket shapes x 4 probe pairs x 3 short counts x 4 long counts x 6 share pairs = 6,912 combinations. Every verdict is in the seven-atom set, every reason belongs to its verdict, every verdict equals the oracle, `:confirmed_flowing` appears only where rows 2 to 6 are all false and positive evidence holds, and the produced set is exactly the six decidable verdicts.
- Sensitivity: ten decide-level defaults each have a fixture whose verdict flips; the five read-level defaults have Postgres cases; a test fails if a default key has neither.
- `git diff -- lib/` for the plan is empty; `git status --porcelain -- lib` is empty after the mutation run.

## Mutation run (all runs with `--seed 0` on `test/mailglass/operator`)

| Mutant | File | Edit | Failing tests (examples) | Restored |
|---|---|---|---|---|
| M-order | verdict.ex | silent and unconfirmable rows swapped | F4 never-confirmed then 12 zero days; rule-order test; grid (4 failing) | yes |
| M-floor-order | verdict.ex | floor row after silent row | six dispatches then five zero days; no dispatches at all; floor outranks both; F15 queued rows; grid (6) | yes |
| M-guard-a, first run | verdict.ex | stalled row without the `confirmed_horizon: true` match | SURVIVED (0 failures): redundant behind row order for coherent reads | yes |
| M-guard-b, first run | verdict.ex | unconfirmable row without the dispatches-in-horizon condition | SURVIVED (0 failures): same reason | yes |
| M-guard-a, second run | verdict.ex | same edit | "no dispatch inside the proof horizon is neither unconfirmable nor stalled" (new test, commit b89ac212) | yes |
| M-guard-b, second run | verdict.ex | same edit | same new test | yes |
| M-open-run | verdict.ex | open run appended to the gap list | F3c at decide level and in Postgres, nine-day gap, nearest rank, gap_outage boundary, sensitivity table, grid (10) | yes |
| M-cap | verdict.ex | envelope cap removed | F8 six-day outage then 12 zero days, decide-level twin, cap boundary, sensitivity table, grid (8) | yes |
| M-gap-drop | verdict.ex | gaps of 7 days or more kept | F9 nine-day gap in Postgres and at decide level, gap_outage boundary, sensitivity table, grid (5) | yes |
| M-scope | delivery_absence.ex | tenant filter and `Tenancy.scope` removed from the baseline query | F13 two tenants, F9, F10b, reads isolation test, baseline bucketing test (5) | yes |
| M-positive-default-1 | verdict.ex | quiet row returns `:confirmed_flowing` | quiet and weekday tests, envelope arithmetic, grid (14) | yes |
| M-positive-default-2 | verdict.ex | raising clause returns `:confirmed_flowing` | decide-level 5b malformed probe test and plan 01's "hole in the table raises" test (2); the grid stays green by design, since well-formed inputs cannot reach the clause | yes |
| M-empty-on-failure | verdict.ex | read failure decides over healthy-looking inputs | 50 unavailable tests across six legs and eight failure modes, plus NUL-byte and non-boolean probe tests | yes |
| M-nearest-rank | verdict.ex | p90 always the maximum | "nearest rank: ten gaps use the second largest, nine gaps use the maximum" (1) | yes |
| M-percent-float | verdict.ex | `>=` / `<` at the percentage boundary made strict (`>` / `<=`) | stall_min_percent 9 versus 10 boundary, sensitivity table, grid (3) | yes |

Every mutant was applied by a script that asserts the edit matched exactly once, ran the suite, and ran `git checkout` on both lib files in a `finally`; the script printed `lib clean: True` after each run, and a final `git diff --quiet -- lib` passed on the restored tree.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 2 - Missing coverage] Guard mutants survived the first run**
- **Found during:** Task 3, M-guard (both variants).
- **Issue:** the 500-row scenario cannot kill them: with the rows in precedence order, a tenant with no confirmation in the horizon and dispatches in the horizon is already unconfirmable before the stalled row runs, and one with no dispatch in the horizon is silent (the envelope cap of 10 is below 29 zero days). The plan expected the 500-row scenario to fail; it does not.
- **Fix:** added a decide-level test with the envelope widened by configuration (`envelope_floor_days` and `envelope_cap_days` 60) and the last dispatch 44 days back, so neither silence nor unconfirmable applies; the verdict must be `:quiet`, `:no_recent_confirmation`. Both mutants now fail it.
- **Files modified:** test/mailglass/operator/delivery_absence_verdict_decision_test.exs
- **Commit:** b89ac212

**2. [Plan wording] F8 and F9 use fewer than ten gaps**
- The plan words F8 as "a daily sender with a 6-day prior outage". A daily sender with thirty days of traffic has about 29 zero gaps, and nearest-rank p90 ignores a single outlier, so neither the cap nor the gap exclusion would be observable. The fixtures use sparse baselines (eight and eight gaps) in which p90 is the maximum, which is what makes M-cap and M-gap-drop killable.

**3. [Plan wording] Rule-order pair unconfirmable over stalled**
- The two rows are mutually exclusive on `confirmed_horizon`, so no single input satisfies both. The order test instead gives hot stall numbers on both rules with no delivery in the horizon and asserts `:unconfirmable`.

No library fix was needed; the decision table and the default thresholds matched the research truth table everywhere.

## Known Stubs

None.

## Threat Flags

None. Tests only; no new endpoints, file access or schema.

## Self-Check: PASSED

Both test files and commits 94f7c5b4, 552e2baf and b89ac212 verified present; `git status --porcelain -- lib` empty.
