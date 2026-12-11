---
phase: 188-telemetry-mix-task-and-alerting-recipe
verified: 2026-12-11T06:30:00Z
status: passed
score: 3/3 must-haves verified
covered_files:
  - .planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-01-PLAN.md
  - .planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-01-SUMMARY.md
  - .planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-02-PLAN.md
  - .planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-02-SUMMARY.md
  - .planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-03-PLAN.md
  - .planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-03-SUMMARY.md
  - docs/api_stability.md
  - guides/delivery-absence-alerting.md
  - lib/mailglass/operator/delivery_absence.ex
  - lib/mailglass/operator/delivery_absence/verdict.ex
  - lib/mailglass/telemetry.ex
  - lib/mix/tasks/mailglass.absence.ex
  - test/mailglass/docs/delivery_absence_alerting_guide_test.exs
  - test/mailglass/operator/delivery_absence_no_notifier_contract_test.exs
  - test/mailglass/operator/delivery_absence_telemetry_pii_test.exs
  - test/mix/tasks/mailglass_absence_test.exs
covered_digest: "v4:sha256:329ae2f8652263e34575d13c9092166efd97f35a4d593b1f066ee651a39ea86b"
behavior_unverified: 0
---

# Phase 188: Telemetry, Mix Task and Alerting Recipe Verification Report

**Goal:** A host can consume the verdict from a script, a CI job or a telemetry handler and wire it to its own alerting, with mailglass shipping no notifier.
**Status:** passed. **Re-verification:** No.

## Commands run

- `mix compile --warnings-as-errors`: clean.
- `mix format --check-formatted`: clean.
- `mix test` on test/mix, test/mailglass/operator, telemetry_test, absence_signals_docs_contract_test, delivery_absence_verdict_docs_contract_test, docs_contract_test, stability_contract_test, test/mailglass/credo, test/mailglass/docs and idempotency_key_test with `--seed 0`: 764 tests + 1 property, 0 failures on 5 of 6 runs. The very first run reported 1 failure whose output was not captured and did not reproduce in 5 further identical runs (see Warnings).
- `mix mailglass.docs.check`: OK. `mix mailglass.stability.check`: passed. `mix mailglass.publish.check --allowlist-only`: ran, conflict=0. `mix docs --warnings-as-errors`: clean.
- Real CLI (`MIX_ENV=test mix mailglass.absence`): `--tenant nosuch --format json` printed one JSON line (keys as_of, evidence, exit_code, positive, reason, schema, tenant_id, verdict, window) and exited 2; the text format exited 2; `--window 24h` and `--format xml` raised misuse and exited 1; a missing `--tenant` raised. Exit 0 and 1 with a seeded tenant are exercised by the task's own exit-matrix tests, which run the real `run/1` per verdict.
- idempotency_key_test.exs: passes (included in the runs above).

## Success criteria

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | Opt-in `[:mailglass, :delivery, :absence, :stop]` with counts, ages, verdict; sentinel-recipient test proves no PII | VERIFIED | `delivery_absence_telemetry_test` "a GetFluent-shaped tenant emits one event with counts, ages and the verdict", "without the option, or with telemetry: false, nothing is emitted", "default off: no event without the option"; `delivery_absence_telemetry_pii_test` "no sentinel appears anywhere in the emitted event", "the database rows the verdict reads really hold every sentinel" (non-vacuity), "the metadata keys are exactly the whitelist and the measurement keys the documented five", plus scanner teeth. Opt-in is `telemetry: true` on `verdict/2` (default off). |
| 2 | `mix mailglass.absence --tenant --window --format json` prints documented JSON, exits 0/1/2 per verdict table | VERIFIED | `mailglass_absence_test` "exit matrix": one test per verdict (confirmed_flowing/quiet 0, stalled/silent 1, unconfirmable/insufficient_data/unavailable 2) with a non-vacuity assertion on the real verdict, asserted against a literal table independent of lib; "JSON output" tests (key set, schema 1, last-line, sorted keys with teeth); misuse and window tests; "structural exit-code scan" (no integer exit literal, no System.halt). Plus the manual CLI run above. |
| 3 | Guide recipe wires exit code or telemetry to host alerting and states mailglass sends no alert | VERIFIED | `guides/delivery-absence-alerting.md` states "mailglass sends no alert itself." and "ships no notifier, scheduler or alert sender", has three recipes (cron/CI exit code, telemetry handler, release eval). `delivery_absence_alerting_guide_test` "states the no-notifier sentences, in the guide and the task moduledoc", "the exit-code table has seven rows equal to exit_codes/0", "recipe behaviour" tests with teeth, docs extras registration. `delivery_absence_no_notifier_contract_test`: AST scan finds no notifier machinery in the absence code, no Oban worker references the verdict, no supervision child (scanner teeth included). |

## Requirements

| Req | Status | Evidence |
|---|---|---|
| ABSS-01 | SATISFIED | Criterion 1 |
| ABSS-02 | SATISFIED | Criterion 2 |
| ABSS-05 | SATISFIED | Criterion 3 |

## Anti-patterns

None found in the phase files; no debt markers, no stubs. Task has no `System.halt`; non-zero verdicts use `exit({:shutdown, code})` driven by `DeliveryAbsence.exit_code/1`.

## Warnings

- The first test run showed 1 failure with its detail not captured; five identical subsequent runs were 0 failures. The earlier environmental failures the caller named (stray local `mailglass` schema) are consistent with this kind of transient state. Not a gap, but worth a glance if it recurs.
- The standalone CLI run against an unseeded test DB returns `unavailable` (exit 2, `read_failed`), which is the honest fail-closed result; positive exit 0/1 coverage relies on the seeded test matrix.

## Human verification

None (D-52).

---

_Verified: 2026-12-11T06:30:00Z_
_Verifier: Claude (gsd-verifier)_
