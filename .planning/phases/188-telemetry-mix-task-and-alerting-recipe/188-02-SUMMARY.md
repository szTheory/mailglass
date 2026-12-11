---
phase: 188-telemetry-mix-task-and-alerting-recipe
plan: 02
subsystem: operator-cli
tags: [mix-task, json, exit-code, api-stability, docs-contract]
requires: [188-01]
provides:
  - "mix mailglass.absence: one-tenant verdict read as exit status or sorted single-line JSON"
  - "Absence CLI Contract and Absence Telemetry Contract sections in docs/api_stability.md, pinned to real output"
affects: [188-03]
status: complete
actuals:
  tokens: 26000
  tasks: 3
  commits: 5
plan_head_before: 7a44cd471565871f8805aff759f7c542286bd4cf
plan_head_after: 99441f4168a099d265413a7429e398fe53e9ffd3
tech-stack:
  added: []
  patterns: [Jason.OrderedObject for byte-stable sorted keys, :keep on every OptionParser switch so duplicates are detectable, exit status only from DeliveryAbsence.exit_code/1]
key-files:
  created:
    - lib/mix/tasks/mailglass.absence.ex
    - test/mix/tasks/mailglass_absence_test.exs
    - test/mailglass/absence_signals_docs_contract_test.exs
  modified:
    - docs/api_stability.md
    - test/mailglass/stability_contract_test.exs
decisions:
  - "--window valid range is 49h to 168h; 48h or less is misuse, above 168h is clamped by the verdict and the clamped value is shown."
  - "The JSON tenant_id comes from the --tenant argument (the verdict result carries no tenant key)."
---

# Phase 188 Plan 02: mix mailglass.absence, its JSON contract and the stability docs Summary

`mix mailglass.absence --tenant <id>` reads one verdict and exits through `DeliveryAbsence.exit_code/1` (0 flowing/quiet, 1 stalled/silent, 2 unconfirmable/insufficient_data/unavailable), printing either a human block or one sorted-key JSON line; the CLI and event contracts are documented and pinned to a real task run and a real emitted event.

## Tasks and commits

| Task | Commit | Notes |
|---|---|---|
| 1 | 307f75bb `feat`, f368931d `test` | task module, parse_args/parse_window, JSON and text; 13 tests |
| 2 | 99c50001 `test` | 21-case misuse matrix, 49h boundary, seven-verdict exit matrix, scoping, text prohibitions, structural scan; 46 tests in the file |
| 3 | 75592960 `docs`, 99441f41 `test` | two H2 sections, list entries, one reworded 187 sentence, docs contract test with teeth, `assert_module_since` |

## Tests

`mix test test/mix test/mailglass/operator test/mailglass/absence_signals_docs_contract_test.exs test/mailglass/delivery_absence_verdict_docs_contract_test.exs test/mailglass/stability_contract_test.exs --seed 0`: 432 tests, 0 failures. Absence task file 46 tests; docs contract plus 187 contract plus stability 24 tests. `mix compile --warnings-as-errors`, `mix format --check-formatted`, `mix credo --strict lib/mix/tasks/mailglass.absence.ex` (no issues), `mix mailglass.docs.check`, `mix mailglass.stability.check`, the internal-id leak gate and the PHASE_BASE guard all pass.

## Mutation proofs (all reverted with `git checkout`, lib files `touch`ed, tree clean)

- M1 `exit_code(result.verdict)` replaced by literal `0`: 8 red, among them "exit matrix stalled exits 1", "silent exits 1", "unconfirmable exits 2", "insufficient_data exits 2", "unavailable exits 2", "--tenant scopes the read". The structural scan stays green (a bound variable is not an integer literal), as the plan predicted; the matrix is the kill.
- M2 `:unavailable` text sentence changed to "healthy": red, "text prohibitions a non-positive verdict is never worded as healthy".
- M3 blank-tenant check disabled: red, "misuse empty tenant raises before any read" and "misuse blank tenant raises before any read".
- M4 sort replaced by `Enum.reverse/1`: red, "JSON output keys are sorted at every level in the raw printed order".

## Deviations from Plan

None to the code or plan content. Process notes:

1. The plan commit ledger (`.git/gsd-plan-head-before-188-02`) was created after the first two commits, from the known pre-plan HEAD `7a44cd47`; the count of 5 is the measured `rev-list` count.
2. Test-only fixes during Task 1: `DateTime` precision differs between `from_iso8601` and the sigil, so comparisons use `DateTime.compare/2`; the parametrised matrix uses helper functions instead of comparing an unquoted atom, which produced compile-time typing warnings.

## Known Stubs

None.

## Threat Flags

None. The task adds no endpoint or schema; its one surface (argv to one tenant-scoped read) is T-188-04, mitigated by the required `--tenant` and the scoping test.

## Self-Check: PASSED

All five commits are ancestors of HEAD; the task module, both new test files and this SUMMARY exist.
