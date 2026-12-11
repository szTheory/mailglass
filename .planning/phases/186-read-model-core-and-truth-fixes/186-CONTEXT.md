# Phase 186: Read-Model Core and Truth Fixes - Context

**Gathered:** 2026-12-10
**Status:** Ready for planning

<domain>
## Phase Boundary

A pure, read-only, tenant-scoped read model, `Mailglass.Operator.DeliveryAbsence`, returns a tenant's dispatched-unconfirmed deliveries past N over a bounded lookback, plus stuck `:queued` deliveries as a separate named finding. Operator delivery rows gain `dispatched_at`. Query cost is measured with EXPLAIN at about 1M rows per tenant and the V07 index decision is recorded. The `Outbound` moduledoc and the mail-client override defenses become true-and-tested. Requirements: ABSM-01..05, TRUTH-01, TRUTH-02.

Not in this phase: verdicts, baselines and confirmation proof (Phase 187), telemetry, mix task, admin (188/189), preflight (190).

</domain>

<decisions>
## Implementation Decisions

Decided under CLAUDE.md Decision Policy (research-first, lock, escalate rarely) from `.planning/research/v2.12-delivery-absence/SUMMARY.md`. No owner question was needed: nothing here is ship/no-ship, brand identity, or a public-API fork the project goals leave open.

### Read model shape
- New module `Mailglass.Operator.DeliveryAbsence` at `lib/mailglass/operator/delivery_absence.ex`, beside `deliveries.ex` and `support_summary.ex`, mirroring `SupportSummary` (filters map or keyword, `as_of` input defaulting to `Mailglass.Clock.utc_now()`, required `tenant_id`, `Tenancy.scope/2`). — **Reversibility:** costly — the module and its result map become a Boundary export that admin and mix tasks call, so renaming later touches every consumer.
- Result is a plain map: `%{tenant_id, as_of, window: %{lookback_hours, unconfirmed_after_hours}, dispatched_unconfirmed: %{count, oldest_dispatched_at, sample_ids}, stuck_queued: %{count, oldest_inserted_at, sample_ids}}`. Verdict atoms are NOT part of this phase's result; Phase 187 adds them on top. `sample_ids` capped (default 20). — **Reversibility:** costly — Phase 187 to 189 build on these keys; additive keys stay cheap, renames do not.
- Candidate set is defined once, as a single private query function reused by count, oldest and sample reads: `status IN (:sent, :dispatched) AND dispatched_at IS NOT NULL AND dispatched_at <= as_of - N AND delivered_at IS NULL AND terminal = false AND last_event_type NOT IN (:bounced, :rejected, :complained, :unsubscribed, :failed, :opened, :clicked)`. `:deferred` stays a candidate. Suppressed and failed rows are excluded by the `status` filter. A positive later event (`:opened`, `:clicked`) counts as confirmation. — **Reversibility:** costly — the candidate definition is the doctrine behind every later verdict.
- Stuck `:queued` finding: `status = :queued AND inserted_at <= as_of - queued_after`, default `queued_after` 15 minutes, aged on `inserted_at` (a `:queued` row has no `dispatched_at`). Reported separately from dispatched-unconfirmed, never summed with it. It has its own bounded window: `queued_lookback_hours` default and hard cap 720 (30 days), so a long-stuck row stays visible after the 7-day dispatched window; the window is disclosed in the result (`window.queued_lookback_hours`) and the moduledoc, and the index pre-filter is `last_event_at >= as_of - queued_lookback`. Rows older than that are out of the finding by contract, stated plainly in the docs.
- Defaults: lookback 7 days (hard cap, never unbounded; larger requests are clamped), unconfirmed-after N 24h. These are function options, not `Mailglass.Config` keys. Phase 187 may revise N and the deferral horizon after its fixture spike; Phase 186 ships them as named module attributes with the options override. The query bound is the lookback cap, SQL aggregation, the sample cap and the client-side `timeout:` (not a server `statement_timeout`).
- Every query carries a lower time bound plus the tenant filter and a statement timeout (Repo-level `timeout:` option); counts aggregate in SQL; no `Repo.all` over the whole stalled set. A DB error or timeout raises/returns an error tuple for the caller (Phase 187 maps it to `:unavailable`); this phase never swallows it into an empty result.
- The module performs no writes: no `Repo.insert/update/delete`, no `mailglass_events` row. A contract test pins this.
- `:delivered` is NOT added to `@status_values` (public API change; confirmation lives in `delivered_at`).

### Tenancy and exports
- Requires an explicit `tenant_id`; raises on nil/blank like `SupportSummary.fetch_tenant_id!`. No unscoped bypass, no all-tenant sweep in this phase. The read model never lists tenants (Phase 188 loops `Operator.Tenants.list_tenants/2`).
- Add a Boundary export in `lib/mailglass.ex` (near lines 96-100) so `mailglass_admin` can call it later.
- Credo checks that apply and must be run, not grepped: `NoUnscopedTenantQueryInLib`, `NoDirectDateTimeNow` (use `Mailglass.Clock`), `RawRepoPrefixContract` (no SQL fragments for the candidate set), `NoPlanningArtifactComments`.

### Operator projection (ABSM-01)
- Add only `dispatched_at: delivery.dispatched_at` to `delivery_projection/1` in `lib/mailglass/operator/deliveries.ex`. `delivered_at` is already projected (line 144); SEED-008's claim that it is missing is stale. Do not add it to the `outcome_groups` group_by. Keep the existing `true | nil` flag convention. Add no new admin CSS classes in this phase (avoids the asset-bundle drift gate).

### Index (ABSM-05)
- Default: no new index, no migration. The existing `(tenant_id, last_event_at DESC)` index serves a lookback-bounded range scan because `last_event_at >= dispatched_at` for every row; `last_event_at` is a pre-filter only, the semantic predicates are heap filters.
- An EXPLAIN gate runs against a seeded table at about 1M rows for one tenant (plus noise tenants). The plan records plan text, timings and row counts under `.planning/research/v2.12-delivery-absence/EXPLAIN-186.md`. Decision rule: if the stalled-candidate query exceeds 250 ms at p50 on the local Postgres, or the plan shows the heap filter dominating, add V07 `(tenant_id, dispatched_at DESC) WHERE dispatched_at IS NOT NULL` using the V06 concurrent-index pattern and the installer/migration-generator tests (`@current_version` becomes 7). Otherwise record "skip V07" with the evidence. If the rule trips (decision "add"), this phase does NOT ship the migration: it records the evidence and decision in `EXPLAIN-186.md`, writes a todo `.planning/todos/2026-12-10-absence-v07-index.md` that carries the follow-up phase request (STATE.md is never hand-edited), and passes; V07 ships in its own reviewed phase (an adopter-facing migration is not bundled into a read-model phase). The artifact contract accepts `skip`, or `add` together with that todo file. No STOP and no owner question. — **Reversibility:** one-way — a published migration version cannot be unshipped; this is why measurement decides it.

### Truth fixes
- TRUTH-01: the `Outbound` moduledoc already says orphan `:queued` rows are not auto-reconciled (corrected in v2.8 DOCS-05). This phase updates that paragraph to point at the new stuck-`:queued` finding as the detection mechanism (still no auto-reconcile), and adds a contract test that pins every mechanism the moduledoc names to a callable that exists (`Mailglass.Events.Reconciler`, `DeliveryAbsence`).
- TRUTH-02: `test/mailglass/components/content_test.exs` already asserts `mso-line-height-rule` and `max-width`. Add the missing `text-decoration` and fluid-container assertions (the literal `width="600"` does not exist in the rendered output; see Research amendments) against rendered output (not source text), and prove each assertion by mutation (a test that removes the defense and sees the assertion fail, per the `phase175_prohibition_contract_test.exs` template). Commit kinds: `test:` for tests; `fix:` or `feat:` for any lib edit including the `Outbound` moduledoc (lib changes are never `docs:`).

### Verification (D-52)
- Everything is machine-observable: unit/property tests over every `{status, last_event_type, terminal}` combination for the candidate set, a two-tenant isolation test, a no-writes contract test, a moduledoc contract test, mutation-proven MG-REQ-B tests, and the recorded EXPLAIN evidence. No owner UAT rows.
- Use `Mailglass.Clock.Frozen`; watch the Clock global-impl async leak (empty time-window results are its signature). Local toolchain: `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27`.
- Commit kinds: `feat:` for the read model and projection, `test:` for the assertions, `docs:`/`chore:` for planning artifacts.

### Research amendments (2026-12-10, from 186-RESEARCH.md)
- MG-REQ-B asserts the fluid container defense (`width="100%"` plus `max-width:600px;width:100%`) because the rendered output has no `width="600"`; the component is NOT changed (a fixed width would regress mobile layout). `text-decoration` and `mso-line-height-rule` are asserted at their real call sites in `components.ex`. Mutation proof strips or alters the defense in the rendered HTML and asserts the predicate flips and the string changed. — **Reversibility:** reversible (test-only)
- The EXPLAIN gate runs from `dev/` as a Mix task or SQL script, not behind a new ExUnit exclusion tag (`test/support/suite_floor.ex` has a closed exclusion-tag allowlist). Research evidence on local Postgres 14 at 1.2M rows: about 54-83 ms warm, bitmap scan on `mailglass_deliveries_tenant_recent_idx`, V07 gave no improvement, so the default decision is skip V07; the executor re-runs the gate on the real Ecto schema and writes `EXPLAIN-186.md`. Keep the `last_event_at >= lookback_start` pre-filter (without it the planner seq-scans).
- The query timeout is the client-side `Repo` `timeout:` option; a server-side `statement_timeout` is not added in this phase. — **Reversibility:** reversible (internal option)
- Test fixtures: new `test/support/absence_fixtures.ex` with a GetFluent-shape builder; always pass an explicit `as_of` in tests (avoids the Clock async leak); backdate `inserted_at` and `last_event_at` together; hand-seeded rows keep `last_event_at >= dispatched_at`.
- Add one assertion to `test/mailglass/schema_isolation_integration_test.exs` exercising the new module on the `mailglass` schema leg.

### Decided autonomously
- [Read model] Q: "Where does the module live and what shape does it take?" → Selected: "operator/delivery_absence.ex, SupportSummary-shaped, as_of input" — reversible by a rename inside one package before Phase 187 consumes it
- [Read model] Q: "Sample id cap" → Selected: "20 ids, option override" — a constant behind an option
- [Read model] Q: "Stuck-queued age threshold" → Selected: "15 minutes on inserted_at" — a module attribute with an option override
- [Truth fixes] Q: "How to test MG-REQ-B" → Selected: "render components and assert on HTML, mutation-proven" — test-only change
- [Projection] Q: "Which fields to add" → Selected: "dispatched_at only" — additive map key

### Claude's Discretion
Exact test file names and fixture helpers; whether EXPLAIN seeding uses a mix task, a script under `dev/`, or an ExUnit tag excluded from the default lane (it must not run in the merge-blocking lane).

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets
- `Mailglass.Operator.SupportSummary` (`observation_context/1`, `fetch_tenant_id!`, `count_rows/2`) is the shape and helper precedent.
- `Mailglass.Operator.Deliveries.delivery_projection/1` (lines 129-149) and `scoped_query/2`.
- `Mailglass.Outbound.Delivery` schema: `dispatched_at`, `delivered_at`, `terminal`, `last_event_type`, `last_event_at`, `@status_values [:queued, :sent, :dispatched, :failed, :suppressed]`.
- `lib/mailglass/outbound/persistence.ex` (lines ~70-75) and `projector.ex` (~82-118) show how `dispatched_at` and `delivered_at` are latched.
- `test/mailglass/components/content_test.exs` lines ~93-152 already assert two of the defenses.

### Established Patterns
- Tenant-scoped reads: explicit `where tenant_id` plus `Tenancy.scope/2`.
- Time via `Mailglass.Clock`, injected `as_of`.
- Contract tests with mutation proof: `mailglass_admin/test/mailglass_admin/phase175_prohibition_contract_test.exs`.

### Integration Points
- Boundary export in `lib/mailglass.ex` (~96-100).
- `docs/api_stability.md` is updated in Phase 187 (verdict set), not here; this phase documents only module doc and moduledoc.

</code_context>

<specifics>
## Specific Ideas

The GetFluent incident shape (twelve days of `:sent` rows, `delivered_at` NULL, no webhooks) must be reproducible as a fixture in this phase, because Phase 187 reuses it for `:unconfirmable`.

</specifics>

<deferred>
## Deferred Ideas

- Verdicts, baseline, confirmation proof: Phase 187.
- Telemetry, mix task, admin card: Phases 188-189.
- Provider-grouped breakdown, hour-of-week baselines, persisted state: later milestones.

</deferred>
