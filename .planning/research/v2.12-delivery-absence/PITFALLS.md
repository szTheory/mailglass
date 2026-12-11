# Domain Pitfalls: Delivery-Absence Signal (v2.12)

**Domain:** Adding stall/absence detection to an existing transactional email framework (mailglass)
**Researched:** 2026-12-10
**Scope:** Pitfalls specific to adding this feature to the existing system. The 42 pitfalls in the root `PITFALLS.md` are not repeated.
**Confidence:** HIGH for codebase-derived facts (read from source and SEED-008). MEDIUM for provider behavior generalizations (not verified per provider this pass).

Facts checked in source: `Delivery` status set is `[:queued, :sent, :dispatched, :failed, :suppressed]` (no `:delivered`); `dispatched_at` and `delivered_at` are nullable `utc_datetime_usec`; deliveries indexes are `(tenant_id, last_event_at DESC)`, `(tenant_id, recipient)`, `(tenant_id, stream, terminal, last_event_at DESC)` and a unique `(provider, provider_message_id)`. **There is no index on `dispatched_at`.** `Operator.Deliveries` always scopes by `tenant_id` plus `Tenancy.scope/2`.

Phase labels below are suggested. Map to real phase numbers in the roadmap:
- **P-A** Read-model / query + truth fixes
- **P-B** Baseline + verdict semantics
- **P-C** Surfaces (telemetry, mix task, operator projection, admin)
- **P-D** Preflight (opt-in)

---

## Critical Pitfalls

### Pitfall 1: Treating `delivered_at IS NULL` as "not delivered" when the adopter has no webhooks
**What goes wrong:** The core query ("dispatched > N ago, `delivered_at` NULL") flags 100% of mail for every adopter without webhooks, and for providers that never emit a delivered event. The signal is permanently red and meaningless, which is exactly the noise v2.8 exists to prevent.
**Why it happens:** `delivered_at` NULL has three different meanings: not delivered, delivered but unconfirmed (no webhook), provider cannot confirm. The doctrine `dispatch != delivered` makes absence of confirmation look like evidence of failure.
**Consequences:** Adopters learn to ignore the signal. The GetFluent-type incident recurs because the real alarm is buried.
**Prevention:** Make the verdict a three-state tri-value, not a boolean: `:confirming` (this tenant/provider has produced at least one delivered/feedback event inside the lookback), `:unconfirmable` (no confirmation events ever, so stall by NULL-age is undefined), `:stalled`. Only evaluate the age rule for `:confirming` tenant-provider pairs. For `:unconfirmable`, report "cannot tell, webhooks not wired" with a pointer to wiring, never "stalled". Per-provider capability table: which providers emit `delivered` at all (verify per provider; do not assume).
**Detection:** Fixture test: tenant with 500 `:sent` rows, zero events ever -> verdict must be `:unconfirmable`, not `:stalled`. Warning sign in review: a query with only `delivered_at IS NULL` and an age predicate.
**Phase:** P-B (verdict semantics), proven in P-A fixtures.

### Pitfall 2: Counting non-stalled terminal states as stalled
**What goes wrong:** Rows with `status: :failed`, `:suppressed`, `:queued` (never dispatched), or with a terminal feedback event (`bounced`, `rejected`, `complained`, `unsubscribed`) are counted as "dispatched but never delivered". Suppressed rows have no `dispatched_at` at all. A bounced row has `delivered_at` NULL by design.
**Why it happens:** Query written against the two columns the seed names, ignoring `status`, `terminal`, and `last_event_type`.
**Consequences:** Inflated stall counts; a bounce storm is reported as "absence" (wrong remedy: it is a deliverability problem with its own evidence, already visible).
**Prevention:** Candidate set is `status in [:sent, :dispatched] AND dispatched_at IS NOT NULL AND delivered_at IS NULL AND terminal = false AND last_event_type NOT IN (terminal feedback set)`. Also treat `opened`/`clicked` or any later positive event as implied delivery (provider ordering races: opened can arrive without a stored delivered). Define the set once in one function and reuse in query, mix task, and admin.
**Detection:** Property test over every `{status, last_event_type, terminal}` combination asserting membership. Mutation: dropping any predicate must fail a test.
**Phase:** P-A.

### Pitfall 3: Confusing `:queued` orphans with `:sent` stalls (and re-asserting the false moduledoc)
**What goes wrong:** `Outbound` moduledoc claims orphan `:queued` rows are reconcilable by `Events.Reconciler` at age >= 5 min; that is not backed by code (Reconciler sweeps orphan *events*). A new feature that fixes the claim by saying "the absence signal covers it" would create a second untrue claim, since the signal keyed on `dispatched_at` never sees rows stuck in `:queued` (no `dispatched_at`).
**Why it happens:** Two distinct failure classes: (a) crash between insert and adapter call (`:queued`, `dispatched_at` NULL), (b) adapter accepted, provider never delivered (`:sent`). They share a UI word ("stuck") but need different queries.
**Consequences:** Truth fix lands with a new false claim; adopter again believes a mechanism exists.
**Prevention:** Two named detectors with separate docs: `stuck_queued` (age on `inserted_at`/`queued` timestamp) and `dispatched_unconfirmed` (age on `dispatched_at`). The moduledoc fix states plainly what exists and what does not. Contract test that greps the moduledoc claim against a callable that exists.
**Detection:** Fixture: row in `:queued` for 2 days must appear in `stuck_queued` and must NOT appear in `dispatched_unconfirmed`.
**Phase:** P-A (query split and DOCS truth fix together, same phase).

### Pitfall 4: A "stall" threshold N with no baseline pages every quiet weekend (and a baseline that is itself wrong)
**What goes wrong:** Two failure modes. (1) Fixed N hours on a tenant that sends 3 emails/week: mails sent Friday night are legitimately unconfirmed Monday. (2) Baseline built from a window that includes the outage itself (12 days of zero) learns "zero is normal", and the signal goes silent during the real incident, the exact GetFluent case.
**Why it happens:** Baseline computed over a trailing window ending now; no exclusion of anomalous periods; day-of-week seasonality ignored.
**Consequences:** Noise, or silent false negative at the worst moment.
**Prevention:**
- Express absence as a *rate comparison*, not zero-count: "N dispatched in window W, of which M confirmed; expected confirm ratio R from the tenant's own older history". Evaluate on **dispatch volume that exists**: if there is dispatched volume and confirmation ratio collapsed, that is a signal; if there is no dispatch volume at all, that is "no traffic", a separate verdict (`:quiet`), never `:stalled`.
- Baseline window must end before the evaluation window (lag it), and be same-weekday-aware (compare to the same hour-of-week buckets, or use a conservative minimum-volume floor `min_sample`).
- Minimum sample floor: below K dispatched rows in the window, verdict is `:insufficient_data`.
- "Zero dispatched" detection (the true absence-of-*sends* case) is opt-in per tenant with an explicit expected cadence the adopter configures, not inferred.
**Detection:** Test matrix: weekend-gap fixture, low-volume fixture, outage-poisons-baseline fixture (12 zero days must not yield `:ok`), single-send fixture. Warning sign: any code path returning `:ok`/`:healthy` when sample size is below floor.
**Phase:** P-B.

### Pitfall 5: Verdict says "healthy" when it merely lacks data (truthfulness inversion)
**What goes wrong:** The signal returns `:ok` / green for `:insufficient_data`, `:unconfirmable`, or "query errored". An absence detector that cannot see is worse than none: it manufactures false assurance, directly contrary to the v2.8 thesis.
**Why it happens:** Default-to-healthy in rescue/else branches; UI renders absence of a stall flag as a green check.
**Consequences:** An adopter believes mail is flowing. Second GetFluent outage with a mailglass green badge on screen.
**Prevention:** Closed verdict set with no "ok" synonym for unknown: `:confirmed_flowing | :stalled | :quiet | :insufficient_data | :unconfirmable | :unavailable`. Only the first may render as a positive. Error/timeout maps to `:unavailable`, never positive. Brand rule already in CLAUDE.md: status is a word, mark supports it. Document the set in `api_stability.md` (errors-as-contract convention) and add every value to a mutation-proven contract test (template: `phase175_prohibition_contract_test.exs`).
**Detection:** Test that every non-positive input class never maps to a positive verdict. Admin screenshot/contract test for each verdict's wording.
**Phase:** P-B (set + semantics), P-C (rendering).

### Pitfall 6: Dispatch != delivered doctrine violations in wording and data
**What goes wrong:** (a) Surfaces say "not delivered" or "undelivered" for unconfirmed rows; (b) a mix task or admin tile writes `delivered_at` / synthesizes a `:delivered`-like state to "resolve" stalls; (c) adds `:delivered` to the Delivery `status` enum (SEED notes the gap, tempting a drive-by fix); (d) projecting `delivered_at` NULL as `failed`.
**Why it happens:** Natural language shortcuts; the SEED itself lists the missing `:delivered` status as an "adopter sharp edge", which invites enum changes.
**Consequences:** Doctrine breach; enum change is a public contract/schema change the milestone promises not to make ("no schema change"); writes to events would violate append-only (SQLSTATE 45A01 if attempted on UPDATE).
**Prevention:** The detector is strictly read-only: no writes to `mailglass_events` or deliveries, no new events synthesized. Wording standard: "dispatched, not confirmed" (provider handed off, no confirmation received). Do not touch the status enum; expose `delivered_at`/`dispatched_at` in the operator projection instead (as the target features already state). Credo/grep contract: no `Repo.update`/`insert` in the absence module.
**Detection:** Lint/contract test that the module is read-only; copy test over all admin strings forbidding "undelivered", "not delivered", "lost".
**Phase:** P-A (read-only), P-C (copy).

### Pitfall 7: Unindexed full scan on the large deliveries table
**What goes wrong:** `WHERE dispatched_at < now() - N AND delivered_at IS NULL` has no supporting index (existing indexes lead with `tenant_id, last_event_at` or `tenant_id, recipient`). On a table of tens of millions of rows the mix task or an admin LiveView mount does a seq scan or large index scan; the admin tile runs on every mount/refresh; a telemetry poller runs it repeatedly.
**Why it happens:** "No schema change" promise tempts a query-only implementation; the cost is hidden at fixture scale.
**Consequences:** Admin page timeouts, DB load spikes, lock/conflict with partitioned or schema-isolated deployments, repo checkout starvation for the adopter's own app.
**Prevention:**
- Bound every query by a time window on an indexed leading path: `tenant_id = ? AND dispatched_at >= now() - W` (W small, e.g. 7d) -- a lookback cap, never unbounded.
- Add a partial index in a **new** migration (additive, not a change to existing columns): `(tenant_id, dispatched_at) WHERE delivered_at IS NULL AND terminal = false`. State clearly that "no new state" means no new columns; an additive index is a migration adopters must run, so treat it as a documented, versioned migration step (the repo has `migrations/postgres/vNN`), with `CREATE INDEX CONCURRENTLY` guidance. Decide in P-A with an EXPLAIN-based test, not by assumption.
- Aggregate with `COUNT(*) FILTER` in one pass, not per-row Elixir work; cap result rows (top-N sample ids); never `Repo.all` the stalled set.
- Statement timeout / `Repo.query` timeout on the detector; admin renders cached last result with "as of" rather than recomputing per mount; the telemetry emitter is a pull (`:telemetry_poller`-style/optional) not a hot loop.
- Check interaction with schema-isolation (`search_path`, v2.0 false-green lesson) and the Lock/partition gotchas in memory.
**Detection:** Seed 1M+ rows in a test and assert plan uses index (`EXPLAIN` contract) and wall time under budget. Warning sign: query lacking a lower bound on `dispatched_at`.
**Phase:** P-A (query + index decision); P-C (caching/timeouts on surfaces).

### Pitfall 8: Multi-tenant leakage in aggregates and baselines
**What goes wrong:** (a) A global baseline across tenants hides a single tenant's outage or leaks one tenant's volume into another's verdict. (b) The mix task prints cross-tenant data. (c) Telemetry metadata includes tenant volumes that the host forwards to a shared sink. (d) Query bypasses `Tenancy.scope/2` because it is an "aggregate", not a row list. (e) Tenant resolution via process dictionary in a mix task (no ambient tenant) silently falls back to a default/all tenants.
**Why it happens:** Operator read models already call `Tenancy.scope`; a new module written for system-level health forgets it. Mix tasks have no request context.
**Consequences:** D-09 violation (tenancy cannot be retrofitted); cross-tenant data exposure in admin.
**Prevention:** One entry point `Absence.evaluate(tenant_id, opts)` that requires tenant_id and applies `Tenancy.scope/2` like `Operator.Deliveries`; the mix task takes `--tenant` or iterates tenants **explicitly** through the tenancy behaviour's enumerator with per-tenant output; no `:all` mode without a loud, tested flag. Baselines are per tenant (and per stream: transactional vs operational vs bulk have different cadences). Cross-tenant test with two tenants, one stalled, one healthy: each sees only its own verdict.
**Detection:** Two-tenant fixture in every test of verdict, task, and admin; Credo-style check that new queries over `Delivery` include `tenant_id`.
**Phase:** P-A (scoping), P-B (per-tenant baseline), P-C (task/admin).

### Pitfall 9: PII in the absence telemetry event and mix-task/admin output
**What goes wrong:** To be "useful", the event or task includes sample recipients, subjects, or message ids of stalled rows; or stringifies an Ecto struct in a log line. Telemetry metadata whitelist (counts/statuses/IDs/latencies) forbids `:to`, `:recipient`, `:email`, `:subject`, etc. `recipient_domain` is borderline (identifies customers' employers).
**Why it happens:** Debugging convenience; mix task output mistaken for non-telemetry so rules relaxed; handler exception logging dumps metadata.
**Consequences:** PII in host telemetry sinks/APM; breach of locked convention.
**Prevention:** Event `[:mailglass, :delivery, :absence, :evaluated | ...]` measurements are counts and ages (ints); metadata is `tenant_id`, `stream`, `verdict`, `window_seconds`, `provider` (atom/name). Sample ids only as delivery UUIDs, and only in the mix task/admin, never in telemetry. Add the new event to the existing metadata whitelist test. Handler raising must not break detection (existing `Telemetry` safety wrapper; use it).
**Detection:** Existing whitelist contract extended with the new event; fixture row with a distinctive recipient string asserted absent from captured telemetry and from `mix` stdout (when not `--verbose`/admin).
**Phase:** P-C.

### Pitfall 10: Drifting into notifier/alerting scope
**What goes wrong:** "Opt-in telemetry event" grows a Slack/email/webhook sender, a scheduled Oban job that emails the owner, a retry/dedup/ack state machine, "alert history", "snooze", or a `notify:` config. Each one is multi-channel notification: permanently out of scope. Subtler form: persisting alert state (acknowledged, last_notified_at) = new tables and a notifier in disguise.
**Why it happens:** An absence signal is useless to some adopters unless something wakes a human; the pull to close the loop is real.
**Consequences:** Scope breach of a locked decision; a new support surface; "no schema change" promise broken.
**Prevention:** Written stop line in the plan: deliverables are (1) a pure function/read-model, (2) a telemetry event the host attaches to, (3) a mix task with exit codes (0 ok / non-zero stalled) so host cron/monitoring can drive alerting, (4) admin display. Document a copy-paste recipe for attaching host-owned alerting (documentation only) rather than shipping it. No new tables for alert state; no scheduler shipped by default (any periodic emitter is an optional, host-started child and not auto-supervised).
**Detection:** Review gate in plan: any plan task mentioning "send", "notify", "Slack", "email the operator", "ack", "snooze", "history" is rejected. Exit-code contract test for the mix task.
**Phase:** P-C (and a scope check at roadmap time).

### Pitfall 11: Mix task exit codes and output become an untested public contract
**What goes wrong:** The mix task is the only scripting surface; adopters wire it to cron and CI. Output format/exit codes drift, `:unconfirmable` returns 0 (looks fine), or Mix build-lock notices contaminate byte-compared stdout (known project flake).
**Prevention:** Specify exit codes per verdict (0 only for `:confirmed_flowing`/`:quiet`; distinct non-zero for `:stalled`, `:unconfirmable`/`:insufficient_data`, `:unavailable`), a `--format json` mode with a documented schema, and use the shared build-lock-strip test helper (#366). Document in `api_stability.md`.
**Detection:** Table-driven test verdict -> exit code; JSON schema test.
**Phase:** P-C.

---

## Moderate Pitfalls

### Pitfall 12: Timezone and window arithmetic errors
**What goes wrong:** Day/week baselines bucketed in server-local or adopter-local time; DST creates 23/25-hour days; "weekend" assumed Sat/Sun; `now()` in SQL vs `DateTime.utc_now()` skew; comparing `utc_datetime_usec` to naive datetimes; window math in `Date` instead of `DateTime`.
**Prevention:** All storage and windows in UTC; durations in seconds; baseline buckets are hour-of-week in UTC (no calendar days); never infer "weekend" from the locale, let the same-hour-of-week comparison absorb it. Inject time through the existing `Mailglass.Clock` (note memory: Clock global-impl async leak, where empty time-window results are the signature, so use the process-local/frozen clock pattern correctly and `async: false` where needed). Compute the threshold once in Elixir and pass it as a parameter rather than mixing SQL `now()` with app clock.
**Detection:** Tests with frozen clock across a DST boundary and a weekend gap; flake signature "empty window" means Clock leak.
**Phase:** P-B.

### Pitfall 13: Provider differences in what "confirmation" means (and `dispatched_at` semantics)
**What goes wrong:** Some providers deliver `delivered` events only on paid plans/with specific webhook config; some (SMTP relays) emit none; others emit only `bounce`. Event arrival can lag minutes to hours, and out-of-order (`opened` before `delivered`). A fixed N ignores per-provider latency; the Fake adapter also never confirms unless scripted.
**Prevention:** Per-provider (and per-adapter_ref) evaluation: confirmation ratio is computed within a provider bucket; N configurable per tenant/provider with a conservative default above worst-case provider latency; a provider capability note in docs verified from provider docs during P-B research. Treat "any later positive event" as confirmation (Pitfall 2). Keep provider names out of the core deliverability path except through a small capability map.
**Detection:** Fixtures per supported provider shape; Fake adapter lane stays the merge-blocking gate and must exercise all verdicts.
**Phase:** P-B (research flag: verify per-provider delivered-event availability).

### Pitfall 14: Webhook ingestion lag or outage reported as delivery stall (and vice versa)
**What goes wrong:** Webhooks broke (signature failures, orphan events, failed ingest) so confirmations stop arriving while mail is actually delivered; signal says "stalled" and the operator hunts the wrong thing. Conversely, existing `SupportSummary` shows failed-ingest counts that explain the stall but the two screens do not link.
**Prevention:** Verdict evidence includes a sibling fact: recent webhook ingest health (events received, failed ingests, orphan backlog from `SupportSummary`). Wording: "dispatched, not confirmed; webhook ingest shows N failures in the same window" as co-located evidence, without inferring cause. Do not auto-conclude.
**Phase:** P-B (evidence set), P-C (display).

### Pitfall 15: Fail-open vs boot-blocking preflight confusion
**What goes wrong:** Preflight added to `Runtime.bootstrap!/0` with a network call: provider API outage, rate limit, or restricted API key (send-only keys cannot list domains) crash-loops production boots and takes down the adopter's app, turning a safety feature into the outage. Or the opposite: fail-open swallows the failure silently (no log), recreating false assurance.
**Prevention:** Default off. When enabled: runs **after** boot (supervised Task / explicit `mix mailglass.preflight` / on first-send lazily), never in `bootstrap!/0`; strict timeout (a few seconds); three outcomes only: `:verified`, `:not_verified` (definitive negative from the provider: loud error log with a specific message, optional host-chosen `strict: true` to raise, the only boot-blocking path and only on a definitive negative), `:unknown` (network/auth/scope failure: warn, never block). Do not conflate "key lacks permission" with "domain not verified". No HTTP call at compile time or in tests without Mox/Bypass; keep `mail.doctor` zero-HTTP. Needs the From address, which has **no config key today**: do not invent one silently; derive from the configured sender only via explicit adopter config, not by sniffing the first sent message.
**Detection:** Tests: provider 500, timeout, 401, 403, and a definitive "unverified" each map to the right outcome; boot with network blackholed completes. Optional deps gate: preflight HTTP client behind `Mailglass.OptionalDeps.*` with `--no-optional-deps` lane green.
**Phase:** P-D (research flag: per-provider verified-domain endpoints and key-scope requirements; the milestone's own condition "only if cheap" should be decided by a go/no-go at the start of P-D).

### Pitfall 16: Preflight leaks secrets or turns provider-specific
**What goes wrong:** Logging request/response with API key; provider names creep into `deliverability/`; the preflight behaviour grows beyond one callback; the check is mis-cached and goes stale (domain later unverified).
**Prevention:** A single narrow optional behaviour callback (`verify_sender_domain/2`) implemented per adapter in the adapter's own module; redact headers; result memoized with TTL, not forever; telemetry metadata contains domain *status*, not the address. (Domain of From address is arguably non-PII but keep it out of telemetry anyway.)
**Phase:** P-D.

### Pitfall 17: Operator projection change breaks existing contracts
**What goes wrong:** Adding `dispatched_at`/`delivered_at` to `Operator.Deliveries` row projection changes a map shape consumed by admin, Storybook scenarios, and tests with line-keyed exceptions or source-text-grep drift guards; the stale admin bundle (`priv/static`) not rebuilt, or token-parity bundle landmine triggered by a blind rebuild.
**Prevention:** Add fields additively; update Storybook fixtures to realistic states (including `:unconfirmable` etc.); rebuild the admin bundle deliberately and verify with `mix mailglass_admin.assets.build --check`; run the full `verify.support_contract.admin` lane and full suite (baseline is zero failures). Admin copy through `brandbook/v2/brand.json` `voice.terms`; verdict shown as a word, not a color alone.
**Phase:** P-C.

---

## Minor Pitfalls

### Pitfall 18: MG-REQ-B assertions coupled to markup
**What goes wrong:** Tests for `text-decoration`, `max-width`/`width="600"`, `mso-line-height-rule` assert on exact inline CSS strings, breaking on harmless refactors, or assert something vacuous that passes when the defense is deleted.
**Prevention:** Mutation-prove each assertion (delete the defense, test must fail); assert on rendered output of container/section/layout components, not source text.
**Phase:** P-A (truth fixes group).

### Pitfall 19: Documentation overclaims the signal
**What goes wrong:** Docs/README/guides say "mailglass detects when email isn't delivered". It cannot: it detects *absence of confirmation* within configured thresholds, only when confirmation channels work.
**Prevention:** Claim-to-test mapping for every sentence in the guide; `guides/jobs.md` and JTBD-COVERAGE (stale, v1.2-era) updated together; state limits explicitly (no webhooks -> `:unconfirmable`).
**Phase:** P-C (docs) with truth review at close.

### Pitfall 20: Cross-package pin/release mechanics
**What goes wrong:** Core adds a function admin consumes; admin released against an older core.
**Prevention:** Admin requires the new core API via the `~>` pin; commit kinds `feat:` correct for release-please; do not hand-edit the release ledger.
**Phase:** Release close-out.

---

## Phase-Specific Warnings

| Phase Topic | Likely Pitfall | Mitigation |
|-------------|---------------|------------|
| P-A Read-model + truth fixes | 2, 3, 6, 7, 8, 18 | Single candidate-set definition; split `stuck_queued` vs `dispatched_unconfirmed`; bounded window + partial index decision with EXPLAIN test; tenant-required API |
| P-B Baseline + verdict | 1, 4, 5, 12, 13, 14 | Closed verdict set with tri-state; lagged/min-sample baseline; UTC hour-of-week; per-provider buckets; research flag on provider delivered-event support |
| P-C Surfaces | 5, 9, 10, 11, 14, 17, 19 | Telemetry whitelist; exit-code contract; no notifier; additive projection; copy tests |
| P-D Preflight | 15, 16 | Default off, post-boot, three outcomes, narrow optional callback, go/no-go decision up front |

## "Looks Done But Isn't" Checklist

- [ ] Tenant with webhooks never wired reports `:unconfirmable`, not `:stalled` and not green.
- [ ] 12-day zero-send/zero-confirm fixture does not yield a positive verdict (the GetFluent case replayed as a test).
- [ ] Quiet-weekend and low-volume fixtures do not yield `:stalled`.
- [ ] Failed/suppressed/bounced/queued rows are excluded or classified separately.
- [ ] Two-tenant isolation test passes for task, event, and admin.
- [ ] New telemetry event in the whitelist test; sentinel PII string never appears.
- [ ] EXPLAIN shows index use at 1M rows; query has a lower time bound and a timeout.
- [ ] No writes, no notifier, no new alert-state tables.
- [ ] Preflight off by default; boot succeeds with network blackholed; `--no-optional-deps` lane green.
- [ ] Every doc sentence about the signal maps to a test.

## Pitfall-to-Phase Mapping

| Pitfall | Phase |
|---------|-------|
| 1 no-webhook / unconfirmable | P-B |
| 2 terminal/suppressed rows | P-A |
| 3 queued vs sent, moduledoc | P-A |
| 4 baseline/quiet weekends/poisoned baseline | P-B |
| 5 healthy-by-default inversion | P-B, P-C |
| 6 dispatch != delivered | P-A, P-C |
| 7 query cost | P-A, P-C |
| 8 tenant leakage | P-A, P-B, P-C |
| 9 PII in telemetry/output | P-C |
| 10 notifier drift | P-C (scope gate at roadmap) |
| 11 mix task contract | P-C |
| 12 timezone | P-B |
| 13 provider differences | P-B |
| 14 webhook-outage conflation | P-B, P-C |
| 15, 16 preflight | P-D |
| 17 projection/bundle | P-C |
| 18 MG-REQ-B | P-A |
| 19 doc overclaim | P-C |
| 20 release mechanics | close-out |

## Sources

- `.planning/seeds/SEED-008-delivery-absence-detection.md` (adopter incident, design cautions) -- HIGH
- `.planning/PROJECT.md` v2.12 milestone block and Out of Scope -- HIGH
- `CLAUDE.md` (engineering DNA, telemetry whitelist, project memory notes on Clock leak, build-lock flake, admin bundle) -- HIGH
- `lib/mailglass/outbound/delivery.ex`, `lib/mailglass/migrations/postgres/v01.ex`, `lib/mailglass/operator/deliveries.ex` (read this pass) -- HIGH
- Provider delivered-event availability and verified-domain endpoints: not verified this pass -- LOW, flagged for P-B / P-D phase research
