# Phase 189: Admin Absence Surface - Research

**Researched:** 2026-12-11
**Domain:** Phoenix LiveView admin card over `DeliveryAbsence.verdict/2` (codebase-only; no external libraries)
**Confidence:** HIGH (all findings read from source this session; copy wording is a recommendation)

No CONTEXT.md exists for 189. Requirements: ABSS-03, ABSS-04 (REQUIREMENTS.md:30-31). Roadmap goal and 4 criteria: ROADMAP.md:105-116.

## Summary

The overview already has one headline that prints "No issues found" (`mailglass_admin/lib/mailglass_admin/operator/health_overview.ex:34`, `{"No issues found", "hero-check-circle", "text-success", ...}`) from `issues == [] and complete? and active?`, with no knowledge of the absence verdict. That literal is the single risk for criterion 1. The fix is a new fail-closed `absence` attr that gates the literal, plus a new card for the verdict. No new dependency, no migration, no new core read for the card itself.

"Select an account" already exists. `operator_live.ex:743-748` renders `Shell.tenant_selector` ("Choose an Account", `shell.ex:509`) when `@tenant_state in [:select_required, :none]`, and `handle_params` (`operator_live.ex:1199-1202`, `:212-220`) never calls a health read in that state. The card only has to live inside the tenant-present branch (`operator_live.ex:752`). There is no cross-tenant read path today and the card must not add one.

The drill-in needs ONE new deliveries filter. The `event` filter matches `last_event_type` only (`lib/mailglass/operator/deliveries.ex:242-244`); nothing selects "sent, no delivered timestamp, older than 24h". The candidate predicate is private (`delivery_absence.ex` `candidate_query/1`, `stuck_queued_query/1`), so the filter must delegate to it to keep a single definition.

**Primary recommendation:** Add `HealthOverview.absence_card/1` (new, closed per-verdict clause set) and an `absence` attr on `overview/1` that defaults to nil and gates "No issues found" to `:confirmed_flowing`; load the verdict via `start_async` with a hard timeout (failure maps to `:unavailable`); add `absence=awaiting_report|not_handed_off` to the Deliveries filter, implemented by a public `@doc false` helper in `DeliveryAbsence` that reuses the private queries.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary | Rationale |
|---|---|---|---|
| Verdict decision | Core `Mailglass.Operator.DeliveryAbsence` | - | Already built (187); admin never re-decides |
| Card rendering, copy | Admin `HealthOverview` component | - | Pure function of `%{verdict, reason, evidence}` |
| Async load, timeout, tenant guard | Admin `OperatorLive` | - | Only place that knows the selected account |
| Drill-in filter predicate | Core `Deliveries` + `DeliveryAbsence` | Admin URL param | Predicate must equal the verdict's candidate query |
| Stories | `reference/demo_app/storybook` | `reference/persona_spec` | Existing Storybook home |

## Evidence (file:line)

- Verdict API: `delivery_absence.ex:145-146` `def verdict(filters, opts \\ [])`; `:161-162` `exit_code/1`; `:172-173` `verdicts/0`; `:176-177` `verdict_reasons/0`; `:180-181` `verdict_defaults/0` (use for copy numbers; do not hardcode 10/3/7).
- Closed set, verbatim (`verdict.ex` `@reasons`, docs/api_stability.md:543-551): `confirmed_flowing: [:confirmations_current]`, `quiet: [:no_recent_dispatch, :no_recent_confirmation, :too_few_unconfirmed_to_judge]`, `stalled: [:unconfirmed_share_high, :confirmations_stopped]`, `silent: [:zero_days_exceed_envelope]`, `unconfirmable: [:no_delivered_in_horizon]`, `insufficient_data: [:below_dispatch_floor, :below_active_days_floor, :history_too_short]`, `unavailable: [:read_failed]`.
- Result map: `%{verdict, reason, evidence, as_of, window}` (`verdict.ex` `decide/2`). Evidence keys, verbatim: `baseline_dispatches, active_days, history_days, last_dispatch_day, zero_days_now, envelope_days, dispatched_short, dispatched_long, unconfirmed, judged, confirmed_horizon, confirmed_recent`; `:unavailable` evidence is `%{failed_read: leg}`. Evidence "may gain keys" (api_stability.md:557-559): match only keys you use, tolerate absence.
- Contract: unknown future verdict atom must be non-positive (api_stability.md:541-542). `:confirmed_flowing` is the only positive; `verdict.ex` has `@positive [:confirmed_flowing]` but `positive/0` is NOT exported from `DeliveryAbsence`, so admin compares against the literal `:confirmed_flowing`.
- `verdict/2` rescues read failures itself (`verdict.ex` `guarded/…`, `unavailable/3`) with a 5s client timeout per leg, 6 legs (+1 if telemetry). Worst case is roughly 30s, so the admin still needs its own outer timeout.
- Overview load is synchronous in `handle_params`: `operator_live.ex:1952-1990` `assign_overview_state` -> `load_overview_observations` (`:1992-2053`). No `assign_async`/`start_async`/`handle_async` exists anywhere in `mailglass_admin/lib` (grep). LiveView is 1.2.16 (mix.lock:38), so `start_async/3` is available.
- Retry: `handle_event("retry_health")` at `operator_live.ex:535-549` re-runs `assign_overview_state`; the card should refresh with it.
- Render site: `operator_live.ex:752-775` (`<HealthOverview.overview ... />`); `health_issues/7` at `:2885`.
- Deliveries filters: URL keys `tenant_id, provider, event, search, window_hours, page` (`operator_live.ex:1186-1196` `default_filter_params`); parsed `:1343-1368`; passed to core `:1445-1458`; core `scoped_query/2` `deliveries.ex:118-127` (`provider, search, status, event, window_hours`; window is on `last_event_at`, `deliveries.ex:248-257`). `@window_options` 24/168/720h (`operator_live.ex:56-60`). Row projection already carries `dispatched_at` and `delivered_at` (`deliveries.ex:144-145`).
- Filter-active logic: `operator_live.ex:1337-1341` compares every non-tenant/window/page key to defaults, so a new key automatically counts as an active filter (correct: keeps filtered-empty pane).
- URL builders: `build_path_with_view/4` `:2502-2510` -> `build_path/5` `:2378-2394` -> `FilterCommit.encode_query/1` (`filter_commit.ex`), which keeps any non-blank key. `FilterCommit.commit_params/2` takes the form payload, so a filter-form commit DROPS `absence` unless carried (see Pitfall 4).
- Candidate predicate (core, private): `candidate_query/1`: `dispatched_at` in `[as_of-168h, as_of-24h]`, `status in [:sent, :dispatched]`, `delivered_at IS NULL`, `terminal == false`, `last_event_type not in [:bounced,:rejected,:complained,:unsubscribed,:failed,:opened,:clicked]`, deferral clause (72h). `stuck_queued_query/1`: `status == :queued`, `inserted_at <= as_of-15min`, `last_event_at >= as_of-720h`.
- Badge: `Components.status_badge/1` (`components.ex:1567`) and `StatusMap` (26 delivery/event atoms) are for delivery statuses, not verdicts; do not add verdicts to them (the StatusMap count of 26 is pinned and `Copy` must cover exactly its atoms). Use the existing headline pattern `HealthOverview.verdict/1` (`health_overview.ex:65-77`): icon + word heading + body.
- Icons embedded in `assets/vendor/heroicons-inline.js` (only these render): `check-circle, minus-circle, exclamation-triangle, exclamation-circle, question-mark-circle, clock, information-circle, arrow-path, x-circle`, among others. New `hero-*` names render invisible until embedded AND bundle rebuilt (memory: Heroicons inline plugin). Use only these.
- Storybook lives in the demo app, not mailglass_admin: `reference/demo_app/storybook/areas/health_overview.story.exs`, index `.../areas/_areas.index.exs` (`entry("health_overview")`), scenarios from `reference/persona_spec/quick_view_scenarios.{ex,json}` (`health_overview/1` at `.ex:226`). `_areas.index.exs` header sets copy rules: real production component, realistic data, one plain sentence in `doc/0`, per-state `description` heading + one-line `note`, test hooks only on the frame, reserved domains.
- Mobile-first proof is in the demo e2e: `reference/demo_app/assets/e2e/storybook-fidelity.spec.js:22` `VIEWPORT_WIDTHS = [320, 375, 768, 1280, 1440]`; `phase177-stories.spec.js:9-12` registers story paths with `owner`/`story`/`roots` and pins scenario ids at `:27-31`.
- Pinned health scenario inventory: `quick_view_projection_test.exs` `@health_overview_keys` (assert key list equality at ~`:447`); `"No issues found"` is asserted at `quick_view_projection_test.exs:457,540`, `health_overview_test.exs:378-384,443-447`, `operator_live_test.exs:4746,4797,4828,4952`.

## Recommended Design

### Placement
In `HealthOverview.overview/1`, directly after `<.observation>` and BEFORE the existing `operator-health-status` section: a `<section data-testid="operator-health-absence" aria-labelledby=...>` with small label "Delivery reports" (text-label, secondary), then icon + verdict word as `<h2>`, one body sentence, one next-step sentence, optional link (min-h-11, `mg-focus-ring`, same classes as existing links at `health_overview.ex:96-102`). The existing status headline stays below as the problem summary. One page, one card, no new route, no new nav.

### The all-clear gate (criterion 1)
Add `attr :absence, :any, default: nil` to `overview/1`. In the `cond` (`health_overview.ex:20-36`), the final `true ->` clause becomes `absence_flowing?(@absence) ->` returning "No issues found"; a new final clause for every other absence state returns a non-all-clear title:
- non-flowing verdict, no issues, active: title "No failed emails recorded", detail "Delivery reports still need a look. See above." No success color, `hero-minus-circle`, `text-secondary`.
- `absence == nil`, `:loading`, or any unknown atom: treated as not flowing (fail closed), and `complete?` is false so title is "Health check incomplete" ("Refresh to try again.").
`absence_flowing?/1` is a single function matching exactly `%{verdict: :confirmed_flowing}`; nothing else may contain the literal "No issues found" (enforced by a source-scan test below).
Keep the pre-existing branch order: issues present wins ("Needs attention"), then incomplete, then no activity.

### Per-verdict copy (plain words, brand terms: "email", "delivery report", "provider", "Account"; avoid "dispatched", "confirmed" as a bare noun, "unconfirmable", "silent", "stalled", "orphan")
Headline is the status word; icon and color only support it. Time zone: write "UTC" with any time via `Components.timestamp`.

| Verdict | Icon / color | Headline | Body (by reason where noted) | Next step |
|---|---|---|---|---|
| `:confirmed_flowing` | check-circle / text-success | Delivery reports are arriving | Recent emails were sent and the receiving servers are reporting them delivered. | None needed. Link "View recent emails". |
| `:quiet` | minus-circle / text-secondary | Nothing to judge right now | `:no_recent_dispatch` "No emails were sent in the last 24 hours." `:no_recent_confirmation` "Recent emails have no delivery report yet." `:too_few_unconfirmed_to_judge` "A few emails are waiting on a delivery report, too few to call a problem." | "This is not a clean bill of health. Check again after more email has gone out." Link to awaiting list when `evidence.unconfirmed > 0`. |
| `:stalled` | exclamation-triangle / text-warning | Delivery reports have slowed or stopped | `:unconfirmed_share_high` "Many emails sent more than 24 hours ago have no delivery report." `:confirmations_stopped` "Delivery reports were arriving but none has in the last 72 hours." (72 from `window.stall_recent_hours`, not hardcoded) | "Open the emails still waiting, then check that your provider sends delivered events to mailglass." Link "View N emails waiting" (N = `evidence.unconfirmed`). |
| `:silent` | exclamation-triangle / text-warning | No email sent for longer than usual | "This Account has sent nothing for {zero_days_now} days. Its usual gap is under {envelope_days} days." (integers from evidence; omit clause if either missing) | "Check that your app is still sending for this Account." Link "View emails from the last 30 days" (`window_hours=720`, no absence filter). |
| `:unconfirmable` | question-mark-circle / text-secondary | Can't tell if emails are arriving | "mailglass has seen no delivery report from your provider in the last 30 days (`window.proof_horizon_hours`/24), so it can't tell. The emails were sent." | "Check that your provider sends delivered events to mailglass." Link "View emails with no delivery report". Never states a provider setup fact (187 D-12: provider enablement is [ASSUMED]). |
| `:insufficient_data` | information-circle / text-secondary | Not enough history yet | `:below_dispatch_floor` "mailglass needs at least {min_dispatches} sent emails to judge this Account." `:below_active_days_floor` "...sent on at least {min_active_days} different days." `:history_too_short` "...at least {min_history_days} days of history." (read from `verdict_defaults/0`) | "Check back after more email has gone out." No link. |
| `:unavailable` | exclamation-circle / text-warning | Couldn't check delivery reports | "The check didn't finish. That says nothing about whether emails are arriving." | "Refresh health to try again." Reuses the existing Refresh button. |
| loading (assign state, not a verdict) | arrow-path / text-secondary | Checking delivery reports | `role="status" aria-busy="true"`, no body | none; never green |

Unknown verdict or unknown reason: render the headline "Can't tell if emails are arriving" using the `:unconfirmable` look and the generic reason-less body. Copy lives in one `defp absence_copy(verdict, reason, evidence, window)` closed clause set in `health_overview.ex` (same discipline as `notice_copy/2`, `health_overview.ex:232-258`), each sentence reviewed whole, no interpolated free text except integers. Do NOT put it in `Copy` (that module is pinned to the 26 StatusMap atoms).
Banned: "Oops", "Whoops", "Uh oh", "Something went wrong" (`voice_test.exs:28`); never "all clear", "healthy", "safe", "No issues" for any non-flowing verdict.

### Drill-in links and the one new filter (criterion 2)
Links are `patch={path}` built with `build_path_with_view/4` from `health_filters(@filter_params)`:
- `absence=awaiting_report` (stalled, unconfirmable, quiet-with-unconfirmed): Deliveries list restricted to the verdict's candidate rows. Set `window_hours=168` (candidate lookback is `last_event_at >= as_of-168h`).
- `absence=not_handed_off` for stuck `:queued` rows (separate named finding per 186; `read_tenant/1` `stuck_queued.count`), `window_hours=720`. Show this second link under the card only when its count is > 0; counts come from a second async leg (see Loading) or from `read_tenant/1`. If that leg is not wanted in v1, ship only `awaiting_report` and record the queued link as deferred; this is the only discretionary cut.
New plumbing (all in existing files): `default_filter_params` (+`"absence" => ""`), `normalize_filter_params_with_errors` via the existing `normalize_enum_filter` against `~w(awaiting_report not_handed_off)` with an invalid-value note in `url_invalid_notes/1`, `load_deliveries_page` passes `absence: atom`, `delivery_query_key/1` adds `"absence"`. Core: `scoped_query/2` gains `maybe_filter_absence(query, atom)` which calls a new `@doc false DeliveryAbsence.restrict(query, :awaiting_report | :not_handed_off, opts)` applying the SAME private `candidate_query`/`stuck_queued_query` predicates (extract the `where` clauses, keep one definition). An invalid atom raises ArgumentError in core; the admin only passes cast atoms. The absence filter overrides `window_hours` for the rows it owns (its own `dispatched_at` bound), so list count == `read_tenant.dispatched_unconfirmed.count` for the same `as_of`.
Filter UI: when `absence` is set, show a removable chip in the filter toolbar with the word ("Sent, no delivery report yet" / "Queued, not handed to the provider") and include a hidden input so a filter commit keeps it. Row list already shows `dispatched_at`/`delivered_at` (186).

### Loading, timeout, unavailable (reads)
In `assign_overview_state/2` (not `handle_params` body) after assigning overview state: `assign(:absence, :loading)` and
`start_async(:absence, fn -> {tenant_id, run_verdict(tenant_id)} end)`; `handle_async(:absence, {:ok, {tid, result}}, socket)` applies only if `tid == socket.assigns.selected_tenant_id` (stale tenant result is discarded), `{:exit, _}` => `%{verdict: :unavailable, reason: :read_failed, evidence: %{}}`. `run_verdict/1`: `Task.async` over `DeliveryAbsence.verdict(%{tenant_id: id})` + `Task.yield(task, 8_000) || Task.shutdown(task, :brutal_kill)` => unavailable map. Always pass `tenant_id` from the server-held `selected_tenant_id`, never from payload. Do NOT pass `telemetry: true` (page views must not emit host alerting events; 188 D-01 makes it opt-in). Re-run on `retry_health` and on tenant patch (`assign_overview_state` already runs per patch). Test seam: `assign_new(:absence_reader, fn -> &DeliveryAbsence.verdict/2 end)` beside the existing `:operator_read_fault` pattern (`operator_live.ex:1926-1929`). Boundary: `Mailglass.Operator.*` is already aliased by admin (`operator_live.ex:14`), so `DeliveryAbsence` is reachable; confirm it is in the admin Boundary export list in the first task.
Dev/mismatch guard: admin `mix.exs` `mailglass_dep()` must resolve a core >= 2.9 (`@doc since: "2.9.0"`); path dep locally so OK, hex pin is handled by linked versions.

## Files to touch
Core (`/Users/jon/projects/mailglass`): `lib/mailglass/operator/delivery_absence.ex` (add `restrict/3`, `@doc false`), `lib/mailglass/operator/deliveries.ex` (`maybe_filter_absence/2`, `scoped_query/2`), `test/mailglass/operator/delivery_absence_reads_test.exs` or a new `deliveries_absence_filter_test.exs` (parity: list total == `read_tenant` count; tenant isolation).
Admin (`mailglass_admin`): `lib/mailglass_admin/operator/health_overview.ex` (attr, gate, `absence_card/1`, `absence_copy/4`), `lib/mailglass_admin/operator_live.ex` (assign, `start_async`, `handle_async`, filter plumbing at the lines above, chip, render site `:752-775`), `lib/mailglass_admin/operator/filters_form.ex` or the toolbar for the chip. Likely no `app.css` change if only existing utility classes are used; run `mix mailglass_admin.assets.build --check` and only commit a rebuilt `priv/static/app.css` if the diff is solely the new classes (memory: token-parity landmine; CLAUDE.md thing 6).
Tests (admin): update `operator/health_overview_test.exs` (render helper gets a flowing `absence`), `quick_view_projection_test.exs` (`@health_overview_keys` gains `:absence`; `:457,:540` expectations), `operator_live_test.exs:4797,4952` (seed a flowing tenant: >= 10 dispatches over >= 3 days, >= 7 days history, a delivered event within 72h, via core `AbsenceFixtures` pattern or admin `OperatorFixtures`); add `operator/absence_card_test.exs` and `phase189_absence_contract_test.exs`.
Storybook (`reference/`): `persona_spec/absence_scenarios.ex` (new, one map per verdict plus loading and unavailable; do not extend the pinned `quick_view_scenarios.json`), `demo_app/storybook/areas/delivery_absence.story.exs` (new), `.../areas/_areas.index.exs` (`entry("delivery_absence")`), `demo_app/assets/e2e/phase177-stories.spec.js` registry (story path, owner, roots) or a new phase189 spec using `VIEWPORT_WIDTHS`, `persona_spec/quick_view_scenarios.{ex,json}` health scenarios gain an `absence` value (keep existing stories valid; `northstar_normal` supplies `:confirmed_flowing`, others supply a non-flowing or nil verdict). Also grep `scripts/check_phase17{4,5}_evidence.cjs` for the story inventory before adding a story.
Docs: `docs/design-system.md` (Health section note), `mailglass_admin/CHANGELOG.md` is release-please-owned: do not edit.

## Storybook (criterion 4, ABSS-04)
One story file, `:component` stories with `container: :iframe`, frame width starts at 375 (mobile first) then 768 and 1280 via the existing fidelity spec widths. Seven verdict variations plus `loading`, each with a heading ("Delivery reports are arriving", etc.), a one-line `note`, and realistic data: Account "Northstar Outfitters", reserved domains, `last_dispatch_day` real dates, counts like 412 sent / 3 waiting. Stress variation per the index rules: a long non-ASCII Account name at the same boundary. Include one whole-screen variation of the overview at 375 for `:unconfirmable` with the issue list and the card together (memory: whole screens, one line per state, no code or controls). Test that the story set equals `DeliveryAbsence.verdicts()` (drift fails when a verdict is added).
Axe: the Phase 174/175 Axe run is an exact selected-case set (`mailglass_admin/e2e/support/storybook-axe.cjs` `selectedCases`; approvals in `docs/storybook-axe-approved.json`, empty violation approvals). Do NOT add the new story to that exact set unless the plan owns updating the pinned case count and triage file; instead cover it with a Floki/`render_component` contrast-free structural test and the demo-app fidelity widths. Record this as a plan decision.

## Prohibition tests (mutation-proven; template `phase175_prohibition_contract_test.exs`: pattern sets + "detectors have teeth" block + `assert_clean/3`)
File `mailglass_admin/test/mailglass_admin/phase189_absence_contract_test.exs`, `use ExUnit.Case, async: true`, no new exclusion tag (`test_helper.exs:1` excludes only `:skip`; `verify.support_contract.admin` = bundle check + full `mix test --warnings-as-errors`, `mix.exs:216-219`).
1. **All-clear only for flowing:** for every `v <- DeliveryAbsence.verdicts()` and every reason in `verdict_reasons()[v]`, render `HealthOverview.overview` with `issues: []`, complete ready states, active mail; assert text contains "No issues found" iff `v == :confirmed_flowing`. Add `nil`, `:loading` and `%{verdict: :future_atom}` cases (never). Also forbidden for non-flowing: `~r/no issues/i`, `~r/all clear/i`, `~r/\bhealthy\b/i`, `~r/\bsafe\b/i`, `~r/check-circle/` (no success icon/`text-success` in the card for non-flowing).
2. **Single source of the literal:** scan `lib/mailglass_admin/**/*.ex`; "No issues found" appears exactly once, inside the `absence_flowing?` clause path. Teeth: a mutated copy of the source that moves the literal to the generic `true ->` clause makes test 1's logic fail (run the same assertion over the mutated render function stub; record the temporary source mutation in the plan SUMMARY as 177/175 did).
3. **Unavailable never healthy:** every failure shape (reader raises, `{:exit, _}`, outer timeout, `:unavailable` verdict, `nil`) renders "Couldn't check delivery reports", no success class, no "No issues found", and `not (:unavailable in positive set)`. Drive through LiveView with the `:absence_reader` seam raising and sleeping past the timeout (timeout configurable via `Application` env only in test, or a seam arg; do not sleep 8s in the suite).
4. **No cross-tenant aggregation:** (a) LiveView test with two accounts in the fixture and no `tenant_id`: assert the reader seam is never called and the page shows "Choose an Account"; (b) with tenant A selected, the seam receives exactly `%{tenant_id: "A"}`; (c) switching A to B discards a late A result (stale guard); (d) source scan: no `DeliveryAbsence.verdict` call in admin lib except inside the `run_verdict/1` helper, which takes a single binary `tenant_id`; (e) core parity test: list under `absence=awaiting_report` for tenant A never returns tenant B rows.
5. **Copy:** closed-clause coverage over `verdicts() x verdict_reasons()` (drift test: adding a verdict or reason without copy fails); banned-word and `\bunconfirmable\b|\bstalled\b|\bsilent\b|\bdispatched\b|\borphan` absence in rendered card text; headline is a word, `aria-hidden` on icon, no meaning carried by color alone.
6. **Filter parity:** the `awaiting_report` list `total_count` equals `read_tenant(...).dispatched_unconfirmed.count` for the same `as_of` on the 186 fixture matrix; boundary mutant on the 24h cutoff flips both.
7. **Detector teeth:** each pattern set rejects a known-violating string.

## Common Pitfalls
1. **Two headlines, one all-clear.** A flowing card above a "Needs attention" list is fine; a non-flowing card above "No issues found" is the bug. Gate the literal, do not rely on layout.
2. **Defaulting open.** `absence` default must read as not-flowing; never `default: %{verdict: :confirmed_flowing}` in a scenario helper or test fixture.
3. **Async stale result.** `start_async` with the same name does not carry the tenant; tag the result with `tenant_id` and compare on arrival (tenant switches patch the same LiveView).
4. **Filter commit drops the param.** `FilterCommit.commit_params/2` rebuilds from the form payload and `@dropped_on_commit ~w(page delivery_id inbound_id full)`; a hidden `absence` input or an explicit carry is required or changing Provider silently removes the filter.
5. **Telemetry on page view.** `telemetry: true` would fire the host's alert event on every refresh. Leave it false.
6. **Boundary-exported only what exists.** `Verdict.positive/0` is not public; do not call `Mailglass.Operator.DeliveryAbsence.Verdict` from admin.
7. **Pinned inventories.** Health scenario key list, `phase177-stories.spec.js` ids, Axe selected-case set, and the 26-atom StatusMap/Copy pair all fail closed on additions. Keep new data in new modules and add only what a plan owns.
8. **Heroicons.** A new `hero-*` name renders blank until embedded in `assets/vendor/heroicons-inline.js` and the bundle rebuilt; use the existing set above.
9. **Bundle rebuild landmine.** Run `mix mailglass_admin.assets.build --check`; if it differs, inspect the diff before committing `priv/static/app.css`.
10. **Test DB for async.** LiveView tests use shared sandbox (`test/support/live_view_case.ex:34`), so `start_async` Tasks see the data; plain `render_component` tests do not touch the DB.
11. **Local toolchain.** `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27`; run admin format check per package (CI format gate is root-only, memory).

## Validation Architecture
| Property | Value |
|---|---|
| Framework | ExUnit + Phoenix.LiveViewTest + Floki (admin); Playwright for demo stories |
| Quick run | `cd mailglass_admin && mix test test/mailglass_admin/phase189_absence_contract_test.exs test/mailglass_admin/operator/health_overview_test.exs` |
| Full | `cd mailglass_admin && mix verify.support_contract.admin`; core `mix test test/mailglass/operator` |
Wave 0: core filter + parity test, `absence_scenarios.ex`, contract test shell with detector teeth, updated "No issues found" fixtures (these currently pass with no absence input and will go red by design).
| Req | Behavior | Test |
|---|---|---|
| ABSS-03 | verdict in words, gate, drill-in, select-account | contract tests 1-6 + LiveView tests |
| ABSS-04 | every verdict story, mobile first | story-set == `verdicts()` test + fidelity widths |

## Security Domain
Applicable ASVS: V4 access control (selected account only; the `on_mount` account authorization `operator/mount.ex:authorize_account_change` already re-authorizes on tenant change; do not bypass), V5 input validation (`absence` param cast against a closed enum, never `String.to_atom`; use `cast_enum`), V7 logging (no recipient in card; evidence is counts and days only). Threats: cross-tenant read via crafted `tenant_id` (mitigated by existing authorization + server-held id), atom exhaustion via `absence` (closed enum cast), PII in telemetry (telemetry off).

## Assumptions Log
| # | Claim | Risk if wrong |
|---|---|---|
| A1 | Copy wording and the headline words are recommendations; owner owns brand voice review | Low; test-pinned strings are easy to change |
| A2 | `DeliveryAbsence` is already reachable under the admin's Boundary config (alias at `operator_live.ex:14` suggests so; Boundary config not read) | Compile error in first task |
| A3 | 8s outer timeout is adequate (per-leg timeout is 5s) | UI shows unavailable on slow DBs; tune |
| A4 | Skipping the Axe selected-case set is acceptable | Verifier may want Axe on the new story |
| A5 | Provider delivered-event enablement is a host duty (187 D-12 itself marks it unverified) | Next-step copy is phrased as a check, not a fact |

## Open Questions (RESOLVED)
1. (RESOLVED: ship, per CONTEXT D-05) Ship the `not_handed_off` (stuck queued) second link in 189 or defer? Recommended: ship if the second async leg costs <= 1 plan task; else defer and note it.
2. (RESOLVED: no awaiting link on :quiet; CONTEXT D-05) Should the quiet verdict link to awaiting rows? Recommended yes only when `evidence.unconfirmed > 0`.

## Sources (all in-repo, read this session)
ROADMAP.md:105-116, REQUIREMENTS.md:30-31, 187-CONTEXT.md, 188-CONTEXT.md, docs/api_stability.md:536-600, lib/mailglass/operator/{delivery_absence.ex,deliveries.ex,delivery_absence/verdict.ex}, mailglass_admin/lib/mailglass_admin/{operator_live.ex,operator/health_overview.ex,operator/shell.ex,operator/filter_commit.ex,operator/mount.ex,status_map.ex,components.ex}, mailglass_admin/mix.exs:185-225, tests named above, reference/demo_app/storybook/areas/*, reference/persona_spec/quick_view_scenarios.ex, brandbook/v2/brand.json `voice.terms`.
**Valid until:** 2026-12-25 (code moves fast).
