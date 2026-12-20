# Phase 186: Read-Model Core and Truth Fixes - Research

**Researched:** 2026-12-10
**Domain:** Elixir/Ecto/Postgres read model inside the mailglass core package; ExUnit contract tests
**Confidence:** HIGH (all findings are in-repo reads or local Postgres measurements this session)

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
(Copied from 186-CONTEXT.md `## Implementation Decisions`; abbreviated headings kept, text verbatim.)

**Read model shape**
- New module `Mailglass.Operator.DeliveryAbsence` at `lib/mailglass/operator/delivery_absence.ex`, beside `deliveries.ex` and `support_summary.ex`, mirroring `SupportSummary` (filters map or keyword, `as_of` input defaulting to `Mailglass.Clock.utc_now()`, required `tenant_id`, `Tenancy.scope/2`).
- Result is a plain map: `%{tenant_id, as_of, window: %{lookback_hours, unconfirmed_after_hours}, dispatched_unconfirmed: %{count, oldest_dispatched_at, sample_ids}, stuck_queued: %{count, oldest_inserted_at, sample_ids}}`. Verdict atoms are NOT part of this phase's result; Phase 187 adds them on top. `sample_ids` capped (default 20).
- Candidate set is defined once, as a single private query function reused by count, oldest and sample reads: `status IN (:sent, :dispatched) AND dispatched_at IS NOT NULL AND dispatched_at <= as_of - N AND delivered_at IS NULL AND terminal = false AND last_event_type NOT IN (:bounced, :rejected, :complained, :unsubscribed, :failed, :opened, :clicked)`. `:deferred` stays a candidate. Suppressed and failed rows are excluded by the `status` filter. A positive later event (`:opened`, `:clicked`) counts as confirmation.
- Stuck `:queued` finding: `status = :queued AND inserted_at <= as_of - queued_after`, default `queued_after` 15 minutes, aged on `inserted_at`. Reported separately, never summed.
- Defaults: lookback 7 days (hard cap, never unbounded; larger requests are clamped), unconfirmed-after N 24h. Function options, not `Mailglass.Config` keys; named module attributes with options override.
- Every query carries a lower time bound plus the tenant filter and a statement timeout (Repo-level `timeout:` option); counts aggregate in SQL; no `Repo.all` over the whole stalled set. A DB error or timeout raises/returns an error tuple; never swallowed into an empty result.
- The module performs no writes. A contract test pins this.
- `:delivered` is NOT added to `@status_values`.

**Tenancy and exports**
- Requires explicit `tenant_id`; raises on nil/blank like `SupportSummary.fetch_tenant_id!`. No unscoped bypass, no all-tenant sweep. Never lists tenants.
- Add a Boundary export in `lib/mailglass.ex` (near lines 96-100).
- Credo checks that apply and must be run, not grepped: `NoUnscopedTenantQueryInLib`, `NoDirectDateTimeNow`, `RawRepoPrefixContract` (no SQL fragments for the candidate set), `NoPlanningArtifactComments`.

**Operator projection (ABSM-01)**
- Add only `dispatched_at: delivery.dispatched_at` to `delivery_projection/1`. `delivered_at` already projected (line 144). Do not add it to `outcome_groups` group_by. Keep `true | nil` flag convention. No new admin CSS classes.

**Index (ABSM-05)**
- Default: no new index, no migration. EXPLAIN gate at about 1M rows for one tenant (plus noise tenants); record plan text, timings, row counts under `.planning/research/v2.12-delivery-absence/EXPLAIN-186.md`. Rule: if stalled-candidate query exceeds 250 ms p50 locally, or heap filter dominates, add V07 `(tenant_id, dispatched_at DESC) WHERE dispatched_at IS NOT NULL` via the V06 concurrent-index pattern (`@current_version` becomes 7). Otherwise record "skip V07" with evidence.

**Truth fixes**
- TRUTH-01: update the `Outbound` moduledoc paragraph to point at the stuck-`:queued` finding as detection (still no auto-reconcile); contract test pins every mechanism the moduledoc names to a callable that exists (`Mailglass.Events.Reconciler`, `DeliveryAbsence`).
- TRUTH-02: add the missing `text-decoration` and `width="600"` assertions against rendered output, mutation-proven per the `phase175_prohibition_contract_test.exs` template. Commit kind `test:`/`fix:`.

**Verification (D-52)**: machine-observable only; `Mailglass.Clock.Frozen`; watch the Clock global-impl async leak; commit kinds `feat:` / `test:` / `docs:`/`chore:`.

### Claude's Discretion
Exact test file names and fixture helpers; whether EXPLAIN seeding uses a mix task, a script under `dev/`, or an ExUnit tag excluded from the default lane (it must not run in the merge-blocking lane).

### Deferred Ideas (OUT OF SCOPE)
- Verdicts, baseline, confirmation proof: Phase 187.
- Telemetry, mix task, admin card: Phases 188-189.
- Provider-grouped breakdown, hour-of-week baselines, persisted state: later milestones.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| ABSM-01 | `dispatched_at` in Operator delivery rows | One-line add in `delivery_projection/1`; extend `deliveries_projection_test.exs` (see Architecture) |
| ABSM-02 | Per-tenant dispatched-unconfirmed, bounded lookback, excludes terminal/suppressed/failed/bounced/opened/clicked | Candidate query + state-matrix test; measured plan shows no new index needed |
| ABSM-03 | Stuck `:queued` as separate finding | Second query on `status=:queued`, `inserted_at`; measured 11-60 ms |
| ABSM-04 | Read-only, tenant-scoped, two-tenant fixture | `DataCase` two-tenant test + no-writes contract (source scan + DB row-count/`xmin`/event-count check) |
| ABSM-05 | EXPLAIN at ~1M rows, V07 decision recorded | Preliminary evidence below recommends **skip V07**; executor must re-run via the gate script and record EXPLAIN-186.md |
| TRUTH-01 | Outbound moduledoc truthful + contract test | Existing paragraph at `lib/mailglass/outbound.ex:50-54`; test via `Code.fetch_docs` + `function_exported?` |
| TRUTH-02 | Mail-client defenses asserted on rendered output, mutation-proven | **`width="600"` does not exist in rendered output** (see Pitfall 1); pattern for mutation proof below |
</phase_requirements>

## Summary

The read model is a straightforward SupportSummary clone. Everything the planner needs to author it already exists in-repo: the helper shapes (`observation_context`, `fetch_tenant_id!`, `Tenancy.scope/2`, `Repo.one/all` facade that forwards `timeout:`), a fixture path (`Delivery.changeset/1` casts `status`, `dispatched_at`, `delivered_at`, `terminal`), and the Boundary export list. The index question was measured locally against 1.2M rows on Postgres 14.17: the existing `(tenant_id, last_event_at DESC)` index with a `last_event_at >= lookback_start` pre-filter gives 54-108 ms at a realistic volume (1M over 365 days) and 60-167 ms in a stress shape (1M within 30 days, 233k rows in the 7-day window). A V07 candidate index changed nothing (60-71 ms with, 60-83 ms without). Recommendation: **skip V07**, but the executor must re-run the gate and write EXPLAIN-186.md.

Three findings contradict or sharpen CONTEXT and need planner attention: (1) the rendered `container/1` never emits `width="600"`; the shipped defense is `width="100%"` plus `max-width:600px;width:100%`, so the TRUTH-02 `width="600"` assertion as worded would be false. (2) `test/support/suite_floor.ex` pins a closed allowlist of ExUnit exclusion tags (`@known_exclusion_tags`), so "an ExUnit tag excluded from the default lane" would require editing the allowlist and its contract test; a dev-only script/mix task avoids that. (3) The `phase175_prohibition_contract_test.exs` "mutation proof" is a detector-teeth pattern (run the detector over a known-violating string), not source mutation.

**Primary recommendation:** Ship `DeliveryAbsence` as one module with one private `candidate_query/2` and a second private `stuck_queued_query/2`; skip V07 unless the executor's re-run breaches 250 ms; run the EXPLAIN gate from a `dev/` script (not ExUnit); implement MG-REQ-B as pure "defense detector" functions with mutate-the-rendered-HTML teeth tests, asserting the fluid-container defense instead of `width="600"`.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Dispatched-unconfirmed / stuck-queued read | Database / Storage (query) | API / Backend (core lib module) | Counts/min/limit must aggregate in SQL; module only shapes the map |
| Tenant isolation | API / Backend (`Tenancy.scope/2` + explicit `where tenant_id`) | Database | Same pattern as `SupportSummary` |
| `dispatched_at` projection | API / Backend (`Operator.Deliveries`) | — | Additive map key |
| Index decision | Database / Storage | — | Measured, V07 only if gate trips |
| Moduledoc/MG-REQ-B truth | Tests (contract) | Docs | Claims pinned to callables / rendered output |

## Standard Stack

No new dependencies. Use what the repo already has: Ecto 3 query DSL, `Mailglass.Repo` facade, `Mailglass.Tenancy`, `Mailglass.Clock`, ExUnit + `Mailglass.DataCase`, `Phoenix.HTML.Safe` for rendering components in tests. **Package Legitimacy Audit: not applicable (no external packages installed).**

Environment: `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27` `[VERIFIED: .tool-versions:1-2 "erlang 27.3.4.13" / "elixir 1.18.4"]`.

## Architecture Patterns

### System Architecture Diagram

```
caller (admin/mix task, later phases) -- filters %{tenant_id, as_of?, lookback_hours?, unconfirmed_after_hours?, queued_after_minutes?, sample_limit?}
   |
   v
DeliveryAbsence.read/1 (name is planner's choice; keep one public fn + @doc false helpers like SupportSummary)
   |-- normalize_filters -> fetch_tenant_id! (raise ArgumentError on nil/blank)
   |-- as_of = Map.get(filters, :as_of) || Clock.utc_now()   (explicit as_of in tests)
   |-- lookback clamp (min(requested, @max_lookback_hours=168))
   |
   +--> candidate_query(tenant_id, window)  --- one private fn ---+--> count + min(dispatched_at)  (1 aggregate query)
   |                                                              +--> sample ids: order_by dispatched_at asc, limit 20
   +--> stuck_queued_query(tenant_id, window) -------------------+--> count + min(inserted_at), sample ids
   |
   all queries: where tenant_id == ^tid, Tenancy.scope/2, lower time bound, Repo.one/all(query, timeout: @query_timeout_ms)
   v
plain map (no verdict atoms); DB error propagates (raise) -- never coerced to empty
```

### Recommended Project Structure
```
lib/mailglass/operator/delivery_absence.ex     # new
lib/mailglass/operator/deliveries.ex           # +dispatched_at in delivery_projection/1 (line ~129-149)
lib/mailglass.ex                               # + Operator.DeliveryAbsence in Boundary exports (after Operator.SupportSummary, line ~100)
lib/mailglass/outbound.ex                      # moduledoc paragraph lines 50-54
test/mailglass/operator/delivery_absence_test.exs
test/mailglass/operator/delivery_absence_contract_test.exs   # no-writes + moduledoc contract
test/mailglass/outbound_moduledoc_contract_test.exs
test/mailglass/components/mail_client_defenses_test.exs      # MG-REQ-B (or extend content_test.exs / button_test.exs)
dev/mix/tasks/mailglass.dev.explain_absence.ex  (or dev/sql/ script)   # EXPLAIN gate, NOT ExUnit
.planning/research/v2.12-delivery-absence/EXPLAIN-186.md
```

### Pattern 1: SupportSummary-shaped context
`[VERIFIED: lib/mailglass/operator/support_summary.ex:372-411]` the precedent, quoted verbatim:
```elixir
defp normalize_filters(filters) when is_list(filters), do: Map.new(filters)
defp normalize_filters(filters) when is_map(filters), do: Map.new(filters)

defp observation_context(filters) do
  normalized = normalize_filters(filters)
  tenant_id = fetch_tenant_id!(normalized)
  ...
  as_of = Map.get(normalized, :as_of, Clock.utc_now())
  as_of = if match?(%DateTime{}, as_of), do: as_of, else: Clock.utc_now()
...
defp fetch_tenant_id!(%{tenant_id: tenant_id}) when is_binary(tenant_id) and tenant_id != "",
  do: tenant_id

defp fetch_tenant_id!(_filters), do: raise(ArgumentError, "tenant_id is required")
```
Use the same shape. Note `Map.get(normalized, :as_of, Clock.utc_now())` evaluates the clock even when `as_of` is passed; harmless.

### Pattern 2: Repo facade forwards options
`[VERIFIED: lib/mailglass/repo.ex:156,161,228]` `def one(queryable, opts \\ []), do: repo().one(queryable, put_prefix(opts))` and `defp put_prefix(opts), do: Keyword.put_new(opts, :prefix, Mailglass.Config.schema())`. So `Repo.one(query, timeout: 5_000)` reaches Ecto; `timeout:` is the DBConnection client timeout (raises `DBConnection.ConnectionError`/query cancelled), not a server `statement_timeout`. That satisfies "statement timeout (Repo-level `timeout:` option)" as CONTEXT words it. No `Repo.aggregate`-with-timeout surprises: `Repo.aggregate/4` exists (repo.ex:179) but a single `select: %{count: count(d.id), oldest: min(d.dispatched_at)}` via `Repo.one` is one round trip.

### Pattern 3: Candidate query (single definition)
Use Ecto DSL only (no `fragment` for the candidate set: `RawRepoPrefixContract`). Include the index pre-filter so the planner uses `mailglass_deliveries_tenant_recent_idx`:
```elixir
defp candidate_query(tenant_id, %{as_of: as_of, lookback_start: lb, unconfirmed_cutoff: cutoff}) do
  Delivery
  |> where([d], d.tenant_id == ^tenant_id)
  |> where([d], d.last_event_at >= ^lb)            # index pre-filter: last_event_at >= dispatched_at
  |> where([d], d.status in [:sent, :dispatched])
  |> where([d], not is_nil(d.dispatched_at))
  |> where([d], d.dispatched_at >= ^lb and d.dispatched_at <= ^cutoff)
  |> where([d], is_nil(d.delivered_at) and d.terminal == false)
  |> where([d], d.last_event_type not in ^@excluded_last_event_types)
  |> Tenancy.scope(tenant_id)
end
```
`status` is `varchar(255)` and `last_event_type` is `text` in the table `[VERIFIED: pg_dump of mailglass_test, mailglass_deliveries DDL]` with `Ecto.Enum` in the schema, so `in ^[atoms]` casts fine; `last_event_type` is `NOT NULL` so `NOT IN` has no NULL trap. `terminal` is `boolean NOT NULL DEFAULT false`.

Invariant the pre-filter depends on: `last_event_at >= dispatched_at` for real rows. `[VERIFIED: lib/mailglass/outbound/persistence.ex:60-75 and lib/mailglass/outbound/projector.ex:70-118]` dispatch writes `dispatched_at: event_occurred_at` and `Projector.update_projections` advances `last_event_at` monotonically to the same `occurred_at`. Hand-seeded test rows must preserve it (set `last_event_at >= dispatched_at`) or the matrix test will silently exclude them. For `:queued`, `last_event_at` is `Clock.utc_now()` at insert (`persistence.ex:22,228,243`) while `inserted_at` is stamped by Ecto a few ms later; backdate BOTH columns together in tests (`TestRepo.update_all`, which is legal on `mailglass_deliveries`; only `mailglass_events` is trigger-protected).

### Pattern 4: Status/event matrix coverage
Candidate columns: `status` (`:queued, :sent, :dispatched, :failed, :suppressed` `[VERIFIED: lib/mailglass/outbound/delivery.ex:46 "@status_values [:queued, :sent, :dispatched, :failed, :suppressed]"]`), `last_event_type` (`[VERIFIED: delivery.ex:33-47]` `:queued :sent :rejected :failed :bounced :deferred :delivered :autoresponded :opened :clicked :complained :unsubscribed :subscribed :unknown :dispatched :suppressed`), `terminal`, `delivered_at`. Generate the matrix as a comprehension over `status x last_event_type x terminal x delivered_at?` (5 x 16 x 2 x 2 = 320 rows, insert once per test, one `as_of`) and assert the candidate id set equals an independently written oracle (plain Elixir predicate over the same tuple). Oracle must be written from the requirement text (ABSM-02), not copied from the query.

### Anti-Patterns to Avoid
- `Repo.all` of the stalled set then `length/1` (locked out by CONTEXT).
- `DateTime.utc_now/0` anywhere (use `Clock`; `NoDirectDateTimeNow` allows only Clock modules).
- Comments/docs in `lib/mailglass/**` containing planning tokens (see Credo section).
- Unbounded lookback or `dispatched_at` lower bound omitted: without the `last_event_at >=` predicate the planner chose a **parallel seq scan** on 1.2M rows (measured, 42-52 ms warm here but unbounded growth).

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Tenant scoping | custom where | `Tenancy.scope/2` plus explicit `tenant_id ==` | Credo `NoUnscopedTenantQueryInLib` requires it |
| Time | `DateTime.utc_now` | `Mailglass.Clock.utc_now/0` + injected `as_of` | Credo + determinism |
| Time freezing | Process.put hacks | `Mailglass.Clock.Frozen.freeze/1` `[VERIFIED: lib/mailglass/clock/frozen.ex:20]` | per-process, async safe |
| Row fixtures | raw SQL | `Delivery.changeset/1 |> TestRepo.insert()` (casts `status dispatched_at delivered_at terminal` `[VERIFIED: delivery.ex:127-131]`) | keeps denormalized `recipient_domain` |
| Fixtures through real lifecycle | hand-rolled state | `Mailglass.Outbound.Projector` as in `deliveries_projection_test.exs` | truthful projection columns (use for the GetFluent-shape fixture) |

## Common Pitfalls

### Pitfall 1: `width="600"` is not in the rendered output (TRUTH-02)
**What goes wrong:** CONTEXT/SEED-008 say to assert `width="600"`. `[VERIFIED: lib/mailglass/components.ex:84-89]` `container/1` renders outer `<table role="presentation" width="100%" ...>` and inner `<table role="presentation" width="100%" ... style="max-width:600px;width:100%;mso-table-lspace:0pt;mso-table-rspace:0pt;">`. `grep -rn 'width="600"' lib` returns nothing. The existing test (`content_test.exs:143-153`) already asserts `max-width:600px;width:100%` and `width="100%"`.
**How to avoid:** Assert the actual defense (fluid inner table: `width="100%"` attribute AND `max-width:600px` in the same table's style, parsed from rendered HTML with `LazyHTML`/`Floki`, not a loose substring). Do NOT add `width="600"` to the component (it would regress fluid mobile layout). Planner should state this deviation explicitly in the plan; it is a test-wording correction, not a scope change, and SEED-008's claim is exactly the sort of stale text TRUTH-03 (Phase 191) later corrects. Flag for confirmation: see Assumptions A1.
**Where each defense actually lives:**
- `mso-line-height-rule:exactly`: `components.ex:122` (section td), `:273` (heading style), `:298` (text style). Existing assertion covers section only (`content_test.exs` around line 93).
- `text-decoration:none` on the button `<a>`: `components.ex:347` (`html_style`); `text-decoration:underline` on link: `:461`, `:467`; reset `a { color: inherit; text-decoration: none; }` in `lib/mailglass/components/layout.ex:57` (head CSS, rendered by `email_layout/1`). No test renders `email_layout` today (`grep` found none) and no test asserts any `text-decoration`.
- `button_test.exs` renders via `Components.button()` with `base_assigns/0`; reuse that helper for `text-decoration:none`.

### Pitfall 2: The "mutation proof" template is detector-teeth, not source mutation
`[VERIFIED: mailglass_admin/test/mailglass_admin/phase175_prohibition_contract_test.exs:1-82]` the file defines pattern lists, then `describe "detectors have teeth (fail-first proof)"` loops `{patterns, known_violation}` and asserts `violations(violation, patterns) != []`, plus a negation test. It never edits source. Copy that structure: write each defense as a pure predicate `defense_present?(html)`; the teeth test takes real rendered HTML, applies a mutation (`String.replace(html, "text-decoration:none;", "")`, remove `mso-line-height-rule:exactly;`, change `max-width:600px` to `max-width:none`), and asserts the predicate flips to false. Also assert the mutation actually changed the string (`refute mutated == html`) so a no-op mutation cannot pass vacuously. For the layout reset, mutate the `<style>` rule. This satisfies PITFALLS 18 ("assert something vacuous that passes when the defense is deleted") `[VERIFIED: .planning/research/v2.12-delivery-absence/PITFALLS.md:156-159]`.

### Pitfall 3: Suite-floor exclusion-tag allowlist
**What goes wrong:** adding `@moduletag :explain_1m` and excluding it in `test/test_helper.exs` (`base_exclusions`, lines ~47-62) trips `SuiteFloor` violation `:exclusion_allowlist_unknown_tag`, because `@known_exclusion_tags` in `test/support/suite_floor.ex:245-257` is a closed set `[VERIFIED: suite_floor.ex:245-257 — :requires_workspace :public_only :phase_164_proposal_boundary :phase_164_installed_production_boundary :phase_165_installed_production_boundary :phase_165_controlled_host :flaky :migration_roundtrip]`, checked by set equality in both directions.
**How to avoid:** keep the 1M-row EXPLAIN gate out of ExUnit. Use a `dev/` Mix task or SQL script (dev/ is compiled in dev and test: `mix.exs` `elixirc_paths(:test) = ["lib", "credo_checks", "test/support", "dev"]` `[VERIFIED: mix.exs:120-121]`; existing precedent `dev/mix/tasks/mailglass.repo.hygiene.ex`, `mailglass.audit.ex`, `mailglass.trust.run.ex`). If an ExUnit gate is nonetheless chosen, the plan must also edit `@known_exclusion_tags` and `suite_floor_contract_test.exs` and the CI lane docs; not recommended.
Also: executed floors are 1576/1575 with only a `+40` nudge (not a failure) on growth, so adding tests is safe `[VERIFIED: suite_floor.ex:286-289,312]`.

### Pitfall 4: Clock global-impl async leak
`Mailglass.Clock.utc_now/0` resolves frozen process value, else `Mailglass.Config.clock()` global impl, else System `[VERIFIED: lib/mailglass/clock.ex:25-30]`. `Frozen` is process-dictionary based `[VERIFIED: clock/frozen.ex:20-24]`, so it only protects the test process. For this module pass **explicit `as_of`** in every test and never rely on `Clock` inside the query path; then no leak is possible. Use `Clock.Frozen.freeze/1` only for the one test that proves the default (`as_of` omitted -> `Clock.utc_now()`), inside the test process, with `on_exit` unfreeze.

### Pitfall 5: Schema-isolation lane
The `mailglass` schema leg runs the whole suite with `search_path` isolated. The read model uses the `Repo` facade (prefix injected) so it works, but add one assertion to `test/mailglass/schema_isolation_integration_test.exs` next to the existing SupportSummary checks (lines ~228-238, ~303-313) so the new module is exercised under `@prefix`.

### Pitfall 6: Do not fabricate rows with `last_event_at < dispatched_at`
See Pattern 3. A seed helper `insert_delivery!(attrs)` should default `last_event_at` to `max(dispatched_at, inserted_at)` and raise if a test sets it earlier, so a matrix row is never excluded for the wrong reason.

## Code Examples

### GetFluent-shape fixture (reused by Phase 187)
Twelve days of `:sent` rows, `delivered_at` NULL, no webhook events: insert `status: :sent, last_event_type: :dispatched, dispatched_at: d, last_event_at: d, delivered_at: nil, terminal: false` for `d` spread over `as_of - 12 days .. as_of - 1 hour` (e.g. 3 per day). Expected with `as_of` fixed, N=24h, lookback 7d: only rows with `dispatched_at` in `[as_of-7d, as_of-24h]` count; rows older than the lookback are intentionally invisible (assert that explicitly - it documents the cap). Put the builder in `test/support/` (e.g. `Mailglass.TestSupport.AbsenceFixtures`) so Phase 187 imports it; `test/support` is in `elixirc_paths(:test)`.

### No-writes contract
Two layers: (a) source scan of `lib/mailglass/operator/delivery_absence.ex` asserting no `Repo.insert|update|delete|insert_all|update_all|delete_all|multi|transact` and no `Events.append`; this is the cheap guard, with a teeth test that the scanner flags a synthetic offending string; (b) behavioural: snapshot `TestRepo.aggregate(Delivery, :count)`, `max(updated_at)`, `TestRepo.aggregate(Event, :count)` before/after a call over a seeded set and assert unchanged. Both are machine-checkable.

### Moduledoc contract (TRUTH-01)
`Code.fetch_docs(Mailglass.Outbound)` -> moduledoc string (`{:docs_v1, _, :elixir, _, %{"en" => doc}, _, _}`); assert it mentions `Mailglass.Events.Reconciler` and `Mailglass.Operator.DeliveryAbsence`, assert it does NOT contain a claim that the Reconciler reconciles orphan queued deliveries (negative regex with teeth test on a known-bad sentence), and assert each named mechanism resolves: `Code.ensure_loaded?(Mailglass.Events.Reconciler)` with `function_exported?(..., :find_orphans, 1)` `[VERIFIED: lib/mailglass/events/reconciler.ex:60 find_orphans(opts \\ []) and :117 attempt_link/1]`, and the public `DeliveryAbsence` entrypoint. Current paragraph `[VERIFIED: lib/mailglass/outbound.ex:50-54]`: "An orphan `:queued` Delivery row between Multi#1 and the adapter call is not currently auto-reconciled. `Mailglass.Events.Reconciler` resolves a distinct failure class ... A stuck `:queued` row today requires manual operator intervention." Keep "not auto-reconciled", replace the last sentence with a pointer to the stuck-`:queued` finding. Moduledoc is in `lib/mailglass/` so the `NoPlanningArtifactComments` banned tokens apply (below). Existing precedent for moduledoc-reading tests: `test/mailglass/stability_contract_test.exs:5` (`Code.fetch_docs`). Also `Outbound` is in the stability contract (public verbs listed lines 33-51), so do not touch public function inventory.

## EXPLAIN Evidence (preliminary, this session)

Environment: Postgres 14.17 (Homebrew) on `localhost:5432`, already running (`pg_isready` accepting); Docker not used. CI uses `postgres:16-alpine` `[VERIFIED: .github/workflows/ci.yml:208]`, so the executor's recorded run should note the server version and treat 14.17 numbers as indicative. Scratch DB `mg186_scratch` was created from `pg_dump -s -t mailglass_deliveries mailglass_test`, then dropped (verified gone).

Seeding technique that works (note the trap: referencing `random()` in a flattened LATERAL re-evaluates it per reference and produced 0 stalled rows; materialize into a temp table first):
```sql
CREATE TEMP TABLE s AS
  SELECT g, TIMESTAMP '2026-12-10 12:00' - (random()*365 * interval '1 day') AS t
  FROM generate_series(1,1200000) g;           -- scenario B: random()*30
INSERT INTO mailglass_deliveries (id,tenant_id,mailable,stream,recipient,recipient_domain,provider,
  last_event_type,last_event_at,terminal,dispatched_at,delivered_at,metadata,inserted_at,updated_at,status)
SELECT gen_random_uuid(), CASE WHEN g<=1000000 THEN 'tenant-a' ELSE 'tenant-'||(g%20) END,
  'M','transactional','u'||g||'@x.test','x.test','postmark',
  CASE WHEN st THEN 'dispatched' WHEN g%50=0 THEN 'bounced' WHEN g%7=0 THEN 'opened' ELSE 'delivered' END,
  t + interval '5 seconds', (g%50=0 AND NOT st), t,
  CASE WHEN st OR g%50=0 THEN NULL ELSE t + interval '5 seconds' END,
  '{}', t - interval '1 second', t, 'sent'
FROM (SELECT g,t,(t > TIMESTAMP '2026-12-10 12:00' - interval '12 days' AND g%10<>0) AS st FROM s) x;
-- plus 40 status='queued' rows for tenant-a spaced one minute apart; then VACUUM ANALYZE
```
Seed time was seconds-scale and the table+indexes were 371 MB; no need for batching.

| Scenario | Rows in tenant-a 7d window | Query | Plan | Time |
|---|---|---|---|---|
| A: 1M over 365d, stalled last 12d | 19,239 | count+min | Bitmap Index Scan `mailglass_deliveries_tenant_recent_idx` -> Bitmap Heap Scan, 4,430 rows removed by filter | 108 ms cold (13.5k buffers read), then ~54 ms |
| A | | sample (ORDER BY dispatched_at LIMIT 20) | same bitmap scan + top-N sort | 54 ms |
| A | | stuck queued (26 matches) | same index, 19,213 removed by filter | 11 ms |
| B: 1M over 30d, stalled last 12d | 233,475 | count+min | Parallel Bitmap Heap Scan (3 workers) | 167 ms cold, then 60-83 ms (3 runs: 83/70/60) |
| B | | sample | parallel bitmap | 62 ms |
| B | | stuck queued | parallel bitmap, 77,816 removed | 60 ms |
| B + V07 index `(tenant_id, dispatched_at DESC) WHERE dispatched_at IS NOT NULL` | | count+min | Bitmap Index Scan on the V07 index | 64/61/71 ms (no improvement; 90 ms in EXPLAIN ANALYZE) |
| B without the `last_event_at >=` predicate, no V07 | | count | **Parallel Seq Scan** | 46-52 ms warm (but O(table) growth) |

Interpretation against the CONTEXT rule: p50 stays far below 250 ms in both shapes; the heap filter removes only ~19-23% of fetched rows in the candidate query (4,430 of 19,239; 17,982/row-worker of ~77k) so it does not dominate; V07 measured no benefit. Decision to record: **skip V07**, with caveats (single local server, warm cache, PG14, no concurrent write load). The one weakness to document: the stuck-`:queued` query filters ~99.9% of index hits away in scenario B (77,816 removed per worker for 9 matches) because `status='queued'` rows are rare among a lookback-wide index range; still 60 ms, so acceptable at this scale, and a partial index `WHERE status = 'queued'` could be a later option (not now; migrations are one-way).

Executor deliverable: re-run via the gate script on the real Ecto schema (so the schema/prefix is exactly production's), 3+ runs per query, record plan text, row counts, p50, server version, and the V07 decision in `.planning/research/v2.12-delivery-absence/EXPLAIN-186.md`. Use `POSTGRES_PORT` (config/test.exs reads `POSTGRES_PORT` then `PGPORT`, default 5432 `[VERIFIED: config/test.exs:27]`); credentials default `postgres/postgres` `[VERIFIED: config/test.exs:24-25]`. Use a dedicated database name (e.g. `mailglass_explain_186`), not `mailglass_test`, and drop it afterward.

## Credo checks that will bite

Config read: `[VERIFIED: .credo.exs:10-20, 87-100, 108-113, 127-130]`
- `NoUnscopedTenantQueryInLib`: tenanted schemas include `Mailglass.Outbound.Delivery`; entry functions `[:all, :one, :get, :get!, :get_by, :get_by!]`; a `Repo.one/all` on a Delivery query must be piped through `Tenancy.scope(tenant_id)` (keep `Tenancy.scope` in the same pipeline that feeds `Repo.one`/`Repo.all`; build it inside `candidate_query/2`, as SupportSummary's `count_rows/2` does).
- `RawRepoPrefixContract`: `lib/mailglass/` is covered and `Delivery` is a listed schema; use only the Repo facade and Ecto DSL, no raw `query!`/`fragment` against the table.
- `NoDirectDateTimeNow`: only `Mailglass.Clock`, `Clock.System`, `Clock.Frozen` may call it. In tests use `Clock`/explicit datetimes (also note the check config comment says it is scoped to core).
- `NoPlanningArtifactComments` (`lib/mailglass/`, `mailglass_admin/lib/`, `mailglass_inbound/lib/`): banned regexes include `\bD-\d{1,3}\b`, `\bPhase\s+\d+`, `\bPlan\s+\d+`, `\[ASSUMED`, `\bREQ-[A-Z0-9-]+\b`, `\bGSD\b`, and a prefix list (`...LD|LIB|LINT|MAIL|ME|MIME|PII|PREV|RATE|REL|RELH|SESI|SUPP|TELE|TEST|TOKEN|TRACK|TRANS|UNSUB|WR|PERSIST)-\d{1,3}`) `[VERIFIED: credo_checks/no_planning_artifact_comments.ex:7-19]`. `ABSM-`/`TRUTH-` are not in the list, but do not write "Phase 187", "D-52", or requirement ids in comments/@doc/@moduledoc of any new lib file or the edited Outbound moduledoc. Tests are outside the prefix list.
- `NoPiiInTelemetryMeta`: not touched (no telemetry this phase); `sample_ids` are UUIDs, recipients are never selected into the result. Do not add `recipient` to the sample.
Executor must run `mix credo --strict` on the changed files (CONTEXT locked; I did not stub-run it, the checks are deterministic from the config above) plus `mix test test/mailglass/credo/` unaffected. Format gate is root-only: `mix format --check-formatted`.

## Boundary export mechanics

`lib/mailglass.ex` declares `use Boundary, deps: [], exports: [...]` with the list containing `Operator.Deliveries, Operator.Tenants, Operator.ReplayHistory, Operator.ReplayTargets, Operator.Timeline, Operator.Suppressions, Operator.SupportSummary,` `[VERIFIED: lib/mailglass.ex:96-100 region, output above]`. Add `Operator.DeliveryAbsence,` after `Operator.SupportSummary`. There is also a conditional `@oban_exports` (lines ~53-57) that is irrelevant. After the edit run `mix compile --warnings-as-errors` and `mix compile --no-optional-deps --warnings-as-errors` (the mandatory lane; but per memory do NOT force the no-optional-deps compile on the shared `_build`; use a separate `MIX_BUILD_PATH` or leave to CI). `mailglass_admin` will consume it later; no admin change now. `docs/api_stability.md:134` already lists `SupportSummary` read functions; CONTEXT defers documenting the new module there to Phase 187, but check `test/mailglass/stability_contract_test.exs` and `docs_contract_test.exs` stay green (new public module should have `@moduledoc` and `@doc since:` like neighbors; `@doc false` for helpers as in SupportSummary).

## Test conventions and fixtures (file:line evidence)

- Case template: `use Mailglass.DataCase, async: true` `[VERIFIED: test/support/data_case.ex:20-60]` checks out a sandbox, stamps tenant `"test-tenant"` by default (override `@tag tenant: "..."`); `async: true` is the norm for operator tests (`support_summary_test.exs:1-2`). SupportSummaryTest uses literal tenants `"tenant-a"` (`support_summary_test.exs:~36`); tenants are just strings, no tenant table, so a two-tenant test is two `tenant_id` values on rows, and the call passes `tenant_id:` explicitly. Always seed noise tenants in the same test.
- Delivery fixtures: `test/support/generators.ex:79-100` `delivery_fixture/1` defaults `status: :queued` and `last_event_type: :queued`, and does not take `dispatched_at/delivered_at/terminal`; write a new helper that builds attrs for `Mailglass.Outbound.Delivery.changeset/1` (casts listed in `delivery.ex:127-131`) and inserts via `TestRepo.insert!`. Required fields: `tenant_id mailable stream recipient last_event_type last_event_at`.
- Real-lifecycle fixtures: `deliveries_projection_test.exs` drives `Projector` with event histories; use it for ABSM-01 (`dispatched_at` present after `:dispatched`, nil on a queued row), keeping `@legacy_keys` guard (keys only added).
- Maps may gain keys: assert `dispatched_at` present in `delivery_projection` output for `list_deliveries` and `get_delivery`; do NOT assert exact key sets (precedent comment at `support_summary_test.exs:21-34`, key-order flake). For the new result map use `Enum.sort(Map.keys(...))` equality against the CONTEXT keys.
- Async/Sandbox: `TestSupport.SandboxOwnership.checkout!` with `shared: not tags[:async]`; seeding hundreds of rows inside one test is fine.

## State of the Art / Not Applicable
No ecosystem change relevant. `:delivered` stays out of `@status_values`; confirmation is `delivered_at`.

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | The TRUTH-02 `width="600"` assertion should be replaced by an assertion of the fluid defense (`width="100%"` + `max-width:600px`), not by changing the component to emit `width="600"` `[ASSUMED]` | Pitfall 1 | If the owner intends a literal 600 attribute (e.g. MSO ghost table), a component change is needed; low odds, since the container is documented fluid |
| A2 | Server-side timing on CI Postgres 16 will be similar to local PG14.17 `[ASSUMED]` | EXPLAIN Evidence | V07 decision could flip; executor re-run records version and the rule is 250 ms p50 |
| A3 | `Repo.one(q, timeout: ms)` is accepted as the "statement timeout" per CONTEXT (client-side DBConnection timeout) `[ASSUMED]` | Pattern 2 | If a true server `statement_timeout` is wanted, wrap in `Repo.transact` with `SET LOCAL statement_timeout` (precedent mentioned in `repo.ex:193-196`); tell Phase 187 |
| A4 | A `dev/` Mix task/SQL script is an acceptable home for the EXPLAIN gate (Claude's Discretion) `[ASSUMED]` | Pitfall 3 | Low; the alternative needs allowlist edits |

## Open Questions (RESOLVED)

1. **`width="600"` wording** (RESOLVED: assert the fluid container defense, component unchanged; recorded in CONTEXT research amendments and plan 186-02 must_haves)
   - Known: no such attribute is rendered; fluid defense is.
   - Recommendation: planner records the deviation in the plan's must-haves (A1) and proceeds; no owner escalation needed under the Decision Policy (test-only, reversible).
2. **Stuck-queued lower bound column** (RESOLVED: `inserted_at` is the age test, `last_event_at` the index pre-filter; implemented in plan 186-01)
   - `inserted_at` is the age column, `last_event_at` the index pre-filter; they differ by ms for real rows. Recommendation: keep both bounds as measured and document the edge.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Postgres | DataCase tests, EXPLAIN | yes | 14.17 on :5432 | none needed |
| psql / pg_dump | gate script | yes | `/opt/homebrew/bin/psql` | Ecto-only script |
| Elixir/OTP | everything | per `.tool-versions` | 27.3.4.13 / 1.18.4 (export ASDF vars; memory notes the default shell is Elixir 1.19/OTP 28) | none |
| Docker | not needed | not used | | |

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | ExUnit (Elixir 1.18.4-otp-27), `Mailglass.DataCase` |
| Config file | `test/test_helper.exs`, `config/test.exs` |
| Quick run command | `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27; mix test test/mailglass/operator/delivery_absence_test.exs --seed 0` |
| Full suite command | `mix test --warnings-as-errors --exclude flaky --exclude migration_roundtrip` (the `verify.cold_start` body, `mix.exs:367`) |

### Phase Requirements -> Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| ABSM-01 | `dispatched_at` in `list_deliveries` and `get_delivery` rows; nil for queued | integration (DB) | `mix test test/mailglass/operator/deliveries_projection_test.exs` | exists, extend |
| ABSM-02 | candidate set equals oracle over 320-combination matrix; lookback clamp; N boundary (`<=` inclusive); `:deferred` counted; opened/clicked excluded; `sample_ids` cap 20 | integration | `mix test test/mailglass/operator/delivery_absence_test.exs` | Wave 0 |
| ABSM-02 (fixture) | GetFluent-shape fixture counts only rows inside the 7d cap | integration | same file | Wave 0 |
| ABSM-03 | stuck `:queued` reported separately, never summed; 15 min boundary; non-queued ignored | integration | same file | Wave 0 |
| ABSM-04 | two-tenant isolation; blank/nil tenant raises `ArgumentError`; no writes (source scan with teeth + row/event count snapshots) | integration + contract | `mix test test/mailglass/operator/delivery_absence_contract_test.exs` | Wave 0 |
| ABSM-04 (schema) | works under `mailglass` schema leg | integration | `MAILGLASS_SCHEMA=mailglass mix test test/mailglass/schema_isolation_integration_test.exs` (CI schema leg; confirm exact invocation in `advisory-matrix.yml`) | exists, extend |
| ABSM-05 | EXPLAIN evidence recorded; decision present | script + artifact check | `mix mailglass.dev.explain_absence` (or `dev/` script); assert `EXPLAIN-186.md` exists and contains "V07" decision line via a small contract test | Wave 0 |
| TRUTH-01 | Outbound moduledoc names Reconciler + DeliveryAbsence, no false reconcile claim, callables exist | unit/contract | `mix test test/mailglass/outbound_moduledoc_contract_test.exs` | Wave 0 |
| TRUTH-02 | rendered-output assertions for `text-decoration` (button none, link underline, layout reset), fluid container, `mso-line-height-rule` (section, heading, text); each mutation flips the detector | unit | `mix test test/mailglass/components/` | extend `content_test.exs`/`button_test.exs`; new layout test (no existing `email_layout` test) |

### Sampling Rate
- Per task commit: the single touched test file plus `mix format --check-formatted` and `mix credo --strict <changed files>`
- Per wave merge: `mix test test/mailglass/operator test/mailglass/components test/mailglass/credo test/mailglass/stability_contract_test.exs`
- Phase gate: full suite green with `--warnings-as-errors`, `mix credo --strict`, `mix compile --warnings-as-errors`; zero "pre-existing failures" excuse (memory: full-suite baseline is zero)

### Wave 0 Gaps
- [ ] `test/mailglass/operator/delivery_absence_test.exs` - ABSM-02/03/04
- [ ] `test/mailglass/operator/delivery_absence_contract_test.exs` - no-writes and tenant guard
- [ ] `test/support/absence_fixtures.ex` (helper + GetFluent-shape builder, reusable by Phase 187)
- [ ] `test/mailglass/outbound_moduledoc_contract_test.exs` - TRUTH-01
- [ ] `test/mailglass/components/` layout/defense tests with teeth block - TRUTH-02
- [ ] `dev/mix/tasks/mailglass.dev.explain_absence.ex` or `dev/sql/` gate script - ABSM-05; no ExUnit exclusion tag
- Framework install: none

## Security Domain

`security_enforcement` is not set false in config; applicable, minimal surface (read-only, no new input from untrusted callers beyond filter values).

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V4 Access Control (tenant isolation) | yes | explicit `tenant_id` filter + `Tenancy.scope/2`, two-tenant test, raise on blank |
| V5 Input Validation | yes | clamp `lookback_hours`, positive-integer guards (SupportSummary `window_hours_from` pattern), sample limit cap; Ecto parameterized (no string SQL) |
| V6 Cryptography | no | n/a |
| V2/V3 | no | n/a |

| Pattern | STRIDE | Mitigation |
|---------|--------|------------|
| Cross-tenant read via omitted filter | Information disclosure | tenant required, two-tenant test, Credo check |
| Unbounded query DoS | Denial of service | lookback hard cap 168h, lower time bound, `timeout:`, SQL aggregates, sample cap |
| PII leakage in result | Information disclosure | only ids/counts/timestamps; no recipient/subject |

## Sources

### Primary (HIGH)
- In-repo reads this session: `186-CONTEXT.md`, `lib/mailglass/operator/support_summary.ex`, `operator/deliveries.ex`, `lib/mailglass.ex`, `lib/mailglass/repo.ex`, `outbound.ex`, `outbound/delivery.ex`, `outbound/persistence.ex`, `outbound/projector.ex`, `components.ex`, `components/layout.ex`, `clock.ex`, `clock/frozen.ex`, `migrations/postgres/v01.ex`, `v06.ex`, `.credo.exs`, `credo_checks/no_planning_artifact_comments.ex`, `test/support/{data_case,generators,suite_floor}.ex`, `test/test_helper.exs`, `config/test.exs`, `mix.exs`, `phase175_prohibition_contract_test.exs`.
- Local Postgres 14.17 measurements (scratch DB, dropped).

### Secondary / Tertiary
- None (no web sources needed).

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH (no new deps)
- Architecture: HIGH (direct precedent module)
- Pitfalls: HIGH (suite-floor allowlist, missing `width="600"`, teeth-vs-mutation all read from source)
- EXPLAIN: MEDIUM (single local PG14 server; executor re-run required)

**Research date:** 2026-12-10
**Valid until:** 2027-01-09 (stable internal code)
