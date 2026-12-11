# Phase 189: Admin Absence Surface - Context

**Gathered:** 2026-12-11 (autonomous; research-based decisions per CLAUDE.md Decision Policy)
**Status:** Ready for planning
**Mode:** auto. UI phase; brand v2.0 already decided, so no identity escalation: the card reuses existing components, tokens, words-first status. Owner reviews live screens at milestone close via a full-URL runbook (not a gate on this phase).

<domain>
## Phase Boundary

Show the selected account's delivery-absence verdict on the admin health overview in plain words and let the operator drill into the deliveries behind it. Delivers ABSS-03, ABSS-04. No new tables/columns/events/migrations; no telemetry from page views; read-only.
</domain>

<decisions>
## Implementation Decisions

Full evidence and file:line pointers are in `189-RESEARCH.md` (read it; its recommended design is adopted except where overridden below).

- **D-01 (all-clear gate):** `HealthOverview.overview/1` gains an `absence` attr (default nil). "No issues found" renders only when the absence state is exactly `:confirmed_flowing` (plus the existing issues-empty/complete/active conditions). nil, loading, unknown atoms and every other verdict get a non-all-clear title. The literal exists once in source. Mutation-proven. Additionally the all-clear is withheld when the stuck-queued count is above 0 or unknown (queue leg failed/loading), so the page never shows "No issues found" beside "emails are still queued". The non-flowing status headline reads "No failed emails recorded" (not "No problems recorded"), and the banned-phrase set for non-flowing states includes `no problems`.
- **D-02 (card):** new `HealthOverview.absence_card/1` between the observation row and the status section; copy from a closed `absence_copy/4` clause set keyed by verdict and reason covering all 7 verdicts plus loading; brand `voice.terms` ("email", "delivery report", "Account"), never "dispatched"/"unconfirmable" (`:unconfirmable` reads "Can't tell if emails are arriving"); status is a word first, mark/colour support it; icons only from those already in `heroicons-inline.js`; thresholds in copy come from `verdict_defaults/0` and the result `window`, never hardcoded.
- **D-03 (no account, ABSS-03 SC3):** the card lives only in the tenant-present branch; existing "Choose an Account" state for `:select_required`/`:none` is untouched and no absence read runs there. Never aggregates across tenants; stale async results from a previous account are discarded by a tenant tag.
- **D-04 (loading/failure):** `start_async` with a tenant-tagged result; outer timeout about 8s around `DeliveryAbsence.verdict/2` (no `telemetry: true`, so page views never fire the host's alert event); any failure/timeout/crash maps to `:unavailable` copy ("Can't check right now"), never healthy and never blocking the rest of the overview.
- **D-05 (drill-in, ABSS-04):** one new deliveries filter param `absence=awaiting_report|not_handed_off`. Core: `Deliveries.scoped_query/2` delegates to a new `@doc false DeliveryAbsence.restrict/3` reusing the private candidate and stuck-queued query builders, so list and verdict can never disagree; parity test: list total equals `read_tenant`'s count for each filter. The filter-form commit must preserve the param (hidden input). The card links with the filter for `:stalled` and `:unconfirmable` (awaiting_report) and for stuck-queued evidence (not_handed_off); `:silent`, `:quiet`, `:insufficient_data`, `:unavailable`, `:confirmed_flowing` have no drill-in link (nothing to list), except `:quiet` shows no link. The link is shown only when the relevant count is greater than 0.
- **D-06 (Storybook):** new `delivery_absence.story.exs` under `reference/demo_app/storybook/areas/` with all 7 verdicts plus loading, 375px first, realistic data, whole screens, one line per state; a new scenarios module rather than editing pinned manifest JSON; do NOT extend the pinned Axe selected-case set (record in the SUMMARY; a later plan owns that count).
- **D-07 (prohibition tests):** `phase189_absence_contract_test.exs` following `phase175_prohibition_contract_test.exs`: all-clear iff `:confirmed_flowing` across every verdict and reason; literal once in source; every failure shape renders unavailable, never healthy; no cross-tenant read incl. stale async result and a source scan; copy coverage for every verdict/reason plus banned words; filter/read-model parity; detector teeth (each detector flips under its mutation). No new ExUnit exclusion tag. Existing tests that encode the old all-clear (`health_overview_test`, `quick_view_projection_test @health_overview_keys`, `operator_live_test` at the cited lines) are updated by design.
- **D-08 (assets):** any new Tailwind classes require `mix mailglass_admin.assets.build`; run `--check`, inspect the diff and commit the rebuilt bundle only if intentional (token-parity bundle landmine). Prefer existing classes.
- **D-09 (admin test lane):** the full `mix verify.support_contract.admin` (not a subset) is the gate for admin changes; also run the admin tests directly.

### Claude's Discretion
Exact copy wording within brand voice, card layout details, hidden-input mechanics, scenario data.
</decisions>

<canonical_refs>
## Canonical References
- `.planning/phases/189-admin-absence-surface/189-RESEARCH.md` (adopted design, files, pitfalls)
- `mailglass_admin/lib/mailglass_admin/operator/health_overview.ex`, `operator_live.ex`, `lib/mailglass/operator/delivery_absence.ex`, `deliveries.ex`
- `docs/api_stability.md` verdict section; 187/188 CONTEXT; `brandbook/v2/brand.json`, `DESIGN.md`
- `mailglass_admin/test/mailglass_admin/phase175_prohibition_contract_test.exs` (template)
</canonical_refs>

<deferred>
## Deferred Ideas
- Axe selected-case extension; per-provider split; email/notifier anything; Phase 190 preflight.
</deferred>
