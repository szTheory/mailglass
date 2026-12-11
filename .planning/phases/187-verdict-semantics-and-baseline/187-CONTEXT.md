# Phase 187: Verdict Semantics and Baseline - Context

**Gathered:** 2026-12-10 (autonomous; research-based decisions per CLAUDE.md Decision Policy)
**Status:** Ready for planning
**Mode:** auto (no interactive questions; two research agents synthesized)

<domain>
## Phase Boundary

Add a pure, read-only per-tenant verdict function over the Phase 186 read model plus bounded new reads. Every tenant gets exactly one verdict from a closed set; silence, missing webhooks and read failures can never render as healthy. Delivers ABSV-01..05. No telemetry, Mix task or UI (188/189). No new tables, columns or events.
</domain>

<decisions>
## Implementation Decisions

- **D-01 (closed set):** `:confirmed_flowing | :quiet | :stalled | :silent | :unconfirmable | :insufficient_data | :unavailable`. Only `:confirmed_flowing` is positive. Documented in `docs/api_stability.md` (new section) with a closed-set contract test (property: every fixture yields exactly one member; no other atom is reachable). Adding a verdict later is a semver-minor documented change.
- **D-02 (home and shape):** `Mailglass.Operator.DeliveryAbsence.verdict/2` (public, same module, Boundary-exported already) returning `%{verdict: atom, reason: atom, evidence: %{...counts/timestamps/days only}, as_of, window}`. `reason` is a small closed atom set per verdict for explainability (no PII, no strings from user data). `read_tenant/1` from 186 is unchanged in shape; new options are additive.
- **D-03 (precedence, first match wins):** `:unavailable` > `:insufficient_data` > `:silent` > `:unconfirmable` > `:stalled` > `:quiet` > `:confirmed_flowing`. Rationale: silence is provable from dispatch data alone, so a webhook-less tenant dark for 12 days is `:silent` (exit 1 later), not `:unconfirmable`. `:confirmed_flowing` requires positive evidence and the function has a raising fall-through so no path can default to healthy.
- **D-04 (thresholds, structure decided / numbers tunable via options and recorded):** unconfirmed-after N = 24h (keeps 186); deferral horizon 72h (`deferred_after_hours` additive option so `:deferred` rows are not flagged early); sample floor: fewer than 10 dispatches in the baseline window, or fewer than 3 active UTC days, or under 7 days of history -> `:insufficient_data`; a tenant silent for more than 60 days is `:insufficient_data`, not `:silent`. Numbers live as named module attributes with option overrides and are validated by the fixture matrix.
- **D-05 (confirmation proof, ABSV-02):** "a delivered confirmation was observed" = existence probe `EXISTS(tenant_id = $1 AND last_event_at >= S AND delivered_at >= S) LIMIT 1` using `mailglass_deliveries_tenant_recent_idx`, horizon 30 days. No delivered observed within horizon -> `:unconfirmable` regardless of volume (500 `:sent` rows and no confirmation is `:unconfirmable`, never `:stalled`). Do NOT use the events table (no type index, orphan events unprojected). Provider is NOT used (`deliveries.provider` is mostly nil); granularity is tenant-level. Per-provider split is deferred.
- **D-06 (`:stalled`):** requires a live confirmation channel (a delivered observed within the horizon) AND either (a) >= 3 candidates and >= 10% of dispatches in the 72h window unconfirmed, or (b) >= 3 dispatches in 72h and no delivered in the last 72h. A single straggler never blocks `:confirmed_flowing`.
- **D-07 (silence baseline, ABSV-03/04):** one new bounded daily-bucket query over the trailing 60 UTC days (<= 60 rows, tenant-scoped via `Tenancy.scope/2`, client-side timeout 5s, `dispatched_at` buckets). Baseline = lengths of CLOSED gaps between active days; the open run ending now is never part of the baseline (an ongoing outage cannot teach silence as normal); closed gaps >= 7 days are dropped. Envelope = `max(2, 2 x p90 gap)` capped at 10 days. `:silent` when zero-dispatch days since the last dispatch exceed the envelope. Judged against the tenant's own history, never a global constant.
- **D-08 (`:quiet`):** enough history, inside the envelope, and zero candidates requiring judgement (no volume to judge); non-positive but not alarming. `:confirmed_flowing` additionally needs delivered observed within the last 72h and unconfirmed fraction below threshold.
- **D-09 (`:unavailable`, ABSV-05):** every read is independent with a 5s client timeout; any raise, timeout or `{:error, _}` from any leg maps to `:unavailable` with `reason: :read_failed`. The verdict function is the ONLY place that rescues (186 forbade rescue in the read model). No surface may render it as healthy; a contract test asserts it is not in any positive set.
- **D-10 (index):** EXPLAIN the new probe and the daily-bucket query at 1M rows using the existing `mix mailglass.dev.explain_absence` machinery (extend it). Add partial V07 `(tenant_id, delivered_at DESC) WHERE delivered_at IS NOT NULL` ONLY if the probe exceeds 250 ms p50; as in 186, an "add" outcome records the evidence and files a todo, ships no migration here.
- **D-11 (tests):** a mutation-proven fixture matrix (~17 scenarios): 500 `:sent` no events -> `:unconfirmable`; twelve zero days after normal traffic -> `:silent` and never `:confirmed_flowing`; 6-day prior outage in baseline still `:silent` at 12 days; confirmation channel died 3 days ago -> `:stalled`; deferred rows at 30h (not candidates) and 80h (candidates); below sample floor -> `:insufficient_data` never `:silent`; all-`:queued` rows; two-tenant isolation; timeout -> `:unavailable`; boundary mutants on every threshold; closed-set property test. Each rule has a mutation that flips the verdict. No new ExUnit exclusion tag.
- **D-12 (docs):** `docs/api_stability.md` verdict section; moduledoc table; `guides/webhooks.md` note that delivered events must be enabled per provider (provider-side enablement is [ASSUMED] in research; documented as host responsibility, flagged for verification not asserted as fact).

### Claude's Discretion
Reason atom names; evidence map keys; exact file split (verdict logic may live in `lib/mailglass/operator/delivery_absence/verdict.ex` with `DeliveryAbsence.verdict/2` delegating, if it keeps modules small).
</decisions>

<canonical_refs>
## Canonical References
- `.planning/research/v2.12-delivery-absence/P187-PROVIDERS.md` (provider delivered-event audit; tenant-level granularity; probe predicate)
- `.planning/research/v2.12-delivery-absence/P187-THRESHOLDS.md` (defaults, truth table, fixtures F1-F17)
- `.planning/research/v2.12-delivery-absence/{SUMMARY,PITFALLS,FEATURES}.md`, `EXPLAIN-186.md`
- `.planning/phases/186-read-model-core-and-truth-fixes/186-CONTEXT.md` and summaries; `lib/mailglass/operator/delivery_absence.ex`
- `.planning/REQUIREMENTS.md` ABSV-01..05; `.planning/ROADMAP.md` Phase 187
</canonical_refs>

<deferred>
## Deferred Ideas
- Per-provider verdict split (`by_provider`): Phase 188 or later, since `deliveries.provider` is mostly nil.
- Telemetry, Mix task exit codes, admin card: Phases 188-189.
- Seasonality/weekday-aware baselines: out of scope; revisit only with evidence.
</deferred>
