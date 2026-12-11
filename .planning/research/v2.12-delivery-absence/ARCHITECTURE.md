# Architecture Patterns: v2.12 Delivery-Absence Signal

**Domain:** transactional email framework, absence (stall) detection on top of the existing ledger
**Researched:** 2026-12-10
**Overall confidence:** HIGH (all claims verified against source at the cited lines; SEED-008 claims that are stale are called out)

## Verdict in one paragraph

Build one pure read-model module, `Mailglass.Operator.DeliveryAbsence`, over `mailglass_deliveries`. Make it the single source for four thin surfaces: an admin health panel, a `mix mailglass.absence` task, a `[:mailglass, :delivery, :absence, :stop]` telemetry event, and the `Operator.Deliveries` projection fields. **No schema change and no migration for v1.** The existing `(tenant_id, last_event_at DESC)` index serves a window-bounded scan (`v01.ex:52`). Put the provider preflight in a new explicit `mix mailglass.preflight` task. Optionally call it from `mail.doctor`. **Do not put it in `Runtime.bootstrap!/0`.** The reasons are in section 6.

## SEED-008 claims that are stale or wrong (verified)

| Seed claim | Reality | Evidence |
|---|---|---|
| Operator projection does not expose `delivered_at` | It already does. Only `dispatched_at` is missing. | `lib/mailglass/operator/deliveries.ex:141` (`delivery_confirmed`), `:144` (`delivered_at`); no `dispatched_at` in `:129-149` |
| `persistence.ex:71-75` writes `:sent` | Still true. | `persistence.ex:70-75` |
| `Delivery` status has no `:delivered` | Still true. Note `:dispatched` is in `@status_values` but `persist_dispatched` writes `:sent`. | `delivery.ex:56`, `persistence.ex:71` |
| Mailglass boots with a provider-free `bootstrap!` | True. It also runs from `Application.start` and lazily from `Runtime.current/0`. | `runtime.ex:22-46`, `:51-54`, `application.ex:9-10` |

The seed's "no new state" claim holds. That is the load-bearing finding, and it holds because the projector already latches `dispatched_at` once (`projector.ex:117`) and sets `delivered_at` once (`projector.ex:118`).

## Recommended Architecture

```
Mailglass.Outbound.Persistence.persist_dispatched   (UNCHANGED)
        │ writes status: :sent, dispatched_at   persistence.ex:70-75
        ▼
mailglass_deliveries   (UNCHANGED schema, UNCHANGED indexes)
        │
        ▼  one query path, tenant-scoped
Mailglass.Operator.DeliveryAbsence      ← NEW (pure read-model)
   ├─ stalled/2     rows dispatched > N ago, delivered_at IS NULL, not terminal
   ├─ baseline/2    per-tenant trailing volume (hour-of-week buckets)
   └─ assess/2      → %{verdict, stalled_count, expected, observed, window, as_of}
        │
   ┌────┼──────────────────────┬──────────────────────────┐
   ▼    ▼                      ▼                          ▼
Telemetry.absence_span   Mix.Tasks.Mailglass.Absence   MailglassAdmin health panel
(NEW emitter, called     (NEW, exit-code contract)     (NEW card in HealthOverview,
 by the task + admin)                                    reader in operator_live)
```

### Component boundaries

| Component | New / Modified | Responsibility | Talks to |
|---|---|---|---|
| `Mailglass.Operator.DeliveryAbsence` (`lib/mailglass/operator/delivery_absence.ex`) | **NEW** | Stall query, baseline, verdict. The only place that knows the thresholds. | `Repo`, `Tenancy.scope/2`, `Clock`, `Outbound.Delivery` |
| `Mailglass.Operator.Deliveries` | **MODIFIED** (small) | Add `dispatched_at` to `delivery_projection/1`; optional `:awaiting_delivery` filter | `Delivery` |
| `Mailglass.Telemetry` | **MODIFIED** (small) | Add `absence_span/2` helper; add event to `@logged_events` | `:telemetry` |
| `Mix.Tasks.Mailglass.Absence` | **NEW** | CLI over `DeliveryAbsence`; non-zero exit on `:stalled` | `DeliveryAbsence`, `Telemetry` |
| `Mix.Tasks.Mailglass.Preflight` | **NEW** (opt-in provider check) | Provider verified-domain check; HTTP lives here only | provider seam |
| `lib/mailglass.ex` Boundary `exports` | **MODIFIED** | Export `Operator.DeliveryAbsence` so admin may call it | n/a |
| `MailglassAdmin.Operator.HealthOverview` + `operator_live.ex` | **MODIFIED** | New reader + issue row | `DeliveryAbsence` |
| `docs/api_stability.md`, `guides/telemetry.md` | **MODIFIED** | Document the new event (stable contract) | n/a |
| `Mailglass.Runtime`, `Mailglass.Config`, migrations | **UNCHANGED** for v1 (config key for thresholds is the only possible exception, see 3) | n/a | n/a |

### Data flow

1. A send persists `:queued`, then `persist_dispatched` sets `status: :sent`, `dispatched_at` and `last_event_at` (`persistence.ex:70-75`). The projector keeps `last_event_at`/`dispatched_at` monotonic and one-shot (`projector.ex:82-122`).
2. A provider webhook later sets `delivered_at` once and flips `terminal` (`projector.ex:118`, `:126`).
3. `DeliveryAbsence.assess(tenant_id, opts)` reads rows where `dispatched_at <= now - N`, `delivered_at IS NULL` and `terminal = false`. It compares the count and the dispatch volume against the tenant's baseline. It returns a verdict. It never writes.
4. The caller (task or LiveView) emits the telemetry event and renders the result. The read-model itself stays pure so the LiveView can re-read cheaply.

The "nothing delivered in N" question has two distinct shapes. The design must keep them apart.

- **Stall:** dispatched rows with no confirmation. This is the GetFluent shape (webhooks unwired or provider silently dropping). It is a query over existing rows.
- **Silence:** zero dispatches at all in the window, so there are no rows to find. This can only be detected relative to a baseline of prior volume. A pure row query cannot see it.

A "dispatched > N ago, `delivered_at` NULL" query handles stall only. The baseline is what makes silence detectable. Both land in `assess/2`.

## 1. New vs modified modules (file:line evidence)

**New**
- `lib/mailglass/operator/delivery_absence.ex`. It sits beside `deliveries.ex` and `support_summary.ex`, mirroring their shape: tenant-scoped read model, `observation_context/1`-style filters (`support_summary.ex:22`, `:35`, `:44`). Reuse that `%{tenant_id, window_hours, as_of}` filter contract, because `operator_live.ex:1992` already builds exactly that `scope` map.
- `lib/mix/tasks/mailglass.absence.ex`. It is modeled on `mailglass.reconcile.ex:41-72` (OptionalParser `strict:`, `Mix.Task.run("app.start")`, `Mix.shell().info`, `use Boundary, classify_to: Mailglass` at `:2`) and on `mailglass.doctor.ex:88-106`, which already defines the exit-code convention (2 cannot-diagnose, 1 fail, 0 pass). Reuse that convention verbatim.
- `lib/mix/tasks/mailglass.preflight.ex` (opt-in provider check, section 6).

**Modified**
- `lib/mailglass/operator/deliveries.ex:129-149`: add `dispatched_at: delivery.dispatched_at` to the select map. Do **not** touch `delivered_at` (already at `:144`). Add `maybe_filter_awaiting/2` beside `maybe_filter_status/2` (`:235`) if the admin wants a drill-through link from the panel to the stalled rows.
- `lib/mailglass/telemetry.ex:63-80` (`@logged_events`) and a new named span helper next to `send_span/2` (`:152-160`).
- `lib/mailglass.ex:96-100`: Boundary export (the exports list includes `Operator.Deliveries`, `Operator.Tenants`, ...). A missing export is a compile-time Boundary violation for `mailglass_admin`.
- `mailglass_admin/lib/mailglass_admin/operator_live.ex:2003-2023` (`readers` list in `load_overview_observations`) and `operator/health_overview.ex:20-47` (`issues`).

## 2. Operator projection (dispatched_at / delivered_at)

Smallest change in the milestone. Add `dispatched_at` at `deliveries.ex:129-149`. Because the select map is a plain map, consumers pattern-matching on keys are unaffected (additive). Check three things:
- The `outcome_groups` group_by (`:70-93`) must NOT gain `dispatched_at`. It would explode the grouping to one group per row. The panel needs only the new `DeliveryAbsence` read.
- The truthfulness doctrine (`dispatch != delivered`). Render `dispatched_at` and `delivered_at` as separate labelled facts. Never collapse them into one "sent at".
- `delivery_confirmed` (`:141`) is the existing boolean. Keep it. Surface "awaiting delivery confirmation" as a word, per the brand rule that status is always a word.

## 3. Per-tenant baseline

**Do not store it.** Compute it on read from `mailglass_deliveries` over a trailing window (e.g. 14 days), bucketed by hour-of-week, per tenant. Rationale:
- The seed's "no new state" thesis; a stored baseline is a second source of truth that can go stale (the exact failure v2.8 exists to prevent).
- Tenants are not an entity. `Operator.Tenants.list_tenants/2` is `SELECT DISTINCT tenant_id FROM mailglass_deliveries` (`tenants.ex:21-28`). There is no tenant table to hang a baseline column on.

Verdict logic (suggested):
- `:insufficient_history` when the tenant has fewer than K dispatches in the baseline window. Emit no alarm. This is the "zero is normal for this tenant" answer.
- `:silent` when the baseline expects at least M dispatches in this hour-of-week bucket and the window has zero dispatches.
- `:stalled` when dispatched rows older than N with `delivered_at IS NULL` exceed a ratio of the window's dispatches.
- `:ok` otherwise.

Silence must not fire for a tenant whose baseline is below M. A low-volume product with an empty weekend gets `:insufficient_history` or `:ok`, never `:silent`. This is the design caution in SEED-008 ("pages every quiet weekend").

Thresholds (N, K, M, ratio) are function options with defaults. Adding a validated config key requires editing `Mailglass.Runtime.Schema` (`runtime.ex:4`, `:18`) and `Config`, and also expands the stable public config surface. For v1 keep them as options on the task and the read-model. Promote to config only if the adopter asks.

Webhook-unwired tenants: `delivered_at` NULL is the norm for them, so a naive stall check alarms forever. Add a baseline-of-confirmation: if the tenant has had zero `delivered_at` rows in the trailing window **and** zero webhook events, report `:unconfirmable` (a distinct word: "no delivery confirmations recorded; webhooks may not be wired") instead of `:stalled`. This is the GetFluent case and must be a first-class verdict. It points to the preflight, not a fire alarm.

## 4. Index / migration: avoid it

The stall predicate is `tenant_id = $1 AND dispatched_at <= $2 AND delivered_at IS NULL AND terminal = false`. Existing indexes on `mailglass_deliveries`:
- `mailglass_deliveries_tenant_recent_idx (tenant_id, last_event_at DESC)`, `v01.ex:52`
- `mailglass_deliveries_tenant_stream_terminal_idx (tenant_id, stream, terminal, last_event_at DESC)`, `v01.ex:66`

For a stalled `:sent` row with no webhook, `last_event_at` equals `dispatched_at` (the projector sets it at dispatch, `projector.ex:86-90`). So add a **bounded lower window** (`last_event_at >= now - window`, the same shape as `maybe_filter_window` in `deliveries.ex:247-256`) and let the `tenant_recent_idx` range-scan serve it. `dispatched_at`/`delivered_at` filter on the heap rows. Bounding by window (default 7 days via the same 168h default at `deliveries.ex:13`) keeps the scan proportional to window volume, which is small for the target adopter.

Caveat to state in the plan: `last_event_at` advances on later events (a `:deferred` event moves it forward, `projector.ex:82-93`), so the index bound is a coarse pre-filter, not the semantic predicate. The semantic predicate stays `dispatched_at`/`delivered_at`.

A migration is **not** justified for v1, and it is expensive:
- `@current_version 6` in `migrations/postgres.ex:7`. A V07 would force every adopter through a migration plus the upgrade/doctor contract (`mix mailglass.upgrade.v2_schema`).
- V06 shows the cost: it needs concurrent-index handling and `SessionTimeouts` (`v06.ex:5-30`) because indexes on populated adopter tables are hazardous.

Trigger for a V07: only if a recorded `EXPLAIN` on a realistic data set shows the window scan exceeds the budget. The candidate then is a partial index `(tenant_id, dispatched_at) WHERE delivered_at IS NULL AND terminal = false`, created with the V06 concurrent pattern. Record that as a deferred contingency, not a phase.

## 5. Telemetry event

**Name:** `[:mailglass, :delivery, :absence, :stop]` (4 segments, passes `TelemetryEventConvention`, `credo_checks/telemetry_event_convention.ex`, `min_segments: 4`, root `:mailglass`). It sits beside `[:mailglass, :delivery, :feedback, :stop]` (`projector.ex:194`).

Use `Mailglass.Telemetry.execute/3` (a one-shot, `telemetry.ex:191`), not a span. This is a point-in-time assessment, not a start/stop operation.

- **Measurements:** `%{stalled_count: n, dispatched_count: n, expected_count: n}`. Counts go in measurements.
- **Metadata:** only whitelisted keys. The whitelist test (`test/mailglass/telemetry_test.exs:20-21`) allows `tenant_id mailable provider stream status message_id delivery_id event_id latency_ms recipient_count bytes retry_count`. Use `tenant_id`, `provider`, `stream`, and `status` (the verdict word: `:ok | :stalled | :silent | :unconfirmable | :insufficient_history`). `window_hours` and thresholds must go in measurements, because they are not whitelisted metadata keys.
- **Never** include `recipient`, `subject` or `to`. `NoPiiInTelemetryMeta` blocks `to from cc bcc body html_body text_body subject headers recipient email` (`credo_checks/no_pii_in_telemetry_meta.ex:6`). `recipient_domain` is not on the list, but do not emit it either, as a conservative call.
- **Who emits:** the caller of `assess/2`, not the read-model. A LiveView re-read would otherwise emit on every refresh. Emit from the mix task (the scheduled/cron path). The admin panel renders without emitting.
- **Contract:** add to `docs/api_stability.md:197-203` and `guides/telemetry.md:18-22` (this is the stable semantic contract). Add to `@logged_events` (`telemetry.ex:63`) only if you want the default logger to print it. For a scheduled signal, yes.
- **Not a notifier.** Adopters attach their own handler, as in `guides/b2c-first-adopter.md:86-93`. mailglass ships the signal and never an alert channel (PROJECT.md out-of-scope, SEED-008 caution).

## 6. Provider preflight: where it belongs

Options evaluated against evidence:

| Site | Verdict | Evidence |
|---|---|---|
| `Runtime.bootstrap!/0` | **No** | It runs at `Application.start` (`application.ex:9-10`), lazily from `Runtime.current/0` on any `:persistent_term` miss (`runtime.ex:51-54`), and again on any config fingerprint change in test (`runtime.ex:75-77`). An HTTP call here adds a network dependency to every boot, every `mix compile`/`mix test`/release-eval, and every cache miss. It also violates the current no-HTTP contract: `Runtime` reads config, validates, and publishes to `:persistent_term` only, and the deliverability path is zero-HTTP by design. Crash-looping on a provider 5xx makes an outage worse. |
| `mail.doctor` | **Secondary** | `mail.doctor` is DNS-only on purpose and takes an explicit `--domain` (`mail.doctor.ex:6-15`, `:70-72`). Adding HTTP there changes its documented contract. Do not make it default. It may gain an opt-in `--provider` flag. |
| `mailglass.doctor` (install/config doctor) | Possible host for a summary line | It already has pass/fail/cannot_diagnose semantics (`mailglass.doctor.ex:88-106`), so a preflight finding fits there. |
| **New `mix mailglass.preflight`** | **Yes, primary** | One-shot, explicit, opt-in, runnable in CI and in a release `eval`/`mix` step. It reuses the doctor's exit-code convention. The adopter's `fetch_env!` instinct is satisfied by calling it in their own deploy/boot script, which is their choice and not framework magic. |

Design rules:
- **Fail open.** Network error or timeout returns `[cannot_diagnose]` (exit 2), never "domain bad". Only an affirmative "domain absent / unverified" from the provider returns fail (exit 1).
- **Provider seam.** The config schema has no `from`/sender key (`config.ex`, only a rate-limit `sender_domain` at `:155` per the seed). The task takes `--domain` and `--provider` (or reads the active adapter via `Runtime`). Provider checks are a narrow behaviour with optional callbacks, matching the "pluggable behaviours over magic" rule. Ship one provider first (Resend, the incident's provider) and make others additive.
- **HTTP client.** Reuse the existing injection precedent: `Runtime.ses_http_client/0` (`runtime.ex:92-95`) is the one outside-schema hook. Do **not** add a hard dep. Any HTTP client must go through an `OptionalDeps` gateway (`NoBareOptionalDepReference` lint, `.credo.exs:21-63`). Swoosh already brings an HTTP client in via its adapter, so prefer that rather than a new dependency. The plan phase must verify which client the adopter's Swoosh adapter configures (an open item, section Gaps).
- **Never log** the API key or full response (`NoFullResponseInLogs`, `.credo.exs:104`).
- Do not call `Swoosh.Mailer.deliver/1` for any probe (`NoRawSwooshSendInLib`, `.credo.exs:2`).

## 7. Credo / lint and tenancy rules that apply

| Rule | Applies to | Evidence | What to do |
|---|---|---|---|
| `NoUnscopedTenantQueryInLib` | `DeliveryAbsence` (any `Repo.all/one` on `Delivery`) | `.credo.exs:10-19`; `credo_checks/no_unscoped_tenant_query_in_lib.ex:1-20` (only `lib/mailglass/` is linted) | Every `Delivery` query takes `Tenancy.scope/2` after an explicit `where tenant_id == ^tenant_id`, exactly as `deliveries.ex:118-127` does. An all-tenants sweep (the mix task default) must use `Repo.all(query, scope: :unscoped)` preceded by `Tenancy.audit_unscoped_bypass/1`, as `reconciler.ex:73-82` does. The simpler design enumerates tenants via `Operator.Tenants.list_tenants/2` and runs the scoped path per tenant. That avoids the bypass but costs a DISTINCT scan. Choose per-tenant for the admin, and the audited bypass only for the CLI all-tenants mode. |
| `RawRepoPrefixContract` | Any raw SQL / `fragment` on the tables | `.credo.exs:87-100` | Use Ecto queries, not raw SQL strings. |
| `TelemetryEventConvention` | the new event | `credo_checks/telemetry_event_convention.ex` | 4+ segments, root `:mailglass`. |
| `NoPiiInTelemetryMeta` | event metadata literals | `credo_checks/no_pii_in_telemetry_meta.ex:6` | No `recipient`/`subject`/`email`. |
| `NoDirectDateTimeNow` | all new code in `lib/` | `.credo.exs:127-131` | Use `Mailglass.Clock.utc_now/0` (as `deliveries.ex:248`, `reconciler.ex:71`). **Admin note:** `operator_live.ex:1992` uses `DateTime.utc_now()` and `mailglass_admin` has its own allowance (`.credo.exs:132` comment), so check what the admin lane permits before copying that line. The read-model must take `as_of` as an input and default it from `Clock`. This makes the tests deterministic with the `Clock.Frozen` impl. |
| `NoOtherAppEnvReads` / `NoCompileEnvOutsideConfig` | threshold config | `.credo.exs:77-101` | No `Application.get_env` in the new modules. Use opts, or `Runtime.get/2` (`runtime.ex:86`) if a config key is added. |
| `NoDefaultModuleNameSingleton` | n/a unless a GenServer is added | `.credo.exs:73` | No periodic in-library process in v1 (see "Anti-patterns"). |
| `NoTrackingOnAuthStream` / `StreamPolicyConsistent` | n/a | | Not touched. |
| Boundary | new mix tasks and the admin call | `mailglass.reconcile.ex:2`, `lib/mailglass.ex:96-100` | `use Boundary, classify_to: Mailglass` on the tasks. Add the export. |
| `NoPlanningArtifactComments` | all new code | `.credo.exs:108` | No "Phase 18x"/REQ-ID comments in code. |

Verify by running them, not grepping (`feedback_validate_credo_by_running_it`, from project memory): `mix credo --strict` plus the credo check tests.

Per-tenant admin scoping: the admin reader must receive `tenant_id` the way `operator_live.ex:1992` builds `scope`. `Deliveries.fetch_tenant_id!/1` (`deliveries.ex:181-184`) raises on a blank tenant. Follow that rule. When the overview has no tenant selected, the panel must show an explicit "Select an account" state rather than aggregate across tenants (`operator_live.ex:2064-2067` already returns the nil-tenant default for the health tab).

## Patterns to follow

### Pattern 1: read-model owns the verdict, surfaces only render
**What:** `DeliveryAbsence.assess/2` returns a map with a closed verdict atom set. The task, telemetry and admin map that atom to a word.
**When:** always. Mirrors `SupportSummary` (`support_summary.ex:20-30`).
**Why:** one threshold implementation, so the CLI exit code, the event, and the panel can never disagree.

### Pattern 2: honest word-first status
`:unconfirmable` and `:insufficient_history` are first-class verdicts with their own copy. Do not fold them into `:ok`. A "No issues found" card that silently covers "no confirmations because webhooks are not wired" would repeat the original incident, so the existing "No issues found" branch in `health_overview.ex:36-39` must not be reachable when the verdict is `:unconfirmable`.

### Pattern 3: injectable clock, `as_of` as an argument
Matches `SupportSummary` (`as_of`, `support_summary.ex:44`) and keeps tests off wall-clock time.

## Anti-patterns to avoid

### In-library scheduler / GenServer for periodic checks
Do not start a poller in the supervision tree (`application.ex:21-36`). It would need `name: __MODULE__`-style singletons (banned, `.credo.exs:73`) and would push toward a notifier. Provide the task plus the telemetry event, and let the adopter schedule it (system cron or their own Oban job). `Mailglass.Webhook.Reconciler` has an optional Oban cron (`mailglass.reconcile.ex:8-18`). Copy that precedent only if Oban is already present, and gate it through `OptionalDeps.Oban`.

### Alerting channels
No email/Slack/PagerDuty sender. Out of scope. The deliverable is a queryable signal.

### Storing a baseline or verdict
No new tables, no `metadata` jsonb writes to deliveries. `mailglass_events` is append-only (SQLSTATE 45A01 trigger); writing an "absence" row there for a non-delivery event would also break the "Event = observed fact" doctrine, since absence is not an observed event.

### Escalating status to `:delivered`
Do not add `:delivered` to `@status_values` (`delivery.ex:56`) in this milestone. That is a public-API change with `api_stability.md` consequences. Expose confirmation through `delivered_at`/`delivery_confirmed` (already done) instead.

## Scalability considerations

| Concern | Small adopter (target) | 10K deliveries/day | 1M/day |
|---|---|---|---|
| Stall scan | window range scan on `tenant_recent_idx`, trivial | fine | add the partial index (V07), concurrent per V06 |
| Baseline | one GROUP BY over 14d, cheap | acceptable, cache per request | precompute out of band, a separate project |
| All-tenants CLI | per-tenant loop | per-tenant loop | page over tenants |

## Suggested build order

Dependencies drive the order. The read-model is the root; everything else is a thin consumer.

1. **Operator projection + read-model core** (`Deliveries` adds `dispatched_at`; `DeliveryAbsence.stalled/2` plus `assess/2` with fixed-clock tests; Boundary export). No new infrastructure and the lowest risk, and it unblocks everything. Include the `EXPLAIN` evidence check here to confirm or reject a V07 (decision gate).
2. **Baseline + verdict set** (`baseline/2`, `:insufficient_history`, `:unconfirmable`). It depends on (1). Tune the thresholds against fixtures of "quiet weekend" and "webhooks unwired" tenants.
3. **Telemetry event + docs contract** (`api_stability.md`, `guides/telemetry.md`, logged-events list, whitelist test update). Depends on the verdict shape from (2). Do it before the CLI so the task can emit it.
4. **`mix mailglass.absence`**. Depends on (2) and (3). Exit codes follow the doctor convention; add the Mix task tests.
5. **Admin panel** (reader in `operator_live.ex`, issue row in `HealthOverview`, stale/error/permission states already supported by `read_health_panel`). Depends on (2). Per project policy this needs a Storybook story with realistic states and mobile-first layout, plus admin test-lane coverage (note the admin-lane blind spot in project memory). Rebuilding `mailglass_admin/priv/static` requires committing the bundle (CLAUDE.md "Things Not To Do" 6).
6. **Provider preflight (`mix mailglass.preflight`)**. Independent of 1-5 (no shared code), so it can run in parallel. Sequence it last because it carries the new-HTTP-dependency risk and the least certainty. It is where deeper phase research is needed.
7. **Guides/JTBD close-out**: `guides/jobs.md` plus `.planning/research/JTBD-COVERAGE.md` refresh (per the JTBD docs pair rule), and fix SEED-008's stale claims.

Items 1-4 alone convert the stated adoption trigger ("either one flips it back"). Items 5-6 are additive.

## Research flags

- **Phase 6 (preflight): needs deeper research.** Open items: Resend's verified-domains endpoint contract and auth scope. Whether the API key available to a sending-only key can list domains. Which HTTP client to use without a new hard dep. How to learn the From domain, given there is no config key for it.
- **Phase 2 (baseline): needs a short design spike.** The hour-of-week bucketing and the `K`/`M` thresholds are judgement calls. Validate them on a synthetic low-volume tenant rather than guessing.
- **Phases 1, 3, 4, 5: standard patterns.** All have direct in-repo precedent cited above.

## Gaps

- Whether `NoDirectDateTimeNow` is configured to allow `DateTime.utc_now/0` in `mailglass_admin` (comment at `.credo.exs:132`). I did not read that full block.
- I did not run `EXPLAIN`. The no-migration claim rests on index reading plus the small-window argument, so the phase-1 evidence gate must confirm it.
- Whether `Mailglass.Telemetry` has a metadata runtime validator beyond the test whitelist. I only found the test-level check (`test/mailglass/telemetry_test.exs:20-21`).
- A "webhooks wired?" signal does not exist as a first-class predicate. The `:unconfirmable` heuristic (no `delivered_at` rows and no webhook events in the window) is derived, and its false-positive rate for brand-new tenants is untested.

## Sources

All in-repo, HIGH confidence (read directly): `lib/mailglass/outbound/{persistence,delivery,projector}.ex`, `lib/mailglass/operator/{deliveries,support_summary,tenants}.ex`, `lib/mailglass/events/reconciler.ex`, `lib/mailglass/{runtime,telemetry,tenancy,application}.ex`, `lib/mailglass.ex`, `lib/mailglass/migrations/postgres{,/v01,/v06}.ex`, `lib/mix/tasks/{mailglass.reconcile,mail.doctor,mailglass.doctor}.ex`, `.credo.exs`, `credo_checks/*`, `mailglass_admin/lib/mailglass_admin/operator_live.ex`, `mailglass_admin/lib/mailglass_admin/operator/health_overview.ex`, `docs/api_stability.md`, `guides/telemetry.md`, `.planning/seeds/SEED-008-delivery-absence-detection.md`.
