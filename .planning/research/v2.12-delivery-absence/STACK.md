# Technology Stack — v2.12 Delivery-Absence Signal

**Project:** mailglass (subsequent milestone; additions only)
**Researched:** 2026-12-10
**Overall confidence:** MEDIUM-HIGH (repo facts verified at source; provider endpoint details MEDIUM, see per-row notes)

## Bottom line

**No new Hex dependencies.** Every capability fits on what is already in `mix.exs`: `ecto_sql ~> 3.13`, `telemetry ~> 1.4`, `oban ~> 2.21` (optional, already gated by `Mailglass.OptionalDeps.Oban`), and the `:httpc` precedent already in `webhook/providers/ses.ex` with an injectable `:httpc_client` (`runtime.ex:95`). `:inets`/`:ssl` are already in `extra_applications`.

Zero or one migration: one optional partial index (V07) is the only possible schema artifact. No new column, no new table.

## Recommended Stack

### Core (all existing)
| Technology | Version (in repo) | Purpose | Why |
|---|---|---|---|
| Ecto / ecto_sql | ~> 3.13 | Stalled-delivery query + per-tenant volume baseline | Read-model over `mailglass_deliveries.dispatched_at/delivered_at`. Aggregate with `date_bin`/`date_trunc` fragments + `count/1`; no stats library needed. |
| :telemetry | ~> 1.4 | Opt-in absence event | Follow the locked convention `[:mailglass, :delivery, :absence, :check, :stop]` (or `:detected`); measurements = counts (`stalled_count`, `baseline_per_hour`, `window_count`), metadata whitelisted to `tenant_id`, `status`, thresholds. No PII (no recipient/from/subject). |
| Oban (optional) | ~> 2.21 | Optional periodic runner | Reuse the existing gateway. Add a cron-able worker module compiled only when `Oban.Worker` is loaded, same pattern as `Mailglass.Oban.TenancyMiddleware`. The worker only runs the check and emits telemetry. |
| Mix task | n/a | `mix mailglass.absence` (cron/CI-friendly, non-zero exit on absence) | Works without Oban; adopters schedule it via system cron, Fly machines, K8s CronJob. Mirrors `mix mailglass.reconcile`. |
| :httpc (OTP) | OTP 27 | Provider preflight GET | Already used in `ses.ex` with an injectable client module. Zero new deps and no Finch/Req/Hackney coupling. |

### Do NOT add
| Library | Why not |
|---|---|
| `req` / `finch` / `hackney` | Swoosh's HTTP client is the adopter's choice (optional dep of Swoosh). `Swoosh.ApiClient` exposes only `post/4`, so it can't do GETs anyway. Adding one would break the "no new HTTP stack" posture and the `--no-optional-deps` lane. `:httpc` is enough for one small JSON GET. |
| `telemetry_poller`, `quantum`, `crontab` | A library-owned scheduler means a named singleton (`name: __MODULE__`, banned by CLAUDE.md "Things Not To Do" #8) and drifts toward a notifier. Scheduling belongs to Oban cron or the adopter's cron. |
| `ex_aws` / `ex_aws_sesv2` / `aws_signature` | Needed only for SES SigV4. See SES below; defer. |
| `statistex`, `explorer`, anomaly-detection libs | The baseline is "median/percentile of hourly dispatch counts over trailing N days"; do it in SQL (`percentile_cont`) or in 15 lines of Elixir. |
| Any notifier (email/Slack/PagerDuty) | Multi-channel notification is permanently out of scope. The deliverable is a queryable signal, a telemetry event, and a mix task exit code. |

## Index analysis for the age-threshold query

Existing indexes on `mailglass_deliveries` (V01/V05):
- `(provider, provider_message_id)` unique partial
- `(tenant_id, last_event_at DESC)`  `mailglass_deliveries_tenant_recent_idx`
- `(tenant_id, recipient)`
- `(tenant_id, stream, terminal, last_event_at DESC)`
- `(idempotency_key)` unique (V05)

No index covers `dispatched_at`.

**Stalled query shape:**
```
WHERE tenant_id = $1
  AND delivered_at IS NULL
  AND dispatched_at <  now() - $threshold
  AND dispatched_at >= now() - $lookback     -- REQUIRED bounded lookback (e.g. 7d)
  AND terminal = false AND status IN (:sent, :dispatched)
```
**Baseline query shape:** `count(*) GROUP BY date_bin('1 hour', dispatched_at, ...)` over trailing N days, per tenant.

Recommendation, in order:
1. **Ship v2.12 with no new index, bounded by lookback.** For a stalled row, `last_event_at` equals the dispatch time (nothing newer happened; `last_event_type = :dispatched`). Express the window on `last_event_at` for the stalled query so the planner can use `mailglass_deliveries_tenant_recent_idx` as a pure range scan, and keep `dispatched_at` only as a secondary filter. Caveat: the baseline counts rows whose `last_event_at` has since advanced past dispatch, so it must filter on `dispatched_at` (heap filter within the tenant's recent range). At adopter volumes in a transactional library this is fine.
2. **If an EXPLAIN gate at ~1M rows/tenant shows the heap filter dominating, add V07:**
   `CREATE INDEX ... ON mailglass_deliveries (tenant_id, dispatched_at DESC) WHERE dispatched_at IS NOT NULL` (one index serves both queries; a second `WHERE delivered_at IS NULL` partial index is optional and tiny). This is an index-only migration. It still ships to adopters through the versioned migration system (new `v07.ex`; remember the `Migrations.Postgres` version range and installer/migration-generator tests), and it is a scoped exception to "no schema change". Decide at plan time with an EXPLAIN measurement, not up front.
3. Never scan unbounded: the lookback cap is the single most important perf guard, and it doubles as a correctness guard (ancient never-delivered rows from before webhooks were wired must not alert forever).

Webhook-less caveat: for an adopter with no webhooks, every row has `delivered_at IS NULL`. "Stalled" must therefore be defined relative to the tenant's own history (see PITFALLS-style baseline), or the check must report `:unknown/no_webhooks_observed` when the tenant's trailing window has zero delivered rows. Key design fact for features, no stack impact.

## Provider verified-domain endpoints (preflight)

Preflight is opt-in, post-boot (not inside `bootstrap!/0`, which is a synchronous validate-then-`:persistent_term.put` step), fail-open: one GET, short timeout (3-5 s), outcome in `{:verified, :not_verified, :inconclusive}`. Only `:not_verified` is loud (`Logger.error` + telemetry), and the check never raises. `:inconclusive` covers network errors, timeouts, 401/403, 429, 5xx, restricted keys.

Cost: one HTTPS GET, ~100-300 ms typical, no pagination needed for exact-name lookups where the API supports filtering. Run in a supervised `Task` via `Task.Supervisor` (already used by `deliver_later`) or from `mix mailglass.preflight`, so a slow provider never delays boot.

| Provider | Endpoint | Auth | "Verified" signal | Confidence | Gotcha |
|---|---|---|---|---|---|
| Resend | `GET https://api.resend.com/domains?limit=100` (cursor `after`) | `Authorization: Bearer re_...` | `data[].name` match + `data[].status` (`verified` expected; `not_started` seen in docs; full status list not on the page) and `capabilities.sending` | MEDIUM (official docs fetched; status enum not shown) | No single-domain-by-name lookup, so list + filter (page if `has_more`). Docs do not say whether sending-access-only keys may call it; treat 401/403 as `:inconclusive`. This is the exact provider in the GetFluent incident. |
| Mailgun | `GET /v4/domains/{name}` (US `api.mailgun.net`, EU `api.eu.mailgun.net`) | HTTP Basic `api:<key>` | `domain.state` (`active` vs `unverified`/`disabled`; docs page defines field but not enum) and `is_disabled` | MEDIUM | Region base URL must come from config (the repo's Mailgun adapter config already carries it, so reuse). Domain-scoped sending keys may be rejected: `:inconclusive`. |
| Postmark | `GET /domains` and `GET /domains/{id}` | **Account** token `X-Postmark-Account-Token`, NOT the server token | `DKIMVerified`, `ReturnPathDomainVerified` (note `DKIMVerified` stays true after DNS removal, so it is a weak signal) | HIGH (official docs) | Needs a different credential than the one Swoosh uses to send. Adopters typically only have the server token configured. Support only when an explicit `:account_token` is supplied; otherwise `:inconclusive` with a hint. Lowest value/cost ratio. |
| SendGrid | `GET /v3/whitelabel/domains?domain=<d>` (Domain Authentication) and `GET /v3/verified_senders` (single sender) | Bearer; key needs Sender Authentication read scope, not the mail-send-only scope | `valid: true` on the authenticated-domain record, or verified-sender `verified: true` | MEDIUM-LOW (official page 404'd during research; from API knowledge, must be re-verified at plan time) | Two different verification models (domain auth vs single sender), so preflight must check either. Mail-send-only keys 403, which is the common case: `:inconclusive`. |
| SES | `GET /v2/email/identities/{identity}` (SES v2 `GetEmailIdentity`) | **AWS SigV4**, IAM `ses:GetEmailIdentity` | `VerifiedForSendingStatus == true` and/or `VerificationStatus == "SUCCESS"` (docs verified) | HIGH on endpoint, but cost is high | Requires SigV4 signing: either `ex_aws`/`aws_signature` (new dep, banned above) or ~60 lines of hand-rolled `:crypto` HMAC. Identity may be the domain OR the full address; must check both; region-scoped; sandbox mode is a separate gate not reflected here. **Recommend deferring SES to a later milestone**; ship it as `:unsupported` (info log) in v2.12. |

**Recommended v2.12 provider scope:** Resend + Mailgun first (simple auth, one GET, matches the incident), SendGrid second (verify scopes live), Postmark only with explicit account token, SES deferred. Make the provider a narrow behaviour (`Mailglass.Deliverability.ProviderPreflight` with `check(domain, opts) :: {:verified | :not_verified | :inconclusive, detail}`), one module per provider, with an injectable HTTP client (reuse the `:httpc_client` seam) so the Fake-adapter-first release gate can cover it without network. Real-provider checks stay advisory (daily cron), consistent with D-13.

**Where credentials/From domain come from:** config has no `from`/`from_domain` key today (SEED-008 verified). Add opt-in keys through `Mailglass.Config`/`Schema` (NimbleOptions): `preflight: [enabled: false, provider: :resend, from_domain: "...", api_key: ..., timeout_ms: 4000]`. Do not read Swoosh mailer config implicitly (fragile, key shape varies per adapter); allow a `{M, F, A}`/fun for the key so adopters can point at their existing secret.

## Optional-deps gateway integration

- Oban cron worker: add to `lib/mailglass/optional_deps/oban.ex` in the same `if Code.ensure_loaded?(Oban.Worker)` conditionally-compiled section; the absence check core logic lives in a plain module (`Mailglass.Deliverability.Absence` or `Mailglass.Outbound.Absence`) callable from mix task, Oban worker, and tests. Credo `NoBareOptionalDepReference` stays satisfied because all `Oban.*` is inside the gateway module.
- Preflight and absence check need NO optional dep, so `mix compile --no-optional-deps --warnings-as-errors` is unaffected.
- No new `OptionalDeps.*` module is needed. If a future SES path adopts `aws_signature`, that is when a new `Mailglass.OptionalDeps.AwsSignature` gateway (`@compile {:no_warn_undefined, ...}` + `available?/0`) would be added, and not before.
- Telemetry handler failures must not break the check (existing contract); emit inside `Mailglass.Telemetry` span helpers.

## Operator projection (mailglass_admin)

No libs. Add `dispatched_at` and `delivered_at` to `delivery_projection` select in `lib/mailglass/operator/deliveries.ex` (~lines 83-95; note `outcome_groups` already collapses `delivered_at` to a boolean `delivery_confirmed`). Expose as DateTimes, not booleans; PII-free. Admin changes follow the existing token/asset rules (no bundle rebuild unless CSS classes change; do not blindly rebuild `app.css`).

## Truth fixes (no stack impact)

- Outbound moduledoc orphan-`:queued` reconcile claim: delete or correct the claim in `lib/mailglass/outbound.ex`; if v2.12 makes "queued > N" detectable via the same absence query, the doc can point at the new check, but only describe what the code establishes.
- MG-REQ-B: add assertions in existing component/layout tests for `text-decoration`, `max-width`/`width="600"`, `mso-line-height-rule`. Uses existing test deps (`lazy_html`, `floki`).

## Installation

```bash
# Nothing to install. No mix.exs dependency changes.
# Optional (only if EXPLAIN gate demands it): a new core migration step V07 (index only),
# shipped via the existing `mix mailglass.gen.migration` flow.
```

## Alternatives Considered

| Category | Recommended | Alternative | Why Not |
|---|---|---|---|
| HTTP client | `:httpc` with injectable module | Req / Finch | New dep, adopter-stack coupling, banned lint posture; one GET does not justify it |
| Scheduling | Oban cron (optional) + mix task | Library-owned GenServer/Quantum | Singleton registration banned; scheduling is adopter-owned |
| Baseline | SQL percentile / hourly buckets | Stats libs, ML anomaly | Overkill, new deps, unexplainable alerts |
| Surfacing | `:telemetry` event + mix exit code | Built-in email/Slack alert | Multi-channel notification is out of scope |
| Preflight site | Post-boot async Task / mix task | Inside `bootstrap!/0` | Adds startup network dependency to a sync validation path; refuse-to-boot is the wrong failure mode (fail open, loud log) |
| SES identity check | Defer | ex_aws dep or hand SigV4 now | Cost far exceeds value for v2.12; provider is not the incident provider |

## Sources

- Repo (verified at source, HIGH): `mix.exs` deps list, `lib/mailglass/migrations/postgres/v01.ex` and `v05.ex` (indexes), `lib/mailglass/optional_deps/oban.ex`, `lib/mailglass/runtime.ex` (bootstrap!, `:httpc_client`), `lib/mailglass/webhook/providers/ses.ex` (`:httpc` precedent), `lib/mailglass/operator/deliveries.ex`, `.planning/seeds/SEED-008-delivery-absence-detection.md`.
- Resend list domains: https://resend.com/docs/api-reference/domains/list-domains (MEDIUM)
- Postmark Domains API: https://postmarkapp.com/developer/api/domains-api (HIGH)
- Mailgun get domain: https://documentation.mailgun.com/docs/mailgun/api-reference/send/mailgun/domains/get-v4-domains--name- (MEDIUM; state enum not listed on page)
- AWS SES v2 GetEmailIdentity: https://docs.aws.amazon.com/ses/latest/APIReference-V2/API_GetEmailIdentity.html (HIGH)
- SendGrid domain authentication: official page returned 404; details from prior knowledge, LOW-MEDIUM, re-verify in phase research.
