# Phase 188: Telemetry, Mix Task and Alerting Recipe - Context

**Gathered:** 2026-12-11 (autonomous; codebase-scouted decisions per CLAUDE.md Decision Policy)
**Status:** Ready for planning
**Mode:** auto

<domain>
## Phase Boundary

Expose the Phase 187 verdict to hosts three ways: an opt-in PII-free telemetry event, `mix mailglass.absence`, and a guide recipe for host-owned alerting. Delivers ABSS-01, ABSS-02, ABSS-05. mailglass ships NO notifier, scheduler, or alert sender. No admin UI (Phase 189), no new tables/columns/events.
</domain>

<decisions>
## Implementation Decisions

- **D-01 (event, ABSS-01):** `[:mailglass, :delivery, :absence, :stop]` emitted one-shot (not a span) by `DeliveryAbsence.verdict/2` only when the caller passes `telemetry: true` (default `false`, so the library never emits on its own and a scheduler-less library stays silent). Measurements: `%{duration: native_time, dispatched_unconfirmed_count: int, stuck_queued_count: int, oldest_unconfirmed_age_seconds: int | nil, zero_days_now: int | nil}`. Metadata: `%{tenant_id, verdict, reason}` only. `:verdict` and `:reason` are added to the `Mailglass.Telemetry` metadata whitelist, the `NoPiiInTelemetryMeta` Credo check allow-list, the moduledoc and `guides/telemetry.md`. A `[:mailglass, :delivery, :absence, :exception]` is NOT emitted: read failures are the `:unavailable` verdict, never an exception event.
- **D-02 (PII proof):** a sentinel-recipient test inserts deliveries whose recipient/subject/headers carry unique sentinel strings, runs `verdict/2` with `telemetry: true`, attaches a handler, and asserts no sentinel appears anywhere in measurements or metadata (recursive scan) and that metadata keys are a subset of the whitelist. Mutation-proven: adding a recipient key makes the test fail.
- **D-03 (Mix task, ABSS-02):** `mix mailglass.absence --tenant <id> [--window <w>] [--format text|json] [--as-of <iso8601>]`. Follows `mailglass.doctor`: `Mix.raise` only for CLI misuse (missing/blank tenant, unknown/duplicate flags, bad window or format), findings via `exit({:shutdown, code})`. `--window` accepts `<n>h` or `<n>d` (clamped by the read-model caps; the clamped value is shown). Starts the host app/repo the way `mailglass.reconcile` does.
- **D-04 (exit codes):** 0 = `:confirmed_flowing`, `:quiet`; 1 = `:stalled`, `:silent`; 2 = `:unconfirmable`, `:insufficient_data`, `:unavailable`. The mapping lives in ONE function (`DeliveryAbsence.exit_code/1`, public, documented, exhaustively tested against `verdicts/0`) so docs, task and tests share it; a drift test fails if a verdict is added without a code. `:unavailable` is exit 2, never 0.
- **D-05 (JSON contract):** `--format json` prints one JSON object: `{"schema": 1, "tenant_id", "as_of", "verdict", "reason", "exit_code", "positive": bool, "window": {...}, "evidence": {...}}` using the documented, sorted keys; documented in `docs/api_stability.md` (new "Absence CLI contract" subsection) and pinned by a contract test comparing the docs table to a real output. Text format is human-oriented and NOT a stable contract (stated in the docs). No PII; counts/dates/ids-free (no sample delivery ids in JSON unless already in evidence: verify evidence holds none).
- **D-06 (recipe, ABSS-05):** new `guides/delivery-absence-alerting.md` with three host-owned recipes (cron/CI exit code, Oban or Quantum job calling `verdict/2` with `telemetry: true`, a `:telemetry` handler routing to the host's pager) and the explicit sentence that mailglass sends no alert itself; cross-linked from `guides/telemetry.md`, `guides/webhooks.md` and `guides/operator-incident-support.md`. Registered in mix.exs docs extras, `mix mailglass.docs.check` passes. A docs contract test pins the no-notifier sentence and that every recipe's exit-code table matches `exit_code/1`.
- **D-07 (boundaries):** no new Oban job, no `Application` child, no timer. The task is a one-shot read. `exit_code/1` and emission live in `DeliveryAbsence`; the task is thin.
- **D-08 (tests):** unit tests for flag parsing and window parsing, mutation-proven exit-code matrix over all seven verdicts, captured-output JSON test, telemetry handler test, PII sentinel test; reuse `AbsenceFixtures`. No new ExUnit exclusion tag.

### Claude's Discretion
Flag parsing helper placement, JSON key ordering mechanism, exact recipe code samples, guide section order.
</decisions>

<canonical_refs>
## Canonical References
- `lib/mix/tasks/mailglass.doctor.ex` (exit-code precedent), `lib/mix/tasks/mailglass.reconcile.ex` (app start precedent)
- `lib/mailglass/telemetry.ex`, `guides/telemetry.md`, `credo_checks/` NoPiiInTelemetryMeta
- `lib/mailglass/operator/delivery_absence.ex`, `delivery_absence/verdict.ex`, `docs/api_stability.md` verdict section
- `.planning/phases/187-verdict-semantics-and-baseline/187-CONTEXT.md`, 187 SUMMARYs
- `.planning/REQUIREMENTS.md` ABSS-01/02/05, ROADMAP Phase 188
</canonical_refs>

<deferred>
## Deferred Ideas
- Admin health card (Phase 189); sender preflight (Phase 190); any notifier/scheduler (permanently out of scope for this milestone).
</deferred>
