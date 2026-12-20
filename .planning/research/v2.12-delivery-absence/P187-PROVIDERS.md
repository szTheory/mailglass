# P187 - Provider delivered-event availability and the confirmation predicate

Researched 2026-12-10 from code. Provider-side claims about what each ESP can emit are
[ASSUMED] unless a code line is cited; the repo mapper lines are [VERIFIED] (read this session).

## 1. Which providers can produce `:delivered` in mailglass

Valid webhook providers: `@valid_providers [:postmark, :sendgrid, :mailgun, :ses, :resend]`
(lib/mailglass/webhook/router.ex:71; plug.ex:83). Default mount is only `[:postmark, :sendgrid]`
(router.ex:72); mailgun/ses/resend are explicit opt-in (guides/webhooks.md:73).

Verbatim delivered mappers:
- Postmark: `defp map_record_type(%{"RecordType" => "Delivery"}), do: {:delivered, nil}` (providers/postmark.ex:200)
- SendGrid: `defp map_event(%{"event" => "delivered"}), do: {:delivered, nil}` (providers/sendgrid.ex:270)
- Mailgun: `defp map_event(%{"event" => "delivered"}), do: {:delivered, nil}` (providers/mailgun.ex:188)
- Resend: `defp map_event_type("email.delivered"), do: {:delivered, nil}` (providers/resend.ex:151)
- SES: `defp map_event_type("Delivery"), do: {:delivered, nil}` (providers/ses.ex:872); handled for both
  feedback (ses.ex:678) and event-publishing (ses.ex:763) shapes.

Persistence: `timestamp_field_for(:delivered) -> :delivered_at`, set once, never overwritten
(outbound/projector.ex:97-118). Projector only runs for matched deliveries; orphan events
(webhook before delivery row) skip projection until the reconciler (webhook/ingest.ex:54-64).
So `deliveries.delivered_at IS NOT NULL` is the persisted confirmation; `events.type='delivered'`
may also exist unprojected (orphans), which the deliveries-based predicate ignores (conservative).

So all five webhook providers CAN emit and mailglass CAN persist `:delivered`. Whether a given
tenant's account actually emits them is configuration outside mailglass:
- Postmark: Delivery webhook is a per-webhook-checkbox [ASSUMED]. SendGrid: "Delivered" is a per-event
  checkbox in Event Webhook settings [ASSUMED]. Mailgun: delivered webhook is per-event URL config [ASSUMED].
  Resend: per-event subscription [ASSUMED]. SES: delivery events only flow if a configuration set
  event destination (SNS) includes DELIVERY, plus an SNS subscription [ASSUMED]; SES then needs the
  SubscriptionConfirmation handshake (ses.ex:205-228).
- Consequence: "webhooks wired" is NOT the same as "delivered events wired". A tenant can have
  bounce/complaint webhooks and zero delivered events. Only the observed-event predicate is honest.

## 2. Adapters that can never produce delivered confirmation

- `Mailglass.Adapters.Fake`: `trigger_event/3` can simulate any type via the real write path
  (adapters/fake.ex:169-186), but nothing emits delivered unprompted. Test-only. Never `:stalled`.
- `Mailglass.Adapters.Swoosh` wraps any Swoosh adapter incl. SMTP (adapters/swoosh.ex:6). For responses
  without an `id` it mints `"mailglass-synthetic-" <> random` (swoosh.ex:111-113) and persists it as
  `provider_message_id` (outbound/persistence.ex:73). Synthetic ids can never match a webhook, so the
  delivery is structurally unconfirmable even if the tenant has webhooks for another provider.
  Detectable: `provider_message_id LIKE 'mailglass-synthetic-%'` (cheap, but a per-row predicate, not indexed).
- SES SMTP/API without SNS, Mailgun/Postmark/SendGrid/Resend without webhook mount or without the
  delivered event enabled: no delivered row, ever.
- Mailgun/SES/Resend not mounted (router default is postmark+sendgrid only): no ingestion at all.
- Caveat: `deliveries.provider` is NOT populated at dispatch: persist_dispatched sets only
  `status, last_event_type, provider_message_id, dispatched_at` (outbound/persistence.ex:66-76);
  `provider:` in `outbound.ex:301` is a broadcast/telemetry tag (`inspect(adapter)`, outbound.ex:413).
  Do not key verdicts on `deliveries.provider`; it is nil for most rows. [VERIFIED by reading both]

## 3. Is webhook ingestion per tenant, and what can the library know at read time

- Webhook routes are provider-per-path, mounted by the host app; tenant is resolved per request by the
  host callback `Mailglass.Tenancy.resolve_webhook_tenant/1` (webhook/plug.ex:295-318). Provider secrets are
  global app config (`config :mailglass, :mailgun, ...`, guides/webhooks.md:110-116), not per-tenant rows.
  There is NO tenant-level "webhooks configured" record. Adapter config is global, not per tenant.
- Therefore configuration cannot answer "does tenant T have a confirmation channel". Only observed
  history can. Observable signals, strongest first:
  1. any delivery of T with `delivered_at IS NOT NULL` (confirmation channel proven, ever);
  2. any event of T with type NOT IN (`:queued`,`:dispatched`) (webhook channel alive but maybe lacks delivered);
  3. any `mailglass_webhook_events` row for T (ingest alive; table has `tenant_id`, webhook_event.ex:40,58).
- Verdict logic (recommended):
  - Signal 1 absent over all retained history -> `:unconfirmable` (ABSV-02), regardless of dispatch volume.
    Signal 2/3 present without 1 is still `:unconfirmable` (delivered not enabled), optionally with a
    reason atom `:delivered_never_observed` vs `:no_webhook_traffic` in the detail map (not in the verdict set).
  - Signal 1 present but NOT within window W (recent history) while dispatches exist -> `:stalled`
    candidate; judge against baseline (silence vs own history) before `:stalled`/`:silent`.
  - Signal 1 within W and unconfirmed fraction/age normal -> `:confirmed_flowing`.

## 4. Where `:stalled` is provable vs only `:unconfirmable`

- Provable `:stalled`: tenant has previously received >=1 `:delivered` (any of the five providers) AND has
  >= sample-floor dispatches in window AND zero (or collapsed rate of) delivered in W. Evidence: the
  channel demonstrably worked once, so absence now is a real signal. Cannot distinguish webhook
  endpoint down vs provider-side deferral; verdict says "no confirmations", never "not delivered".
- Only `:unconfirmable`: never any delivered for T; Fake; Swoosh/SMTP with synthetic ids; unmounted
  providers; delivered event not enabled. mailglass cannot tell "not wired" from "wired but all lost".
- Edge: multi-provider tenant where only one provider's delivered is wired: tenant-level signal 1 is
  true, so the other provider's rows would read as stalled. Per-provider split is not possible from
  `deliveries.provider` (nil, see section 2); use `provider_message_id` synthetic prefix as the only
  cheap discriminator, or accept tenant-level granularity and document it. Recommend tenant-level.

## 5. Proposed predicate (tenant-scoped, bounded, index-friendly)

Existing indexes (migrations/postgres/v01.ex): deliveries `mailglass_deliveries_tenant_recent_idx
(tenant_id, last_event_at DESC)` (v01.ex:52), `tenant_stream_terminal_idx (tenant_id, stream, terminal,
last_event_at DESC)` (v01.ex:66), `provider_msg_id_idx` (v01.ex:44); events `tenant_recent_idx
(tenant_id, inserted_at DESC)` (v01.ex:114), `(tenant_id, delivery_id, occurred_at DESC)` partial on
deferred only (v03.ex:14). No index on `delivered_at` or events `type`. V07 was decided SKIP for the
candidate query (EXPLAIN-186.md:8).

Windowed observation (W = baseline window, <= lookback cap):
```sql
SELECT 1 FROM mailglass_deliveries
WHERE tenant_id = $1
  AND last_event_at >= $window_start      -- drives tenant_recent_idx
  AND delivered_at  >= $window_start      -- residual filter
LIMIT 1;
```
Sound because `last_event_at` is a monotonic max of event `occurred_at` (projector.ex:74-93), and
`delivered_at` is the `occurred_at` of the delivered event, so `delivered_at >= S` implies
`last_event_at >= S`. Cost: index scan newest-first, early exit on first hit; worst case (no hit)
walks the tenant's rows in W, the same bounded shape as the 186 candidate query (p50 117 ms at 1M).
Use Ecto `exists?` with `Repo.one(timeout: 5_000)` and `Tenancy.scope/2`, mirroring
delivery_absence.ex:122-141 (`@query_timeout_ms 5_000`, `Tenancy.scope(tenant_id)`).

"Ever observed" (ABSV-02), bounded by retention not window:
```sql
SELECT 1 FROM mailglass_deliveries WHERE tenant_id=$1 AND delivered_at IS NOT NULL LIMIT 1;
```
Without a `delivered_at` index this is a tenant-prefix scan; fine when a hit exists (early exit) but
worst case for exactly the tenant we care about (never confirmed, e.g. 500+ `:sent`, up to full tenant
size). Options: (a) cap with `last_event_at >= now - H` where H = long confirmation horizon (e.g. 30-90d)
and call it "not observed within H" (no migration; recommended default, honest wording);
(b) add V07 partial index `(tenant_id, delivered_at DESC) WHERE delivered_at IS NOT NULL`: tiny (only
confirmed rows), O(1) probe for both predicates. Recommend (a) for 187 and promote (b) only if EXPLAIN at
1M rows with zero delivered shows the (a) probe over ~250 ms (reuse the 186 rule). Phase 186 skipped V07
for a different query; this decision is separate and should be recorded in 187.

Do not use the events table for this: no `(tenant_id, type)` index, and orphan events are unprojected.

## 6. Planner notes

- Verdict inputs must be separate cheap reads (each <=5 s timeout, any raise/timeout -> `:unavailable`,
  never swallowed; ABSV-05): dispatch count in W, observed-confirmation probe, baseline buckets.
- `:unconfirmable` precedence: evaluate it before sample-floor/silence so 500 `:sent` + zero delivered never
  reads `:stalled` (success criterion 2).
- Baseline should count dispatches per day from `dispatched_at` over the tenant's own history and exclude
  days following an outage from the "silence is normal" learning (ABSV-04), not the confirmation channel.
- Add provenance to docs: provider enablement of delivered events is host-side setup; document per provider
  in guides/webhooks.md (delivered event must be enabled; SES needs SNS DELIVERY destination).

## Assumptions
A1 per-provider delivered-event enablement UI details (section 1). A2 SES configuration-set requirement.
A3 SMTP Swoosh responses carry no `id` (inferred from synthetic-id fallback, swoosh.ex:63-67).
