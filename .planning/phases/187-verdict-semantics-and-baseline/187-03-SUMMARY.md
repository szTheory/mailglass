---
phase: 187-verdict-semantics-and-baseline
plan: 03
subsystem: dev-tooling-evidence
tags: [explain, postgres, index-decision, gate]
requires: [187-01]
provides:
  - "mailglass.dev.explain_absence --target verdict (six verdict queries, scenarios A/B/C)"
  - "decide_verdict/1 and parse_target/1 (unit tested)"
  - ".planning/research/v2.12-delivery-absence/EXPLAIN-187.md"
  - "test/mailglass/explain_187_artifact_contract_test.exs"
affects: [187-04]
status: complete
actuals:
  tokens: 14000
  tasks: 2
  commits: 4
plan_head_before: 45a245d1
plan_head_after: 4a7a09c905f79711934995974a9b532cf8547bac
tech-stack:
  added: []
  patterns: [mechanical decision rule over worst-per-query p50, machine-written Cleanup line]
key-files:
  created:
    - test/mailglass/dev/explain_absence_verdict_decision_test.exs
    - test/mailglass/explain_187_artifact_contract_test.exs
    - .planning/research/v2.12-delivery-absence/EXPLAIN-187.md
  modified:
    - dev/mix/tasks/mailglass.dev.explain_absence.ex
key-decisions:
  - "V07 decision: skip. Worst probe p50 35.80 ms (<= 250) and worst baseline p50 270.52 ms (<= 1000); no migration, no todo."
requirements-completed: [ABSV-03, ABSV-04]
---

# Phase 187 Plan 03: EXPLAIN gate for the verdict queries and the V07 decision Summary

The dev gate now measures the six verdict queries at 1,000,040 tenant rows in three scenarios (365-day spread, 30-day pack, 30-day pack with zero delivered rows); the mechanical rule recorded `V07 decision: skip` and ships no migration.

## Results (Postgres 14.17, warm p50 ms)

| Query | A (365d) | B (30d) | C (30d, 0 delivered) |
|---|---|---|---|
| confirmation_probe_horizon | 0.21 | 0.19 | 34.60 |
| confirmation_probe_recent | 1.08 | 0.19 | 35.80 |
| dispatch_baseline | 64.30 | 257.30 | 270.52 |
| recent_dispatches | 2.96 | 38.55 | 38.64 |
| judged_dispatches | 5.54 | 31.84 | 46.75 |
| unconfirmed_count | 6.56 | 56.97 | 90.25 |

verdict/2 end to end was about 81 to 97 ms in scenario A. Scenario C proves `tenant-a delivered rows: 0`. The never-confirmed probe walks the horizon but stays far below the 250 ms threshold.

## Verification

- `mix test` for both explain contracts plus `test/mailglass/dev`: 29 tests, 0 failures. Dev and test `mix compile --warnings-as-errors`, `mix format`, `mix credo --strict` on both files: clean.
- PHASE_BASE guard (no migration, `@current_version`, suite_floor or test_helper change): exit 0. No exclusion tag added.
- Cleanup: `Cleanup: dropped mailglass_test_explain_187; pg_database count after drop: 0` written by the task after a separate-connection `pg_database` query; re-checked with psql (0 rows). No Docker objects were created.

## Deviations from Plan

None. The gate ran in one pass (about one minute), so no rerun was needed. The decision input maps the worse of the two probe queries to `:probe`.

## Known Stubs

None.

## Self-Check: PASSED

Commits f298dff0, ab3260cc, 22a4358c, 4a7a09c9 and EXPLAIN-187.md verified present.
