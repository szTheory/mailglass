---
id: SEED-008
status: active
planted: 2026-09-17
planted_during: v2.8 (Truthful Repo) scoping
trigger_when: when planning outbound operator evidence, deliverability, adopter onboarding, or delivery-audit work
scope: medium
source: real adopter incident (GetFluent, reported via cross-session field report 2026-09-15)
demand: CONFIRMED ADOPTER PULL — stated adoption trigger, escalated 2026-09-17
audit_acknowledged:
  milestone: v2.8
  at: 2026-09-19
  status: active
---

> **⚠ This is not a speculative feature idea. It is a blocked adoption with a named trigger.**
> See `## Adopter Pull (escalated 2026-09-17)` below before deprioritizing.

# SEED-008: Delivery-Absence Detection

> **Corrections and outcome, 2026-12-11 (v2.12, TRUTH-03).** The original text below is kept as written on 2026-09-17 for provenance. Where it is now wrong, a dated note sits beside the claim. Summary:
>
> - **Shipped in v2.12:** the absence signal. `Operator.DeliveryAbsence` read model with a closed seven-verdict set (Phases 186-187), `mix mailglass.absence` with exit codes 0/1/2, opt-in `[:mailglass, :delivery, :absence, :stop]` telemetry and `guides/delivery-absence-alerting.md` (Phase 188), and the admin health card with drill-in links (Phase 189). The `dispatched_at` and `delivered_at` operator projection also shipped (Phase 186).
> - **Corrected claim 1:** "the Operator row projection ... does **not** expose `delivered_at`/`dispatched_at`" is no longer true. Both are in the projection since Phase 186.
> - **Corrected claim 2:** any suggestion that Swoosh's HTTP client can make the provider preflight GET is wrong. `Swoosh.ApiClient` has only `post/4`, taking a `Swoosh.Email.t()`, and the Resend adapter builds only send and batch URLs. A preflight needs its own HTTP call.
> - **Preflight (capability 1): not built, cut.** Phase 190 recorded NO-GO: a Resend sending-only key gets 401 `restricted_api_key` on the domains endpoint, so the check would need a full-access key and mostly answer "can't tell". Boot-time refusal via `bootstrap!/0` is also not adopted (a network call there turns a provider outage into a crash loop). See `.planning/phases/190-sender-domain-preflight-gated-cuttable/190-CONTEXT.md` D-01 (decision, evidence, **flip rule**: re-open if Resend documents a read-only or domains-read scope usable by restricted keys, or a real adopter agrees to supply a full-access key) and D-06. Requirements PREF-02/03 are in Future Requirements.
> - **Alerting stays host-owned**, as the Design Cautions below required: mailglass ships a queryable signal, a mix task and a telemetry event, not a notifier.

## Why This Matters

**This is the first seed planted from a real adopter incident rather than an
internal idea.** That alone raises its weight.

GetFluent sent **zero transactional email for twelve days and could not tell.**
Swoosh's Resend adapter treats any 2xx as success
(`deps/swoosh/lib/swoosh/adapters/resend.ex:118`), so `deliver/1` returned
`{:ok, %{id: ...}}` throughout.

mailglass handles the *recording* side of this correctly. Verified at source:

- The send path writes `status: :queued` (`lib/mailglass/outbound/persistence.ex:20`),
  then after the adapter returns writes `status: :sent, last_event_type: :dispatched,
  dispatched_at: ...` (`persistence.ex:71-75`).
- `delivered_at` (`migrations/postgres/v01.ex:34`) **stays NULL** and `last_event_type`
  never becomes `:delivered` unless a provider webhook fires.
- So mailglass never *claims* delivery it cannot prove. The `dispatch ≠ delivered`
  doctrine is implemented faithfully.

**And it would still not have saved them.** Without webhooks wired, an adopter sees
twelve days of rows reading `:sent` / `delivered_at: NULL` — honest bookkeeping with
nothing raising a hand. The doctrine is worth nothing to an adopter who has not wired
webhooks, which is exactly the adopter most likely to need it.

The gap is not truthfulness. **It is the absence of an absence-signal.**

## The Two Unserved Capabilities

Both were independently identified by the adopter as things they would otherwise
build themselves. Verified as not existing upstream:

### 1. Sender-domain preflight

**DOES NOT EXIST as a provider-API check.**

> *Correction 2026-12-11:* still not built, and now a recorded decision rather than an open gap: Phase 190 NO-GO (`190-CONTEXT.md` D-01 and D-06, flip rule there). The boot-time `bootstrap!/0` site below is not adopted (D-04), and Swoosh's client cannot make the GET (`Swoosh.ApiClient` has only `post/4`).

- `mix mail.doctor` is DNS-only — SPF/DKIM/DMARC/MX/BIMI via `:inet_res.resolve/3`
  (`lib/mailglass/deliverability/resolver.ex:55`), on-demand, requires explicit
  `--domain`, and makes **zero HTTP calls**. No `/v3/domains`, no `ListIdentities`,
  no `verified_senders` anywhere in `lib/`. No provider is named in `deliverability/`
  at all.
- Boot runs `Mailglass.Runtime.bootstrap!/0` (`lib/mailglass/runtime.ex:22-46`) but
  validates only config schema, `:schema` identifier, and that the Repo adapter is
  Postgres.
- The config schema has **no `from`/`from_domain`/`sender` key at all**
  (`lib/mailglass/config.ex`); the only `sender_domain` is a rate-limit bucket
  (`config.ex:155`).

The adopter's framing is good: their `config/runtime.exs` already `fetch_env!`s
`EMAIL_FROM_ADDRESS`, so a missing value crash-loops. The ask extends *"is it set"*
to *"is it usable"* — check the configured From domain against the provider's
verified-domains endpoint and refuse to start if absent.

### 2. "Nothing delivered in N"

> *Correction 2026-12-11:* shipped in v2.12 (read model, verdicts, `mix mailglass.absence`, telemetry, admin health card). The text below describes the state on 2026-09-17.

**DOES NOT EXIST.** No zero-volume, stall, or age-threshold detection in core or admin.

- `mix mailglass.reconcile` sweeps **orphan webhook events** only — events with
  `delivery_id: nil` + `needs_reconciliation: true` (`lib/mailglass/events/reconciler.ex:58`).
  It queries *events*, not deliveries, so it requires webhooks to already be firing and
  cannot detect "dispatched but never delivered."
- No query anywhere selects deliveries stuck in `:queued`/`:sent` past an age threshold.
- `Operator.SupportSummary.summarize_tenant/1` gives failed-ingest counts, orphan
  backlog, and replay outcomes over 24h — nothing about volume falling to zero.
- Admin surfaces a passive empty state only
  (`mailglass_admin/lib/mailglass_admin/operator/deliveries_list.ex:73-101`).

Closest existing hook an adopter could build on:
`[:mailglass, :delivery, :feedback, :stop]` (`lib/mailglass/outbound/projector.ex:196`).

For a low-volume product, **zero deliveries is indistinguishable from low traffic**
without an explicit check. That is the core insight and it generalizes past this adopter.

## When to Surface

**Trigger:** when planning outbound operator evidence, deliverability tooling, adopter
onboarding, or delivery-audit work. Pairs naturally with `SEED-004` (sent-email snapshot
retention) — both answer "what actually happened to our mail?", from opposite ends.

## Design Cautions (if this is ever built)

- **Scope discipline.** "Alerting" drags toward multi-channel notification, which is
  permanently out of scope (PROJECT.md). The deliverable is a *queryable signal* and
  possibly a telemetry event / mix task — **not** a notifier.
- **Absence-detection needs a volume baseline**, or it pages every quiet weekend. Any
  design must confront "zero is normal for this tenant" or it becomes noise — the exact
  failure v2.8 exists to prevent.
- **Provider-API preflight adds an HTTP dependency to boot.** Today the deliverability
  path is deliberately zero-HTTP and provider-agnostic. A boot-time provider call is a
  real architectural change: it introduces a startup network dependency and a new failure
  mode. Consider opt-in, and consider failing open with a loud log rather than refusing
  to boot.
- **Two sharp edges an adopter hits today**, worth fixing regardless of this seed:
  Delivery `status` has **no `:delivered` value** — the set is
  `[:queued, :sent, :dispatched, :failed, :suppressed]` (`lib/mailglass/outbound/delivery.ex:54`),
  so confirmation lives in `last_event_type`/`delivered_at`; and the Operator row
  projection exposes `status`, `last_event_type`, `last_event_at` but **not**
  `delivered_at`/`dispatched_at` (`lib/mailglass/operator/deliveries.ex:83-95`).
  *Correction 2026-12-11:* the projection now exposes `dispatched_at` and `delivered_at` (Phase 186). The `status` set is unchanged.

## Adopter Pull (escalated 2026-09-17)

The adopter was asked whether either capability would change their adopt/don't-adopt decision, and
authorized escalating the answer. Their words, recorded because the specificity is the point:

> "Your answer changed our decision. We had this as *2.x may be cheaper than building our own*. It
> isn't, for the incident — dispatch-only, mailglass records the failure honestly but never detects
> it… **Either of the two above flips it back**, because either one turns honest bookkeeping into an
> actual signal."

**This is a stated adoption trigger, not a wish.** Shipping *either* capability converts one blocked
adopter. That is the strongest demand signal in the planning tree, and the only one sourced from a
production outage rather than from internal reasoning.

Two refinements they added that sharpen the design:

- **The preflight has a precedent in adopter code already.** Their `config/runtime.exs` uses
  `fetch_env!` for `RESEND_API_KEY` and `EMAIL_FROM_ADDRESS` precisely so a missing value crash-loops
  rather than failing silently. The ask is not novel behavior — it extends an instinct adopters
  already have from *"is it set"* to *"is it usable."* `bootstrap!/0` is the natural site.
  *(Correction 2026-12-11: not adopted; see the correction block at the top and `190-CONTEXT.md` D-04.)*
- **The absence-signal needs no new state.** `mailglass_deliveries` already carries `dispatched_at`
  and `delivered_at` as distinct columns, so *"rows dispatched more than N ago with `delivered_at`
  still NULL"* is a query over existing data. That materially lowers the implementation estimate —
  this is a read-model and a surface, not a schema change.

### Context: what this cost them to discover

The adopter also reported they came close to shipping *without* building their own stall detector,
because `lib/mailglass/outbound.ex`'s moduledoc claims orphan `:queued` rows are reconcilable via
`Events.Reconciler` at age ≥ 5min — a claim not backed by code. In their words: *"Had we read the
moduledoc and skipped building our own stall detector, we'd have shipped believing one existed."*

**That defect is already a committed v2.8 requirement (DOCS-05)** — independently found by internal
research before the adopter raised it. Their report is external confirmation that the v2.8
truthfulness thesis is not academic: a false claim printed beside a mechanism that does not establish
it nearly caused a second production outage at a second company. It is the same shape as the incident
that started this seed.

### Also recorded from the same exchange

- **The 1.x → 2.x upgrade fear was unfounded**, and this is worth surfacing to *all* capped adopters:
  `mailable.ex`, `message.ex` and `renderer.ex` have **zero commits since v2.0.0 across 484 commits**.
  The upgrade cost is the Postgres schema move, not API churn. The adopter called this "the single
  most useful fact in your report." If other hosts are capped at `~> 1.0` out of the same fear, saying
  this loudly in the upgrade guide is cheap and high-leverage.
- **MG-REQ-B (mail-client override defenses) is closed as already-shipped**, with a caveat: the
  defenses exist in `components.ex`/`layout.ex` but **no test asserts `text-decoration`,
  `max-width`/`width="600"`, or `mso-line-height-rule`**, and there is no container/section/layout
  test at all. The adopter recorded them as working-but-unguaranteed. Adding those assertions is small
  and fits the "claims are true or tested" rule — a natural candidate for a future milestone.

## Related

- `SEED-004` — sent-email snapshot retention (provider-independent message body)
- `.planning/research/JTBD-COVERAGE.md` — carries the absence job and the preflight gap (GAP-06) since 2026-12-11; the rest of that map is still stale
- `.planning/phases/190-sender-domain-preflight-gated-cuttable/190-CONTEXT.md` — preflight NO-GO and flip rule
- Adopter record: GetFluent `lib-requests/2026-09-15-mailglass.md`, SEED-009/SEED-010

---

*Planted 2026-09-17 during v2.8 scoping. Deliberately NOT in v2.8 scope — v2.8 is a
truthfulness milestone and this is product expansion. Recorded so the signal is not lost.*
