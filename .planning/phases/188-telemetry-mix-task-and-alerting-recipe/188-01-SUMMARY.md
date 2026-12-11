---
phase: 188-telemetry-mix-task-and-alerting-recipe
plan: 01
subsystem: operator-read-model
tags: [telemetry, absence, exit-code, pii, verdict]
requires: [187-01]
provides:
  - "[:mailglass, :delivery, :absence, :stop] one-shot event, opt-in through DeliveryAbsence.verdict(filters, telemetry: true)"
  - Mailglass.Operator.DeliveryAbsence.exit_code/1 (public) and exit_codes/0 (doc false)
affects: [188-02, 188-03]
status: complete
actuals:
  tokens: 21000
  tasks: 3
  commits: 6
plan_head_before: 66be885073a352c8f8e70ef40294f97bbd13f94a
plan_head_after: 6ffdb2884065699b9214ccc906bcb12dd72f61aa
tech-stack:
  added: []
  patterns: [guarded seventh read leg only when telemetry is on, literal :telemetry.execute/3 call site so the Credo checks lint it]
key-files:
  created:
    - test/mailglass/operator/delivery_absence_telemetry_test.exs
    - test/mailglass/operator/delivery_absence_exit_code_test.exs
    - test/mailglass/operator/delivery_absence_telemetry_pii_test.exs
  modified:
    - lib/mailglass/operator/delivery_absence.ex
    - lib/mailglass/operator/delivery_absence/verdict.ex
    - lib/mailglass/telemetry.ex
    - test/mailglass/telemetry_test.exs
    - test/mailglass/credo/no_pii_in_telemetry_meta_test.exs
decisions:
  - "Emission and the exit-code table live in DeliveryAbsence.Verdict, exposed through DeliveryAbsence; no job, child or timer."
  - "telemetry: true adds a :snapshot read leg (read_tenant/1, sample_limit 1); its failure is the :unavailable verdict."
---

# Phase 188 Plan 01: Opt-in absence event and the single exit-code function Summary

`verdict/2` with `telemetry: true` emits one `[:mailglass, :delivery, :absence, :stop]` event (counts, ages, verdict; metadata `tenant_id`, `verdict`, `reason` only), and `DeliveryAbsence.exit_code/1` is the single verdict-to-exit-code mapping, with `:unavailable` and unknown atoms at 2.

## Tasks and commits

| Task | Commit | Notes |
|---|---|---|
| 1 tracer | ca3800c0 `feat` | option parsing, snapshot leg, emission, exit-code table, docs, tracer test |
| 2 | 9033ded4 `test`, 4676190e `test` | exit-code matrix with drift test; emission matrix |
| 3 | dbc707a5 `test`, 6c3df0ff `docs`, 6ffdb288 `test` | sentinel PII proof; whitelist docs; telemetry and Credo test pins |

## Tests

New: 18 telemetry tests (tracer, matrix, unavailable, counts, discipline), 8 exit-code tests, 6 PII tests; telemetry whitelist property and two Credo tests extended. Final run: `mix test test/mailglass/operator test/mailglass/stability_contract_test.exs test/mailglass/delivery_absence_verdict_docs_contract_test.exs --seed 0` is 285 tests, 0 failures; telemetry + Credo files 1 property, 18 tests, 0 failures. Format clean, `mix credo --strict` on the three lib files reports no issues, `mix compile --warnings-as-errors` and `mix mailglass.stability.check` pass, and the PHASE_BASE guard exits 0 (no migration, exclusion tag or test-helper edit).

## Mutation proofs (all reverted; lib tree clean before each commit)

Exit-code (`verdict.ex` table):
- M1 `:unavailable` mapped to 0: red, "exit_code/1 equals the literal table" and "exit_codes/0 has exactly one key per verdict ... only flowing and quiet are 0".
- M2 `:silent` entry deleted: red, same two tests.
- M3 `:quiet` mapped to 1: red, same two tests.

PII (`verdict.ex` literal metadata map):
- M1 `recipient: "x"` added: red, "the metadata keys are exactly the whitelist and the measurement keys the documented five"; `mix credo --strict` reports "Telemetry metadata must not include blocked key `:recipient`".
- M2 `foo: 1` added: red, same key-set test.
- Sentinel-value leakage cannot be mutated in without a new read of recipient columns (the verdict reads counts and dates only). That property is pinned by the recursive scan, the inspect scan and the scanner teeth test (value, key, nested struct-like map, atom).

## Deviations from Plan

None to the code. Process notes:

1. After mutation M3 was reverted with `git checkout`, the next test run still saw the mutated beam (same-second mtime, stale build). `touch` on the lib files forced a recompile and the suite went green. Later mutations were followed by `touch` after each revert.
2. D-01 asks for `:verdict` and `:reason` in the Credo allow-list; the check has only a block-list, so nothing was added. The Credo test pins that they are not blocked and `recipient` still is (as the plan recorded).
3. Task 1 test and lib went into one `feat` commit (the plan allowed this) instead of a separate failing `test:` commit; the tracer test was seen red first.

## Known Stubs

None.

## Threat Flags

None. No new endpoint, auth path or schema; the one new surface (the event) is the one the threat model covers (T-188-01).

## Self-Check: PASSED

All six commits are ancestors of HEAD; the three new test files and the SUMMARY exist.
