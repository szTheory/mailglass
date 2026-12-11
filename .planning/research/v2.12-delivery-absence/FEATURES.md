# Feature Research

**Domain:** Delivery-absence detection ("nothing delivered in N", "dispatched but never confirmed") for a transactional email framework
**Milestone:** v2.12 Delivery-Absence Signal (SEED-008)
**Researched:** 2026-12-10
**Confidence:** MEDIUM overall. Repo facts are HIGH (read from source). Comparable-system behavior is MEDIUM: Sidekiq latency semantics and Healthchecks-style period+grace are well known; ESP dashboard alerting details (Postmark/SendGrid/Resend) are from general knowledge, not verified this session, and are LOW-MEDIUM.

## Framing

Two distinct signals, easy to conflate:

1. **Unconfirmed (per-delivery):** a delivery with `dispatched_at` older than N and `delivered_at` NULL (and not terminal-failed/bounced/suppressed). A read model over existing columns. No schema change.
2. **Silence (per-tenant):** zero (or anomalously few) dispatches in a window, judged against that tenant's own baseline. This is the dead-man's-switch shape.

Key insight from comparables: the tools that work (Sidekiq latency, Healthchecks period+grace, Prometheus `absent_over_time`) all alert on **age of the oldest unfulfilled expectation** or **time since last positive signal**, not on raw counts. Count-based thresholds are the ones that page every quiet weekend.

Second insight, specific to this adopter: an adopter with **no webhooks wired** will have `delivered_at` NULL for *every* row forever. "Unconfirmed" is then 100% of mail and the signal is meaningless noise. The design must distinguish "webhooks never arrive for this tenant/provider" (confirmation channel absent, so unconfirmed ≠ suspicious) from "webhooks normally arrive, this batch is missing" (suspicious). This is the single biggest design risk. See Baselines.

## How Comparable Systems Do It

| System | Mechanism | Takeaway for mailglass |
|---|---|---|
| Sidekiq / Oban | Queue **latency = age of oldest waiting job**, alert at threshold (commonly ~60s for Sidekiq); latency preferred over backlog size. Oban surfaces stuck/orphaned executing jobs via a rescue/lifeline sweep on age. | Use **oldest-unconfirmed age**, not counts. Sweep by age threshold; expose as a gauge-like read. |
| Healthchecks.io / Cronitor / dead-man's switch | Expected **period + grace**; absence of a ping beyond period+grace flips state to "late/down". State machine: new → up → late → down. The monitor owns state; notification is separate. | Model the signal as a small state (`ok / quiet / stalled / unknown`) computed on read. Keep notification out. Expected period is per-monitor (here per-tenant), with grace. |
| Prometheus `absent()` / `absent_over_time` | Absence is a query, alerting is a separate layer (Alertmanager). | Validates the "queryable signal + telemetry, no notifier" split: emit the fact, let the host's alerting consume it. |
| Postmark / SendGrid / Resend dashboards | Activity feed with per-message status, bounce/spam-rate alerts, usage alerts. To my knowledge, none ships "no mail sent/delivered in N hours" as a first-class volume-absence alert (MEDIUM-LOW; unverified). Postmark shows per-message "processed" vs "delivered" states, which is the dispatch-vs-delivered distinction. | Gap is real and is the differentiator. Provider dashboards are the *confirmation* source; they do not watch the sender's volume. |
| Anymail | Normalizes events, ships no absence detection. Status "queued/sent" vs delivered is exposed only via webhooks. | Taxonomy stays untouched. No new event type for absence; absence is not an observed fact (see Anti-Features). |
| Rails ActionMailer / ActiveSupport::Notifications | `deliver.action_mailer` instrumentation on send only. No stall detection. | Telemetry-only precedent; host subscribes. |

## Feature Landscape

### Table Stakes (Users Expect These)

Missing these means the adopter incident (12 days silent, no webhooks) is still undetected.

| Feature | Why Expected | Complexity | Notes |
|---------|--------------|------------|-------|
| Unconfirmed-delivery query: dispatched more than N ago, `delivered_at` NULL, not terminal/bounced/suppressed/failed, per tenant | The core ask in SEED-008; "dispatched but never confirmed" | LOW | Pure Ecto read over `mailglass_deliveries`. Must go through `Tenancy.scope/2`. Needs a partial index only if EXPLAIN says so (likely `(tenant_id, dispatched_at) WHERE delivered_at IS NULL AND terminal = false`); an index is a migration, so decide in planning whether "no schema change" tolerates it. Default N must be conservative (hours, not minutes: deferred and greylisted mail is legitimately slow). |
| Silence query: time since last dispatch, and dispatch count in trailing window, per tenant | The "zero volume" half | LOW | `max(dispatched_at)` and windowed `count`. Distinguish dispatch silence ("app stopped sending") from confirmation silence ("sent but nothing confirmed"). They have different causes and different fixes. |
| Confirmation-channel awareness ("are webhooks live for this tenant/provider?") | Without it, unconfirmed is 100% of rows for no-webhook adopters and the signal is noise; also the exact adopter profile | MEDIUM | Derive from existing data: any `:delivered`-class event or non-NULL `delivered_at` in the lookback window for the tenant (and provider). If none ever, report state `:unverifiable` (honest "cannot know") instead of `:stalled`. This keeps `dispatch ≠ delivered` doctrine truthful. Still useful: "dispatched N, confirmation channel never observed" is itself the actionable message. |
| Volume floor / minimum-sample guard | Prevents quiet-weekend and low-volume false positives | LOW | If expected volume in window is below a floor, report `:insufficient_data`, never `:stalled`. See Baselines. |
| Explicit, bounded result shape with a closed state set | Errors-as-contract convention; adopters pattern-match | LOW | Closed atom set documented in `api_stability.md`, e.g. `:ok | :quiet | :stalled | :unverifiable | :insufficient_data`. Add to stability surface deliberately; it is public API. |
| Opt-in telemetry event, no PII | Telemetry-only is the sanctioned hook; adopters wire it to their own alerting | LOW | e.g. `[:mailglass, :delivery, :absence, :check, :stop]` with metadata limited to tenant_id, state, counts, ages (seconds), threshold. No recipient/subject. Emit only when a check runs; never from a background process by default. |
| Mix task (`mix mailglass.delivery.check` or sibling under `mail.doctor` naming) with exit code | Cron/CI/release-hook friendly dead-man's switch without a notifier; mirrors `mix mail.doctor` | LOW | Non-zero exit on `:stalled`; `--tenant`, `--window`, `--format json`. Exit code is what lets adopters wire it to existing cron/healthchecks. Must work without a running app supervision tree beyond Repo. |
| Operator row projection exposes `dispatched_at` / `delivered_at` | Named sharp edge in SEED-008; currently only `status`, `last_event_type`, `last_event_at` | LOW | Edit `lib/mailglass/operator/deliveries.ex` projection (~lines 83-95). Respect existing "`true | nil`, never `false`" convention for flags. Dependency of the admin surface. |
| Admin surface showing the signal (state + oldest unconfirmed age + counts, link to filtered deliveries) | Seed asks for admin to show it; the empty state is currently passive | MEDIUM | Extend `Operator.SupportSummary.summarize_tenant/1` with a read, then a card on the existing Health/summary screen. Words, not color alone (brand rule). Mobile-first. Reuse the existing Quick view / deliveries filters for drill-down. |
| Truth fixes: orphan `:queued` moduledoc claim; MG-REQ-B mail-client override assertions | Explicit milestone items; the moduledoc false claim nearly caused a second outage | LOW | Moduledoc fix must precede or accompany the feature so the docs name the new mechanism truthfully. Note that today nothing sweeps stuck `:queued` rows; the new read model can cover `:queued` too (queued older than N = never dispatched, a different state from dispatched-unconfirmed). |

### Differentiators (Competitive Advantage)

| Feature | Value Proposition | Complexity | Notes |
|---------|-------------------|------------|-------|
| Per-tenant adaptive baseline (hour-of-week bucketed, robust) | Distinguishes quiet weekend from outage without config; no ESP dashboard does this for the sender's own volume | MEDIUM | See Baselines. Computed on read from the events/deliveries tables; no stored state in v2.12. |
| "Unverifiable" state as first-class honesty | Turns the no-webhook adopter's blind spot into an explicit, named condition rather than silently green or permanently red | LOW (once confirmation-channel awareness exists) | Fits the brand ("exact, confident") and the dispatch ≠ delivered doctrine. This is arguably the best differentiator and nearly free. |
| Staged ages (stuck `:queued`, dispatched-unconfirmed, confirmation-channel dead) as separate named findings | Each maps to a different fix (Oban/queue, provider/domain, webhook wiring) | LOW-MEDIUM | Same query family, different predicates. Gives the operator a next step, not just a red light. |
| Provider-grouped breakdown | "Resend rows unconfirmed, Postmark rows fine" localizes the cause | LOW | `provider` column exists. Group by provider in the read model. |
| Opt-in, fail-open sender-domain provider preflight | Extends the adopter's `fetch_env!` instinct from "set" to "usable" | HIGH, and provider-specific | Per-provider HTTP clients (Resend `/domains`, SendGrid, Postmark, Mailgun, SES `ListIdentities`) and a startup network dependency. Defer unless a single provider and a `mix` task entry point (not boot) suffice. Recommend: ship as an explicit `mix` task / doctor flag, fail-open, no boot hook. Research flag. |
| `mix mail.doctor` integration of the signal | One diagnostic entry point; doctor stays DNS-only by default | LOW | Opt-in flag only (`--delivery`), so doctor's zero-HTTP, zero-DB-by-default stance is preserved. Check whether doctor currently requires a Repo. |
| JSON output and stable shape for host `/healthz` | Adopters expose the signal at their own health endpoint, consumed by their uptime monitor | LOW | Function `Mailglass.DeliveryAbsence.check/2` returns a plain map; mailglass ships no endpoint. A copy-paste Plug/Oban-cron recipe in guides is enough. |

### Anti-Features (Commonly Requested, Often Problematic)

| Feature | Why Requested | Why Problematic | Alternative |
|---------|---------------|-----------------|-------------|
| Built-in alert delivery (email/Slack/SMS/PagerDuty/webhook notifier) | "Tell me when it's stalled" | Drags toward multi-channel notifications, **permanently out of scope** (PROJECT.md). Also needs routing, dedup, escalation, quiet hours: a product of its own | Telemetry event + mix task exit code + queryable function. Document wiring to the host's existing alerting and to Healthchecks-style pingers. |
| Marketing/campaign engagement or send-volume analytics (open rates, send-time optimization, deliverability scoring dashboards) | Volume baselines look like analytics | **Marketing email is permanently out of scope**; open/click tracking is off by default | Baseline is internal to the signal and not displayed as a trends product. |
| Background scheduler that runs checks and emits events by default | "Just works" | Library-owned singleton process (violates `name: __MODULE__` rule), surprise load, surprise telemetry in adopter apps | Pure function plus mix task; optional documented Oban cron worker recipe (Oban stays optional dep via `Mailglass.OptionalDeps.*`). |
| New Anymail event type or ledger row for "absence" (`:stalled`, `:missing`) | Fits "events are facts" | Absence is not an observed fact; the ledger is append-only and `delivered_at`-style facts only. The taxonomy is borrowed verbatim. Writing derived signals to `mailglass_events` breaks the invariant and cannot be undone (trigger blocks UPDATE/DELETE) | Compute on read; emit telemetry only. |
| Auto-marking stuck deliveries as `:failed` or auto-retrying them | "Clean up the dashboard" | Claims knowledge mailglass lacks: the mail may well have been delivered. Violates dispatch ≠ delivered, and retry risks duplicate sends of magic links/receipts | Surface only; operator decides. Replay stays an explicit, authorized action. |
| Single global threshold (e.g. "alert if <10 emails/hour") | Simple | Pages every quiet weekend; wrong for multi-tenant | Per-tenant baseline with floor. |
| Boot-time provider API call that refuses to start | Mirrors `fetch_env!` crash-loop | New startup network dependency and failure mode; ESP outage then takes down the adopter's deploy | Opt-in, fail-open with loud log, or mix-task only. |
| Static "last N days" sparkline/trend charts of volume | Looks useful in dashboards | Becomes an analytics surface; invites marketing-style scope | Show state, last dispatch age, oldest unconfirmed age, and counts. |
| Per-recipient "did the user get it" tracking via pixels | Would confirm delivery without webhooks | Open tracking is off by default and banned on auth messages; pixel evidence is unreliable and privacy-sensitive | Rely on provider events; report `:unverifiable` honestly. |
| Persisting baselines/state in new tables in v2.12 | Faster, smoother baselines | Schema change contradicts "read model, no new state"; migration burden across 3 packages | Compute on read; revisit only if query cost proves real (research-gated). |

## Baselines for Low-Volume Tenants

Recommendation (opinionated): **a layered, stateless-on-read decision with explicit "I don't know" outcomes**, not a statistical model.

1. **Floor first.** If the tenant had fewer than `min_expected` dispatches (default ~10) in the trailing baseline window (default 14 days), state is `:insufficient_data`. Never `:stalled`. For a tenant sending 3 mails a week, "zero in 24h" is normal, and the honest answer is "cannot tell". Document that the signal is for tenants with enough traffic, plus the unverifiable/unconfirmed query that works at any volume.
2. **Gap-based, not count-based, for low volume.** Compare *time since last dispatch* against the tenant's own historical inter-dispatch gap distribution (e.g. p95 or max of gaps over the baseline window, times a safety multiplier like 2-3x). This is the Healthchecks "period + grace" idea with the period learned from data. Works at low volume because it needs few points, and a quiet weekend appears as a long historical gap if the tenant has had weekends before.
3. **Hour-of-week bucketing only above a volume threshold.** For higher-volume tenants, bucket by (weekday, hour) over 4 weeks and alarm when the current window's count is 0 where the bucket median is high. Skip when buckets are sparse. Optional and deferrable.
4. **Grace and persistence.** Require the condition to hold for the full grace window; the signal is computed per call, so any debounce lives in the host's alerting. Do not build hysteresis state in the library.
5. **Overrides win.** Per-tenant config: `expected_min_interval`, `min_expected`, `enabled: false`. A tenant (or the whole app) can declare "silence is normal" or "alarm at 6h regardless". Config goes through `Mailglass.Config` (no `compile_env` elsewhere).
6. **Cold start.** Tenants younger than the baseline window report `:insufficient_data`.
7. **Separate the two clocks.** Dispatch silence uses the baseline above. Unconfirmed-age uses a *fixed* N (providers confirm in seconds to hours; a deferred message can be legitimately late for up to ~72h in SMTP retry behavior), so the unconfirmed query does not need volume statistics, only the confirmation-channel-alive guard.

Complexity: floor + gap approach LOW-MEDIUM; hour-of-week MEDIUM (defer). Compute entirely with SQL over `mailglass_deliveries (tenant_id, dispatched_at)`; verify with EXPLAIN against realistic row counts before committing to "no index".

## Feature Dependencies

```
Operator row projection exposes dispatched_at/delivered_at
    └──required by──> Admin surface shows signal / drill-down

Unconfirmed-delivery query (read model)
    ├──required by──> Telemetry event
    ├──required by──> Mix task
    ├──required by──> SupportSummary read ──> Admin signal card
    └──requires──> Confirmation-channel awareness (to avoid 100% noise for no-webhook tenants)

Volume baseline (floor + gap)
    └──required by──> Silence state ──> telemetry / mix task / admin

Moduledoc truth fix (orphan :queued) ──should land with──> read model (docs must name the real mechanism)

Provider-domain preflight ──independent of──> everything above (own phase, own research flag)
MG-REQ-B assertions ──independent (tests only)

Alert delivery / notifier ──conflicts──> milestone stop line and project scope (permanently out)
New ledger event for absence ──conflicts──> append-only, Anymail taxonomy
```

### Dependency Notes

- **Existing:** `Mailglass.Outbound.Delivery` (`dispatched_at`, `delivered_at`, `terminal`, `provider`, `status`), `Operator.Deliveries` projection and `outcome_groups`, `Operator.SupportSummary.summarize_tenant/1`, `Tenancy.scope/2`, telemetry whitelist conventions, `mix mail.doctor` / `mix mailglass.reconcile` task conventions, `Events.Reconciler` (orphan *events* only, not a substitute).
- `status` has no `:delivered` value; confirmation is `delivered_at` / `last_event_type`. The read model must key on `delivered_at IS NULL` plus terminal/bounced/suppressed/failed exclusion, and tests must cover each state.
- Telemetry must be added to the PII whitelist test and the Credo telemetry check; new event names go through the stability doc.
- Admin changes require rebuilt asset bundle only if new CSS classes are introduced; prefer existing components (Don't-do #6).

## MVP Definition

### Launch With (v2.12)

- [ ] Unconfirmed-delivery read model with terminal-state exclusions and confirmation-channel guard (`:unverifiable`) — flips the adopter, works without webhooks
- [ ] Silence state with floor + gap baseline and `:insufficient_data` — the "nothing delivered in N" half, truthful at low volume
- [ ] Opt-in telemetry event (no PII, closed state set documented in `api_stability.md`)
- [ ] Mix task with JSON output and exit codes
- [ ] Operator projection fields + `SupportSummary` read + admin signal card with filtered drill-down
- [ ] Truth fixes: orphan `:queued` moduledoc, MG-REQ-B assertions
- [ ] Guide recipe: wiring the telemetry/mix task to host alerting or a heartbeat monitor (documentation, not code)

### Add After Validation (v2.12.x)

- [ ] Provider-grouped breakdown — if adopters ask where the stall is
- [ ] `mix mail.doctor --delivery` entry — once the read API is stable
- [ ] Sender-domain provider preflight (one provider, mix task, fail-open) — only if research shows it cheap; otherwise a separate milestone
- [ ] Optional Oban cron worker recipe/module behind `OptionalDeps`

### Future Consideration (v3+ / not planned)

- [ ] Hour-of-week bucketed baselines for high-volume tenants — needs real volume data to tune
- [ ] Persisted baseline/state tables — only if on-read query cost is demonstrated
- [ ] Boot-time preflight — only as explicit opt-in, never default

## Feature Prioritization Matrix

| Feature | User Value | Implementation Cost | Priority |
|---------|------------|---------------------|----------|
| Unconfirmed-delivery read model + `:unverifiable` guard | HIGH | LOW-MEDIUM | P1 |
| Silence state + floor/gap baseline | HIGH | MEDIUM | P1 |
| Telemetry event | HIGH | LOW | P1 |
| Mix task + exit codes | HIGH | LOW | P1 |
| Operator projection fields | HIGH | LOW | P1 |
| Admin signal card | MEDIUM-HIGH | MEDIUM | P1 |
| Truth fixes (moduledoc, MG-REQ-B) | MEDIUM | LOW | P1 |
| Host-alerting guide recipe | MEDIUM | LOW | P1 |
| Provider-grouped breakdown | MEDIUM | LOW | P2 |
| doctor integration | LOW-MEDIUM | LOW | P2 |
| Provider preflight (fail-open, mix-only) | MEDIUM | HIGH | P2/P3 |
| Hour-of-week baselines | LOW-MEDIUM | MEDIUM | P3 |
| Persisted state | LOW | HIGH | P3 |
| Any notifier / marketing analytics | n/a | n/a | Permanently out of scope |

## Competitor Feature Analysis

| Feature | Provider dashboards (Postmark/SendGrid/Resend) | Sidekiq/Oban | Healthchecks-style monitors | Our Approach |
|---------|------|------|------|------|
| Per-message processed vs delivered | Yes (activity feed) | n/a | n/a | Already have `dispatched_at` vs `delivered_at`; surface in operator rows |
| Oldest-unfulfilled age | Not as a signal | Queue latency | "Late" state | Oldest unconfirmed age as the primary number |
| Absence of sender volume | Not that I found (unverified) | n/a | Core feature (period+grace) | Per-tenant gap-based silence with floor |
| Knows when confirmation channel is dead | No | n/a | n/a | `:unverifiable` state (unique) |
| Alert delivery | Yes | Via external APM | Yes | **No.** Telemetry + exit code only |
| State storage | Provider-side | Redis/DB | Service-side | None in v2.12; compute on read |

## Sources

- Repo, read this session (HIGH): `.planning/seeds/SEED-008-delivery-absence-detection.md`, `.planning/PROJECT.md`, `lib/mailglass/outbound/delivery.ex` (fields, status set), `lib/mailglass/operator/deliveries.ex` (projection, `outcome_groups`), `lib/mailglass/operator/support_summary.ex` (summarize_tenant and reads), `lib/mix/tasks/` listing.
- Sidekiq latency-as-oldest-job-age and alerting conventions (MEDIUM): GOV.UK Sidekiq latency runbook https://docs.publishing.service.gov.uk/manual/alerts/email-alert-api-high-queue-latency.html ; Prometheus alert rules https://samber.github.io/awesome-prometheus-alerts/rules/runtimes/sidekiq/ ; Datadog https://datadoghq.com/blog/monitor-sidekiq-with-datadog ; Cronitor https://cronitor.io/guides/monitoring-sidekiq
- Dead-man's-switch period+grace model, Prometheus `absent_over_time`, Oban lifeline/rescue concept, Anymail event normalization: general knowledge (MEDIUM; not re-fetched this session).
- Provider dashboard alerting scope (Postmark/SendGrid/Resend): general knowledge, unverified this session (LOW-MEDIUM). Worth a spot-check before any competitive claim appears in docs.

---
*Feature research for: delivery-absence detection in a transactional email framework*
*Researched: 2026-12-10*
