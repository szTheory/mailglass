# Project Research Summary

**Project:** mailglass, milestone v2.12 Delivery-Absence Signal (SEED-008)
**Domain:** Delivery-absence detection (stall and silence) for a transactional email framework, built as a read model over existing ledger data
**Researched:** 2026-12-10
**Confidence:** MEDIUM-HIGH overall (core absence signal HIGH; provider preflight LOW-MEDIUM)

Synthesized from STACK.md, FEATURES.md, ARCHITECTURE.md, PITFALLS.md in this directory. Persisted by the orchestrator because the synthesizer's runtime refuses `Write` to the basename `SUMMARY.md`.

## Executive Summary

mailglass records the dispatch side honestly: `dispatched_at` is latched when the adapter hands the message to the provider, and `delivered_at` is set only when a provider webhook confirms delivery. It lacks any signal when that record goes quiet. The GetFluent incident (SEED-008) is the reference: twelve days of `:sent` rows with `delivered_at` NULL, nothing raising a hand, because webhooks were not wired.

All four research tracks converge on one design: a pure, read-only, tenant-scoped read model, `Mailglass.Operator.DeliveryAbsence`, over `mailglass_deliveries`. No new columns, tables, event types, or notifier. Three thin surfaces consume it: an admin health card, a `mix mailglass.absence` task with exit codes, and a one-shot `[:mailglass, :delivery, :absence, :stop]` telemetry event.

Central rule: missing confirmation is not evidence of failure. A tenant with no webhooks would show every delivery unconfirmed forever, so the verdict is a closed set in which only a tenant whose confirmation channel has been observed live can be `:stalled`. A webhook-less tenant gets `:unconfirmable`. Only `:confirmed_flowing` may render as healthy. Low-volume tenants get `:insufficient_data`. Expectation to set with the adopter: for the GetFluent shape the signal yields an explicit exit-2 "unconfirmable", not proof that mail went undelivered; wiring webhooks converts it into a stall verdict.

Risks: quiet-tenant false positives, baselines poisoned by the outage itself, tenant leakage in aggregates, PII and dispatch-is-not-delivered doctrine breaches in telemetry/copy, unindexed query on a large table. Two items are gated: a new index (V07) ships only if an EXPLAIN gate at ~1M rows/tenant demands it; provider sender-domain preflight is an independent last phase beginning with a go/no-go.

## Stack

No new Hex dependencies.

- Ecto/ecto_sql: stall query and per-tenant baseline. No stats library.
- :telemetry: one-shot absence event, counts and ages, whitelisted metadata.
- Mix task `mix mailglass.absence`: mirrors `mix mailglass.reconcile`.
- Oban (optional, deferred): cron worker only behind `Mailglass.OptionalDeps.Oban`.
- :httpc (OTP): the one preflight GET, via the existing injectable `:httpc_client` seam (`webhook/providers/ses.ex`, `runtime.ex`). `Swoosh.ApiClient` has only `init/0` and `post/4`, so it cannot do GET (verified in deps).

Do not add: req/finch/hackney, telemetry_poller/quantum/crontab (singleton scheduler is banned and drifts toward a notifier), ex_aws/aws_signature (SES deferred), stats/anomaly libraries, any notifier.

Index: none by default. `(tenant_id, last_event_at DESC)` (`v01.ex:52`) serves a lookback-bounded scan, because `last_event_at >= dispatched_at` makes it a correct superset pre-filter; semantic predicates apply as heap filters. Add migration V07 only if EXPLAIN at ~1M rows/tenant shows the heap filter dominating: `(tenant_id, dispatched_at DESC) WHERE dispatched_at IS NOT NULL`, using the V06 concurrent-index pattern (`@current_version` is 6).

## Features

Must have: unconfirmed-delivery read model (excluding terminal, bounced, suppressed, failed, and later-positive opened/clicked rows); silence read model against the tenant's own history with a volume floor; confirmation-channel awareness; closed documented verdict set in `docs/api_stability.md`; opt-in PII-free telemetry; mix task with `--tenant`, `--window`, `--format json` and exit codes; `dispatched_at` in the Operator projection plus an admin card with drill-down; truth fixes (the `Outbound` moduledoc orphan-`:queued` claim is false; MG-REQ-B mail-client assertions); a guide recipe for host-owned alerting.

Differentiators: `:unconfirmable` as a first-class honest state; separate named findings (dispatched-unconfirmed, stuck `:queued`, confirmation channel dead); provider-grouped display (later). Competitive claims about ESP dashboards are unverified (LOW-MEDIUM); spot-check before docs.

Anti-features: any alert delivery; volume analytics/trend charts; a default background scheduler; a new ledger event for absence; auto-failing/retrying stuck rows; a single global threshold; boot-time refuse-to-start preflight; persisted baseline tables; a `:delivered` status; pixel-based confirmation.

Defer: hour-of-week baselines, persisted state, boot-time preflight, SES identity checks, Oban worker module, `mix mail.doctor --delivery`.

## Architecture

`Mailglass.Operator.DeliveryAbsence` (`lib/mailglass/operator/delivery_absence.ex`) is the only place that knows candidate set, thresholds and verdict. Requires `tenant_id`, applies `Tenancy.scope/2`, takes `as_of` from `Mailglass.Clock`, never writes. Surfaces only render, so CLI, telemetry and admin cannot disagree.

New: `delivery_absence.ex`, `lib/mix/tasks/mailglass.absence.ex`, an admin health card (and `mailglass.preflight` task if Phase 5 goes). Modified: `operator/deliveries.ex` (add only `dispatched_at`; `delivered_at` already projects at line 144), `telemetry.ex`, `lib/mailglass.ex` Boundary export, `mailglass_admin` `operator_live.ex` and `health_overview.ex`, `api_stability.md`, `guides/telemetry.md`. Unchanged: `Runtime`, `Config`, migrations, `@status_values`.

Stall (dispatched rows, unconfirmed) and silence (no dispatches) are different causes; a row query sees only stall, the baseline makes silence visible. `health_overview.ex:36-39` "No issues found" must be unreachable for any non-positive verdict.

Lint/tenancy: `NoUnscopedTenantQueryInLib`, `TelemetryEventConvention`, `NoPiiInTelemetryMeta`, `NoDirectDateTimeNow`, `NoOtherAppEnvReads`, `NoCompileEnvOutsideConfig`, `RawRepoPrefixContract`, `NoPlanningArtifactComments`, Boundary `classify_to`. Verify by running `mix credo --strict`.

## Critical Pitfalls

1. `delivered_at IS NULL` is not "not delivered": tri-state confirmation model; 500 `:sent` rows with zero events must yield `:unconfirmable`.
2. Terminal/suppressed/bounced/queued rows counted as stalled: one candidate-set definition, property test over every `{status, last_event_type, terminal}`.
3. `:queued` orphans vs `:sent` stalls, and re-asserting the false moduledoc: two named findings; contract test on the moduledoc claim.
4. Quiet weekends and poisoned baseline: sample floor, lagged baseline, exclude gaps longer than the lookback cap; "12 zero days must not yield `:confirmed_flowing`".
5. Healthy-by-default inversion: closed set with exactly one positive verdict; errors map to `:unavailable`.
6. Dispatch≠delivered violations: module is read-only; copy says "dispatched, not confirmed"; never "undelivered"/"lost".
7. Unindexed scans: mandatory lower time bound, statement timeout, SQL aggregates, capped sample ids.
8. Tenant leakage: per-tenant evaluation only, two-tenant fixtures, no unscoped bypass.
9. PII in telemetry/stdout: counts, ages, ids only; sentinel-recipient test.
10. Notifier drift: written stop line; reject any task mentioning send/notify/ack/snooze/history.
11. Exit-code and JSON contract untested: table-driven tests; use the shared build-lock-strip helper (#366).

## Verdict set (proposed; lock in Phase 2)

| Verdict | Meaning | Positive? | Exit |
|---|---|---|---|
| `:confirmed_flowing` | Confirmations observed; no candidates past N | Yes, the only one | 0 |
| `:quiet` | No dispatches, history says normal | Neutral | 0 |
| `:stalled` | Candidates past N on a tenant/provider with a live confirmation channel | No | 1 |
| `:silent` | No dispatches where history (above floor) expects traffic | No | 1 |
| `:unconfirmable` | Dispatches exist, no confirmation ever observed in baseline horizon | No | 2 |
| `:insufficient_data` | Below floor or cold start | No | 2 |
| `:unavailable` | Read failed or timed out | No | 2 |

Candidate set: `status IN (:sent, :dispatched) AND dispatched_at IS NOT NULL AND delivered_at IS NULL AND terminal = false AND last_event_type NOT IN (bounced, rejected, complained, unsubscribed, failed, opened, clicked)`. `:deferred` stays a candidate with a longer horizon.

Proposed parameters (validate by fixture in Phase 2): lookback cap 7 days; confirmation-proof horizon 14 days; sample floor 10 dispatches; silence envelope = high percentile of historical inter-dispatch gaps x 2-3, lagged and excluding gaps over the lookback cap; unconfirmed age N 24h (`:deferred` ~72h); thresholds are function options, not config keys; evaluation per tenant and provider, tenant verdict is the worst of its providers.

## Roadmap Implications (suggested 6 phases; Phase 5 gated)

1. **Read-model core and truth fixes.** `dispatched_at` projection, candidate set, stall query, Boundary export, moduledoc fix, MG-REQ-B (mutation-proven against rendered output), two-tenant fixtures, read-only contract test, EXPLAIN gate and V07 decision, `stuck_queued` named finding. No research.
2. **Verdict semantics and baseline.** Closed verdict set, confirmation proof, floor, silence envelope, fixtures (12-day zero, no-webhook, quiet weekend, low volume, DST, two-tenant), draft `api_stability.md` section, Fake adapter can script every verdict. **Needs research** (threshold spike, per-provider delivered-event availability).
3. **Telemetry, mix task, docs contract.** Event helper and docs, whitelist test (keys unchanged: verdict in `status`, window in measurements), `mix mailglass.absence`, exit-code and JSON schema tests. Standard patterns.
4. **Admin signal surface.** Reader, HealthOverview card with `voice.terms` words, explicit "Select an account" state, drill-down, Storybook states for every verdict, `mix mailglass_admin.assets.build --check`, full `mix verify.support_contract.admin` (not a subset). Standard patterns.
5. **Sender-domain preflight (gated, may be cut).** Go/no-go first (can a sending-only Resend key call `GET /domains`?). If go: `mix mailglass.preflight --domain <d> --provider resend [--strict]`, outcomes `:verified | :not_verified | :inconclusive` mapped to exit 0/1/2, `:httpc` via existing seam, never in `bootstrap!/0`, fail-open, key redacted. Mailgun stretch; SendGrid after re-verification; Postmark only with an explicit account token; SES deferred. **Deliberate deviation from SEED-008**, which asked for boot-time refusal; the owner should confirm. **Needs research.**
6. **Close-out.** JTBD refresh (`guides/jobs.md`, `JTBD-COVERAGE.md`), host-alerting recipe (docs only), correct SEED-008 stale claims, release close-out; folds into Phase 5 if preflight is cut. Use `feat:` commits for core; do not hand-edit `release-target.json`.

Ordering rationale: read model first (every surface shares one candidate set); verdicts before surfaces (public API); telemetry before CLI; truth fixes in Phase 1; preflight last and decoupled. Phases 1-4 alone meet the adopter's stated trigger.

Stop line: pure read model, telemetry event, mix task with exit codes, admin display, docs recipe. Out: any email/Slack/PagerDuty/webhook sender, shipped scheduler, retry/dedup/ack/snooze/alert-history state, new tables, new `mailglass_events` rows for absence, a `:delivered` status, automatic status changes to stuck deliveries.

## Where the research disagreed (resolved)

- Projection: add only `dispatched_at`; `delivered_at` already projects (`deliveries.ex:141,144`).
- Preflight HTTP: `:httpc` via existing seam, not Swoosh's client.
- Verdict naming: `:unconfirmable` (not `:unverifiable`); `:confirmed_flowing` (not `:ok`); both `:quiet` and `:silent`.
- Telemetry: `[:mailglass, :delivery, :absence, :stop]`; verdict in whitelisted `status`; window in measurements.
- Index: none by default; EXPLAIN gate decides V07.
- Baseline: gap-based, lagged; hour-of-week deferred.
- Preflight: mix task only, Resend only, outcome name `:inconclusive`.
- Admin read path: one read model; `SupportSummary` may compose, not duplicate.
- Orphan `:queued`: separate named finding.
- CLI tenants: per-tenant via `list_tenants/2`, no unscoped bypass.
- Task name: `mix mailglass.absence`.

## Confidence

| Area | Confidence |
|---|---|
| Stack | HIGH (provider endpoints MEDIUM) |
| Features | MEDIUM (provider dashboard claims LOW-MEDIUM) |
| Architecture | HIGH |
| Pitfalls | HIGH for codebase; LOW for per-provider behavior |
| Thresholds | LOW until Phase 2 |
| Preflight | LOW-MEDIUM |

## Gaps to Address

1. Per-provider delivered-event availability (LOW): decides where `:stalled` is provable. Phase 2.
2. Resend key scope for `GET /domains`: Phase 5 go/no-go.
3. SendGrid domain endpoint (docs 404'd): re-verify only if preflight expands.
4. Mailgun `state` enum undocumented.
5. EXPLAIN not run: Phase 1 at ~1M rows/tenant.
6. Default N and deferral horizon: Phase 2 fixtures.
7. False positives for new/low-volume tenants: Phase 2 fixtures.
8. Compute baseline in Elixir rather than SQL fragments (`RawRepoPrefixContract`); verify lint on first query.
9. Admin `NoDirectDateTimeNow` allowance (`.credo.exs:132`) not fully read.
10. Telemetry whitelist is test-level only; the contract test is the sole enforcement.
11. No `from`/`from_domain` config key; preflight needs explicit input.
12. SEED-008 stale claims (`delivered_at` projection, Swoosh client): correct at close-out.
13. Set adopter expectation: no-webhook shape yields `:unconfirmable` (exit 2), not `:stalled`.

## Sources

Primary (repo): SEED-008; `lib/mailglass/operator/deliveries.ex:129-149`; `deps/swoosh/lib/swoosh/api_client.ex`; outbound persistence/delivery/projector; operator support_summary/tenants; events reconciler; runtime/telemetry/tenancy/application; migrations v01/v05/v06; mix tasks reconcile/doctor; `.credo.exs` and `credo_checks/*`; admin `operator_live.ex`, `health_overview.ex`; `docs/api_stability.md`; `guides/telemetry.md`; PROJECT.md; CLAUDE.md.
External official: AWS SES v2 GetEmailIdentity; Postmark Domains API. Secondary: Resend list domains; Mailgun get domain; Sidekiq latency/alert conventions. Tertiary (LOW): SendGrid domain auth; ESP dashboard alerting scope; per-provider delivered-event availability; SMTP ~72h deferral horizon.

---
*Research completed: 2026-12-10*
*Ready for roadmap: yes, with Phase 2 and Phase 5 flagged for research before planning*
