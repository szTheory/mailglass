# Requirements: mailglass

**Defined:** 2026-12-10
**Milestone:** v2.12 Delivery-Absence Signal
**Core Value:** Email you can see, audit, and trust before it ships.
**Source:** SEED-008; research in `.planning/research/v2.12-delivery-absence/SUMMARY.md`

## v2.12 Requirements

### Read model (ABSM)

- [x] **ABSM-01**: Operator delivery rows include `dispatched_at` alongside the already-projected `delivered_at`.
- [x] **ABSM-02**: An operator or host can read, per tenant, the deliveries dispatched more than N ago with no delivery confirmation, over a bounded lookback, excluding terminal, suppressed, failed, bounced, opened and clicked rows.
- [x] **ABSM-03**: Deliveries stuck in `:queued` are reported as a separate named finding from dispatched-unconfirmed ones.
- [x] **ABSM-04**: The read model is read-only, scoped by tenant, and never mixes tenants; a two-tenant fixture proves one tenant's stall is invisible to the other.
- [x] **ABSM-05**: Query cost is measured with EXPLAIN at about 1M deliveries per tenant, and the index (V07) decision is recorded with the evidence.

### Verdicts (ABSV)

- [x] **ABSV-01**: A closed verdict set (`:confirmed_flowing`, `:quiet`, `:stalled`, `:silent`, `:unconfirmable`, `:insufficient_data`, `:unavailable`) is documented in `docs/api_stability.md`, and only `:confirmed_flowing` is positive.
- [x] **ABSV-02**: A tenant whose confirmation channel has never been observed gets `:unconfirmable`, never `:stalled`.
- [x] **ABSV-03**: Silence is judged against the tenant's own dispatch history; below the sample floor the verdict is `:insufficient_data`, never `:silent`.
- [x] **ABSV-04**: An outage inside the baseline window cannot teach the baseline that silence is normal; twelve zero-send days after normal traffic never yields `:confirmed_flowing`.
- [x] **ABSV-05**: A read failure or timeout yields `:unavailable` and never renders as healthy.

### Surfaces (ABSS)

- [x] **ABSS-01**: An opt-in `[:mailglass, :delivery, :absence, :stop]` telemetry event carries counts, ages and the verdict, and no PII.
- [x] **ABSS-02**: `mix mailglass.absence` supports `--tenant`, `--window` and `--format json`, and exits 0, 1 or 2 per the verdict table.
- [x] **ABSS-03**: The admin health overview shows the verdict in words, drills down to the filtered deliveries, and shows a "select an account" state instead of aggregating across tenants.
- [x] **ABSS-04**: Storybook shows every verdict with realistic data, mobile-first.
- [x] **ABSS-05**: A guide recipe shows how to wire the exit code or telemetry to host-owned alerting; mailglass ships no notifier.

### Truth fixes (TRUTH)

- [x] **TRUTH-01**: The `Outbound` moduledoc no longer claims `Events.Reconciler` reconciles orphan `:queued` rows, and a contract test pins the claim to a real mechanism.
- [x] **TRUTH-02**: Mail-client override defenses (`text-decoration`, the fluid `max-width:600px` container, `mso-line-height-rule`) are asserted against rendered output with mutation-proven tests (MG-REQ-B).
- [ ] **TRUTH-03**: SEED-008's stale claims (the `delivered_at` projection and the Swoosh client suggestion) are corrected.

### Sender-domain preflight (PREF, gated; may be cut at go/no-go)

- [ ] **PREF-01**: A recorded go/no-go decides whether a sending-only Resend key can call the domains endpoint and whether the preflight is worth shipping.
- [ ] **PREF-02**: If go, `mix mailglass.preflight --domain <d> --provider resend [--strict]` reports `:verified`, `:not_verified` or `:inconclusive` as exit 0, 1 or 2, and fails open on network or auth errors.
- [ ] **PREF-03**: The preflight is never called from `Runtime.bootstrap!/0`, redacts the API key, and leaves `mix mail.doctor` zero-HTTP.

### Close-out (CLOSE)

- [ ] **CLOSE-01**: `guides/jobs.md` and `JTBD-COVERAGE.md` are refreshed for the absence signal, and the release close-out returns the ledger to `inactive`.

## Future Requirements

- Hour-of-week baselines (need real volume data)
- Oban cron-worker module behind `OptionalDeps.Oban`
- `mix mail.doctor --delivery`
- Provider-grouped breakdown display
- Preflight for Mailgun, SendGrid, Postmark (account token) and SES
- INSIGHT-01..03 (next-retry time, provider reason text, per-mailer rollups)

## Out of Scope

| Feature | Reason |
|---------|--------|
| Any alert sender (email, Slack, PagerDuty, webhook) | Drags toward multi-channel notification, permanently out of scope |
| Shipped scheduler or singleton process | `name: __MODULE__` singletons banned; drifts toward a notifier |
| Retry, dedup, ack, snooze or alert-history state | Notifier behavior |
| New `mailglass_events` rows for absence | Ledger is append-only and absence is not an observed fact |
| `:delivered` status value | Public API change; confirmation lives in `delivered_at` |
| Auto-failing or auto-retrying stuck deliveries | Mail may have been delivered; retry risks duplicate magic links |
| Boot-time provider API call that refuses to start | A provider outage would crash-loop the adopter's deploy |
| Persisted baseline or state tables | Compute on read; no schema change |
| Send-volume analytics or trend charts | Marketing-adjacent, out of scope |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| ABSM-01 | Phase 186 | Complete |
| ABSM-02 | Phase 186 | Complete |
| ABSM-03 | Phase 186 | Complete |
| ABSM-04 | Phase 186 | Complete |
| ABSM-05 | Phase 186 | Complete |
| TRUTH-01 | Phase 186 | Complete |
| TRUTH-02 | Phase 186 | Complete |
| ABSV-01 | Phase 187 | Complete |
| ABSV-02 | Phase 187 | Complete |
| ABSV-03 | Phase 187 | Complete |
| ABSV-04 | Phase 187 | Complete |
| ABSV-05 | Phase 187 | Complete |
| ABSS-01 | Phase 188 | Complete |
| ABSS-02 | Phase 188 | Complete |
| ABSS-05 | Phase 188 | Complete |
| ABSS-03 | Phase 189 | Complete |
| ABSS-04 | Phase 189 | Complete |
| PREF-01 | Phase 190 | Pending |
| PREF-02 | Phase 190 | Pending (gated on PREF-01 go) |
| PREF-03 | Phase 190 | Pending (gated on PREF-01 go) |
| TRUTH-03 | Phase 191 | Pending |
| CLOSE-01 | Phase 191 | Pending |

**Coverage:**
- v2.12 requirements: 22 total
- Mapped to phases: 22
- Unmapped: 0

---
*Requirements defined: 2026-12-10*
*Last updated: 2026-12-10 after roadmap creation (traceability filled, Phases 186-191)*
