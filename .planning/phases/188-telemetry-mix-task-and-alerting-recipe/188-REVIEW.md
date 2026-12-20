---
phase: 188-telemetry-mix-task-and-alerting-recipe
reviewed: 2026-12-11T00:00:00Z
depth: standard
files_reviewed: 18
files_reviewed_list:
  - lib/mix/tasks/mailglass.absence.ex
  - lib/mailglass/operator/delivery_absence.ex
  - lib/mailglass/operator/delivery_absence/verdict.ex
  - lib/mailglass/telemetry.ex
  - guides/delivery-absence-alerting.md
  - guides/telemetry.md
  - guides/webhooks.md
  - guides/operator-incident-support.md
  - docs/api_stability.md
  - mix.exs
  - .planning/publish/mailglass-files.expected
  - test/mailglass/absence_signals_docs_contract_test.exs
  - test/mailglass/credo/no_pii_in_telemetry_meta_test.exs
  - test/mailglass/docs/delivery_absence_alerting_guide_test.exs
  - test/mailglass/operator/delivery_absence_exit_code_test.exs
  - test/mailglass/operator/delivery_absence_telemetry_pii_test.exs
  - test/mix/tasks/mailglass_absence_test.exs
  - test/mailglass/telemetry_test.exs
findings:
  critical: 1
  warning: 2
  info: 1
  total: 4
status: issues_found
---

# Phase 188: Code Review Report

**Depth:** standard. Read-only; tests were not executed.

## Summary

The library code holds up. Telemetry is opt-in and defaults to off. Metadata is a literal map of `tenant_id`, `verdict` and `reason`. No PII reaches it. `:unavailable` maps to exit 2 in one place, `Verdict.exit_code/1`, and unknown verdicts also map to 2. The task raises only for CLI misuse and uses `exit({:shutdown, code})` for findings. No notifier, timer or scheduler was added. The JSON keys match the `docs/api_stability.md` table. Brand voice is fine: `mailglass` is lowercase in prose and `Mailglass` appears only in module names. No planning ids appear in the shipped docs. A snapshot-leg failure becomes `:unavailable`, which is documented in the `verdict/2` doc.

The defects are in the shipped recipe code and in packaging.

## Critical Issues

### CR-01: Recipe 3 opens a ticket on every healthy reading

**File:** `guides/delivery-absence-alerting.md:135-137`
**Issue:** The handler's final `other ->` clause is described as catching "a verdict added in a future release". It also matches `:confirmed_flowing` and `:quiet`, because the earlier clauses name only `:stalled`, `:silent`, `:unconfirmable`, `:insufficient_data` and `:unavailable`. A host that copies the recipe opens `MyApp.Tickets.open/3` on every healthy or quiet run for every tenant. That is the opposite of the intended routing, and the guide's own table says those verdicts need no action. The guide test only pins prose and the exit-code table, so it does not catch this.
**Fix:** Route on `exit_code/1` first and handle the unknown case only for non-zero codes.
```elixir
fn _event, _measurements, metadata, _config ->
  case {metadata.verdict, Mailglass.Operator.DeliveryAbsence.exit_code(metadata.verdict)} do
    {_, 0} -> :ok
    {:unavailable, _} -> MyApp.Alerts.pipeline_problem(metadata.tenant_id)
    {verdict, 1} -> MyApp.Pager.trigger(metadata.tenant_id, verdict)
    {verdict, _} -> MyApp.Tickets.open(metadata.tenant_id, verdict)
  end
end
```
Add a contract test that evaluates the recipe against `:confirmed_flowing` and `:quiet` and expects no alert.

## Warnings

### WR-01: Recipe 1 pages on tool failure, because Mix exits 1 for misuse and crashes

**File:** `guides/delivery-absence-alerting.md:56-60` (also `lib/mix/tasks/mailglass.absence.ex:80`)
**Issue:** The guide maps exit 1 to "stalled or silent, page". `Mix.raise` (CLI misuse), an `ArgumentError` from `verdict/2`, and an app boot failure all exit 1 as well. A typo in the cron line, or a crash in the host's `app.start`, therefore pages as an absence. In that case the output contains no JSON verdict. The task docs and the guide both state that misuse exits "non-zero", but the recipe never separates the two cases. `mix mailglass.doctor` has the same ambiguity, but its codes are not wired to a pager.
**Fix:** In the recipe, branch on the parsed `verdict` from the JSON line before trusting the status. For example, `jq -e .verdict <<<"$RESULT"` failing should open a "check failed to run" ticket, not a page. State in the guide that exit 1 is only an absence finding when the JSON line parses.

### WR-02: `mix.exs` lists the new guide twice in `groups_for_extras`

**File:** `mix.exs:575-576`
**Issue:** `"guides/delivery-absence-alerting.md"` appears twice in the same `Guides:` group list. It looks like a bad merge. ExDoc may render a duplicate sidebar entry or warn, and the `docs.check` and publish-drift checks may not notice.
**Fix:** Delete one of the two lines. The `extras` list at line 542 has a single entry and is correct.

## Info

### IN-01: Recipe 3 attaches an anonymous function as the handler

**File:** `guides/delivery-absence-alerting.md:121-141`
**Issue:** `:telemetry` logs a warning for local or anonymous function handlers. It is also slower, and the handler cannot be hot-code-upgraded. Hosts will copy this verbatim.
**Fix:** Show an `&MyApp.AbsenceAlerts.handle_event/4` capture with the body in a named function.

---

_Reviewed: 2026-12-11_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

## Fix status

All four findings fixed (scope: critical and warning, plus IN-01).

- CR-01: fixed. Recipe 3 routes on `exit_code/1` with an explicit clause per verdict; the only catch-all is guarded to exit code 2. A contract test compiles the recipe and calls it for all seven verdicts.
- WR-01: fixed. Recipe 1 parses the JSON with `jq -e` and requires `verdict` before treating exit 1 as a stall; a failed parse opens a "check failed to run" ticket.
- WR-02: fixed. Duplicate `groups_for_extras` entry removed from `mix.exs`.
- IN-01: fixed. The handler is `&MyApp.Absence.handle/4`.

Each new assertion was proven by mutation (catch-all clause, `jq -e` removed, anonymous handler, duplicate entry) and reverted. Guide contract, docs contract and stability tests pass with `--seed 0`; `mix docs --warnings-as-errors`, `mix mailglass.docs.check` and `mix mailglass.publish.check --allowlist-only` pass.
