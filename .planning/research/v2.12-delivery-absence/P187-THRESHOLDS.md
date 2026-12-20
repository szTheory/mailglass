# P187 Threshold Spike: verdict function defaults

Phase 187 input. Pure read, per tenant, closed set of seven verdicts. Tags: **decided** = a rule the plan may lock; **assumed** = a starting default the fixture matrix must validate and that the owner may change. Prior-art claims below are [ASSUMED] (training knowledge, not re-fetched this session). Repo facts were read from `lib/mailglass/operator/delivery_absence.ex` and the v2.12 SUMMARY.

## 0. Constraints from 186 (read this session)

- `read_tenant/1` returns counts and ids, no verdict. Lookback is clamped to 168h, `unconfirmed_after_hours` defaults to 24, queries use `@query_timeout_ms 5_000`, and DB errors raise. The candidate set already includes `:deferred` rows.
- 187 wraps this: `DeliveryAbsence.verdict/1` returns `%{verdict: atom, reasons: [...], evidence: %{...}}` plus the 186 maps. A `rescue` / `catch :exit` around the whole read maps `Postgrex.Error`, `DBConnection.ConnectionError`, `DBConnection.TimeoutError` and `:exit` timeouts to `:unavailable`. Programmer errors (a missing `tenant_id`) still raise. Decided.
- The 7-day cap cannot see a 12-day gap. Silence needs its own bounded daily-bucket read (section 3). The 186 queries are not changed except for one additive option (`deferred_after_hours`, section 1).

## 1. Unconfirmed-after N and deferral horizon

| Parameter | Default | Status |
|---|---|---|
| `unconfirmed_after_hours` N | 24 | decided (keeps 186; providers confirm in seconds to hours, N is ~100x the normal latency, so a live channel is never flagged for lateness) |
| `deferred_after_hours` | 72 | assumed (SMTP retry commonly gives up after ~3-5 days; 72h is the shortest horizon that does not flag normal greylist and retry delays) |
| `stall_window_hours` | 72 (the span `[as_of-72h, as_of-N]`) | assumed |

- Prior art: Healthchecks.io and Sentry Crons use "period + grace" and flag only when the grace expires. N is the grace on a confirmation that normally arrives in minutes. Prometheus `for:` and Datadog "no-data after X" use the same shape. Postmark and SendGrid guidance puts median delivery latency in seconds with a long tail of retries for deferred mail, which is why `:deferred` gets a separate, longer horizon.
- Mechanics: add the option `deferred_after_hours` to the 186 `candidate_query` as `where: d.last_event_type != :deferred or d.dispatched_at <= ^deferred_cutoff`. This is additive; the result keys do not change. N and the deferral horizon are function options, not `Mailglass.Config` keys (186 decision).

## 2. Sample floor and cold start (decided structure, assumed numbers)

`:insufficient_data` when the baseline window (section 3) has fewer than **10 dispatches** OR fewer than **3 distinct active UTC days** OR the oldest dispatch in it is younger than **7 days** (cold start). The floor is judged on the baseline window, not the evaluation window, so a fully silent tenant with history is not misread as "no data". The floor outranks silence, stall and unconfirmable (ABSV-03), but sits below `:unavailable`.

- 10 comes from the SUMMARY proposal; a percentile over fewer than ~10 gaps is a max and is easily poisoned. 3 active days stops a one-day burst of 10 from setting an envelope. 7 days gives at least one full weekly cycle.
- Known edge: a tenant silent for more than the 60-day baseline window falls to `:insufficient_data`, not `:silent`. Both are non-positive and exit 2; document it, do not extend the window.

## 3. Silence envelope: baseline from the tenant's own daily dispatch counts

**Bounded daily-bucket read (one query, at most 60 rows):** `select date_trunc('day', dispatched_at), count(*), count(*) filter (where channel_evidence)` over `tenant_id = ^t AND dispatched_at >= as_of - 60d AND last_event_at >= as_of - 60d AND not is_nil(dispatched_at)`, grouped by UTC day, under `Tenancy.scope/2` with the same 5s timeout. The `last_event_at` pre-filter reuses the 186 trick (`last_event_at >= dispatched_at`). The bucket is UTC only, so DST cannot create 23/25-hour days. Run it with an Ecto `fragment`, and check `RawRepoPrefixContract` / `NoUnscopedTenantQueryInLib` by running `mix credo --strict`.

**Cost [ASSUMED]:** EXPLAIN-186 measured ~54-83 ms warm for the 7-day scan at 1.2M rows. Scan cost scales with the rows in range, so 60 days is roughly 8x, an estimated 0.4-0.7 s at ~1M rows per tenant, inside the 5 s budget. The plan must re-run the 186 EXPLAIN harness on this query. If it exceeds ~1 s, re-open V07 `(tenant_id, dispatched_at DESC) WHERE dispatched_at IS NOT NULL`, since an index-only group-by would then pay for itself. Shorten the window only as a last resort.

**Baseline construction (decided):**
1. Window = 60 UTC days ending yesterday. Today is partial and excluded from the baseline.
2. Active days = days with count > 0. Statistic = **closed gaps** only: the zero-day runs between two active days (a run between adjacent active days is 0). The open run ending at `as_of` is the thing being judged and never enters the baseline, so an ongoing outage cannot teach itself as normal (ABSV-04).
3. **Outage exclusion:** discard any closed gap of **7 days or more**. 7 = the 186 lookback cap, so a gap longer than the detector can see is by definition an outage and not a cadence. A shorter prior outage (up to 6 days) is retained and costs at most a widened envelope, bounded by the cap in step 5.
4. `envelope_days = max(2, 2 x p90(retained gaps))`, nearest-rank, using the max when there are fewer than 10 gaps. [assumed numbers; the p90-with-2x shape is decided]. Median/MAD was rejected for v1: it models volume level and would need a volume-collapse rule. p90 on gaps is the dead-man's-switch period, and robust to one stray gap once there are 10 or more.
5. `envelope_days` is clamped to **10 days maximum** (assumed; chosen so the 12-day GetFluent gap is `:silent` even when one 6-day prior outage sits in the baseline).
6. `zero_days_now = date(as_of) - date(max(dispatched_at)) - 1`, floored at 0. `:silent` iff `zero_days_now > envelope_days`.

Worked: a daily sender gets envelope 2, so `:silent` after 3 zero days. A weekday-only sender (weekend gap 2) gets envelope 4, so `:quiet` over a long weekend and `:silent` at 5. A 12-day gap is `:silent` for every envelope up to the cap of 10. Not detected, by design: a partial volume drop (not zero). Hour-of-week baselines and persisted baselines stay deferred (SUMMARY).

## 4. Confirmation proof and stall rule

- `channel_evidence` (per row) [assumed, plan must confirm against which events the webhook path writes versus the adapter path]: `delivered_at IS NOT NULL OR last_event_type IN (delivered, bounced, complained, deferred, opened, clicked)`. A bounce webhook proves the channel is alive.
- Proof horizon = **30 days** (assumed; the SUMMARY proposed 14. 30 keeps a channel that died 20 days ago at `:stalled`, exit 1, instead of degrading to `:unconfirmable`, exit 2).
- `channel_seen` = any `channel_evidence` row dispatched in the proof horizon (derived from the same 60-day bucket read).
- `:stalled` requires `channel_seen` AND either of: (a) `stall_candidates >= 3` AND `stall_candidates / eligible >= 0.10`, where `eligible` = dispatches in the stall window (72 h) and `stall_candidates` = the unconfirmed ones past N (past the deferral horizon for `:deferred`) [assumed 3 and 0.10: healthy channels leave under 2% stragglers, and a dead channel leaves ~100%]; or (b) at least 3 dispatches in the last 72 h and the newest channel evidence is older than 72 h.
- A few stragglers on a live channel (one row in a thousand) are reported in the `dispatched_unconfirmed` counts and do not block `:confirmed_flowing`.

## 5. Precedence and truth table (decided order, with one deviation)

Order, first match wins: **unavailable > insufficient_data > silent > unconfirmable > stalled > quiet > confirmed_flowing**.

Deviation from the order suggested in the brief (unconfirmable > silent): `:silent` is provable from dispatch data alone and does not depend on webhooks. It is the more actionable finding (exit 1), and a webhook-less tenant gone dark for 12 days is exactly the incident. `:unconfirmable` is defined as "dispatches exist in the proof horizon and no `channel_evidence` has ever been seen", and it is reached only when the tenant is still sending.

| # | Condition (evaluated top-down) | Verdict | Positive | Exit |
|---|---|---|---|---|
| 1 | Any read raised, timed out or exited | `:unavailable` | no | 2 |
| 2 | Baseline dispatches < 10, or active days < 3, or history < 7 days | `:insufficient_data` | no | 2 |
| 3 | `zero_days_now > envelope_days` | `:silent` | no | 1 |
| 4 | Dispatches in proof horizon exist AND `not channel_seen` | `:unconfirmable` | no | 2 |
| 5 | `channel_seen` AND stall rule (a) or (b) | `:stalled` | no | 1 |
| 6 | No dispatch in the last 24 h (inside the envelope) | `:quiet` | no (neutral) | 0 |
| 7 | Otherwise | `:confirmed_flowing` | **yes, only this** | 0 |

Rule 7 is reachable only if rules 1-6 are all false, so each failure mode needs a named rule and a test to leave the positive branch. A new failure mode added later must add a row above row 7, never a default branch. Implement as a `cond` that ends in an explicit `:confirmed_flowing` guarded by positive evidence (dispatches in the last 24 h, `channel_seen`, newest channel evidence within 72 h), with an unmatched fall-through raising so a hole in the table cannot silently turn positive. `:quiet` is neutral (exit 0) but never rendered as "No issues found"; Phase 189 owns the copy.

Out of scope for the verdict: `stuck_queued`. It stays a separate named finding (186). A tenant whose rows are all `:queued` has no dispatches, so it lands on row 2 or 3, never on 7.

Per-provider split (SUMMARY: tenant verdict is the worst of its providers) is deferred to Phase 188 as an additive `by_provider` field. Per-provider delivered-event availability (SUMMARY gap 1) was not researched here; until it is, `:stalled` is provable only where `channel_seen` holds for the tenant [ASSUMED].

## 6. Fixture matrix (mutation-proven; frozen `Mailglass.Clock`, `async: false`, UTC dates)

| # | Fixture | Expected | Mutant it kills |
|---|---|---|---|
| F1 | 30 days x 100/day, 99% `delivered_at` set | `:confirmed_flowing` | default-branch positive |
| F2 | 500 `:sent`, zero events, spread over 14 days (GetFluent) | `:unconfirmable`, never `:stalled` | dropping the `channel_seen` guard |
| F3 | 30 days normal confirmed traffic, then 12 zero days | `:silent`, never `:confirmed_flowing` | open run included in baseline |
| F4 | F2 shape (webhook-less) then 12 zero days | `:silent` (precedence) | row 3/4 swap |
| F5 | 6 dispatches total; separately, a tenant sending 3/week with 5 zero days | `:insufficient_data`, never `:silent` | floor below silence |
| F6 | 1000/day for 5 days only (cold start) | `:insufficient_data` | missing history-age rule |
| F7 | Mon-Fri sender, 3 zero days over a long weekend | `:quiet` | envelope too tight (min 2) |
| F8 | Baseline holds a 6-day prior outage, then 12 zero days | `:silent` | no envelope cap |
| F9 | Baseline holds a 9-day prior gap, then a 5-zero-day weekday sender | gap dropped, envelope from other gaps | 7-day exclusion missing |
| F10 | Confirmed until day -3, then 100/day unconfirmed | `:stalled` | stall rule (b) |
| F11 | 50 `:deferred` dispatched 30 h ago (live channel); same rows at 80 h | 30 h: `:confirmed_flowing`; 80 h: `:stalled` | deferral horizon |
| F12 | 1 unconfirmed of 1000 on a live channel | `:confirmed_flowing` | count>0 trigger |
| F13 | Tenant A stalled, tenant B healthy | A `:stalled`, B `:confirmed_flowing`, no cross-read | missing `Tenancy.scope` |
| F14 | Repo raises `DBConnection.TimeoutError`, then `Postgrex.Error` (each sub-query) | `:unavailable`, never an empty-map healthy | `rescue` mapping |
| F15 | All 200 rows `:queued` (stuck) | `:insufficient_data` or `:silent`, never positive | queued counted as dispatch |
| F16 | Boundaries: 9 vs 10 dispatches; ages 23h59 vs 24h; envelope 10 vs 11 zero days; 9% vs 10% candidates | each side asserts its verdict | off-by-one on every default |
| F17 | Property: for every `{status, last_event_type, terminal, delivered_at}` combination, the verdict is in the closed set and `:confirmed_flowing` appears only when rules 1-6 are false | set closure | a new atom or a hole in the table |

## 7. Defaults at a glance

| Default | Value | Status |
|---|---|---|
| N | 24 h | decided |
| Deferral horizon | 72 h | assumed |
| Floor | 10 dispatches, 3 active days, 7 days of history | assumed numbers, decided structure |
| Baseline window | 60 UTC days, lagged by excluding today | assumed |
| Gap exclusion | closed gaps of 7 days or more dropped | decided (ties to the 186 cap) |
| Envelope | max(2, 2 x p90 gap), cap 10 days | shape decided, numbers assumed |
| Proof horizon | 30 days | assumed |
| Stall rule | at least 3 candidates and 10% in the 72 h window, or the evidence gap | assumed |
| Precedence | silent above unconfirmable | decided (deviates from the brief) |
| Read bound | one 60-day daily-bucket query, 5 s, max 60 rows | decided; cost assumed, measure in plan |

## 8. Open items for the planner

1. Confirm which `last_event_type` values only a provider webhook can produce (the `channel_evidence` list).
2. Re-run the EXPLAIN harness on the daily-bucket query; decide V07 on the result.
3. Owner to confirm the precedence deviation (silent above unconfirmable) and the 30-day proof horizon, or accept both under the Decision Policy as research-and-lock.
4. `docs/api_stability.md` must list the closed set, state that only `:confirmed_flowing` is positive, and state that the thresholds are function options, not config keys.
