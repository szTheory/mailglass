---
phase: "189"
slug: admin-absence-surface
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-11"
requirements: [ABSS-03, ABSS-04]
---

# Phase 189 - Validation Strategy

> Per-phase validation contract. Sources: `189-CONTEXT.md` (locked D-01..D-09), `189-RESEARCH.md` (adopted design, file:line evidence), the Phase 187 verdict contract (`docs/api_stability.md`), ROADMAP Phase 189 success criteria. All checks are automated (D-52); the owner reviews live screens at milestone close through a runbook that is not a gate on this phase.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (Elixir 1.18.4-otp-27); `Mailglass.DataCase` for core database tests; `MailglassAdmin.LiveViewCase` (shared sandbox, synthetic adopter endpoint) for LiveView tests; `render_component/2` plus Floki for component tests; `node --test` for the Storybook evidence unit tests |
| **Config files** | core `test/test_helper.exs`; admin `mailglass_admin/test/test_helper.exs` (`ExUnit.start(exclude: [:skip])`, unchanged) |
| **Environment** | `export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27` before every mix command; `--seed 0` on every test run; `mailglass_admin/deps` is absent at plan time, so run `cd mailglass_admin && mix deps.get` once (a Postgres test database must be reachable); lockfiles must not change |
| **Core quick run** | `mix test test/mailglass/operator --seed 0` |
| **Admin quick run** | `cd mailglass_admin && mix test test/mailglass_admin/operator test/mailglass_admin/phase189_absence_contract_test.exs --seed 0` (plans 05, 03 and 04 run one after another on main: shared support files and a global test registry, so no worktrees and `async: false` for the files that arm it) |
| **Admin gate (D-09)** | the full `cd mailglass_admin && mix verify.support_contract.admin` (bundle check plus `mix test --warnings-as-errors`, the whole admin suite, no test-path filter) |
| **Plan order** | 01 (wave 1), 02 (wave 2), 05 (wave 3), 03 and 04 (wave 4, sequential). no red window: plan 02 updates the two live all-clear tests in `operator_live_test.exs` to the withheld interim state and runs the full admin gate, plan 05 flips them to the earned all-clear and runs it again, and every wave closes green (the wave gate `scripts/gsd-regression-gate.sh` includes the full admin gate) |
| **Per-package checks** | the CI format gate is root-only, so run `mix format --check-formatted` at the root and inside `mailglass_admin/`, and `mix credo --strict <changed lib files>` in each package |
| **Bundle** | `cd mailglass_admin && mix mailglass_admin.assets.build --check`; on red, rebuild, inspect `git diff --stat` and the diff of `priv/static/app.css` for added rules only (token-parity landmine), commit the rebuilt bundle with the lib change |
| **Storybook evidence units** | `node --test scripts/check_phase174_evidence.test.cjs scripts/check_phase175_evidence.test.cjs mailglass_admin/e2e/support/storybook-axe.test.cjs` (42 tests pass at plan time) |
| **Estimated runtime** | core quick ~20 s; admin quick ~60 s; full admin gate per the existing lane |
| **PHASE_BASE** | `85afb69f6c204d4e96cc3ef7e72cce45f1e26383` (the phase 189 context commit; guards diff against it, never HEAD) |

## Sampling Rate

- **After every task commit:** the touched test file, `mix format --check-formatted` in the touched package, `mix credo --strict <changed lib files>`
- **After every plan wave:** the core and admin quick runs, the full admin gate (the wave gate includes it), `mix compile --warnings-as-errors` in both packages, `mix mailglass_admin.assets.build --check`
- **Before `/gsd-verify-work`:** the full admin gate green, root `mix test test/mailglass/operator --seed 0` green, `mix credo --strict` in both packages, `mix mailglass.docs.check`; no "pre-existing failures" excuse
- **Max feedback latency:** 60 seconds for a quick command

## Per-Task Verification Map

| Requirement | Behavior | Plan / Task | Test Type | Automated Command | File Exists |
|-------------|----------|-------------|-----------|-------------------|-------------|
| ABSS-03 | `absence=awaiting_report` lists exactly the candidate rows for one Account, URL to rows | 01 / T1 | core integration + LiveView tracer | `mix test test/mailglass/operator/deliveries_absence_filter_test.exs --seed 0` and `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_drill_in_test.exs --seed 0` | W0 |
| ABSS-03 | list total equals `read_tenant/1` count for each kind on a boundary matrix with literal expected ids; tenant isolation; invalid kind raises; mutants F1 to F3 | 01 / T2 | parity + mutation run | `mix test test/mailglass/operator/deliveries_absence_filter_test.exs --seed 0` | W0 |
| ABSS-03 | predicate defined once (delegation, not copy) | 01 / T1 | structural gate | `grep -c 'terminal == false'` is 1 in `delivery_absence.ex` and 0 in `deliveries.ex` | n/a |
| ABSS-03 | chip in words, hidden input keeps the filter on commit, Remove and Clear filters drop it, invalid URL value dropped with a note, no atom creation | 01 / T1, T3 | LiveView + gate | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_drill_in_test.exs test/mailglass_admin/operator_live_test.exs --seed 0` | W0 |
| ABSS-03 (SC1) | verdict in words in a card between the observation row and the status section; component tracer: flowing plus zero queued earns the all-clear, insufficient data, unavailable, nil and loading do not | 02 / T1 | component (render_component) | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_card_test.exs test/mailglass_admin/operator/health_overview_test.exs --seed 0` | W0 |
| ABSS-03 (SC1) | "No issues found" only for `:confirmed_flowing` with a known-zero stuck-queued count; headline "No failed emails recorded" otherwise; literal exists once; gate matrix over verdicts x reasons x queued values | 02 / T1, T2 ; 03 / T2 | component matrix + count gate + contract | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_card_test.exs test/mailglass_admin/phase189_absence_contract_test.exs --seed 0` | W0 |
| ABSS-03 | closed copy for every verdict and reason, numbers from evidence, window and `verdict_defaults/0`, drift test, link eligibility in the card | 02 / T2 | component | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_card_test.exs --seed 0` | W0 |
| ABSS-03 | Health scenario inventory gains `absence` and `absence_queued`; the two live all-clear tests assert the withheld interim state; full admin lane green at the close of plan 02; Phase 174 and 175 evidence units still pass | 02 / T3 | regression + full gate | `cd mailglass_admin && mix test test/mailglass_admin/quick_view_projection_test.exs test/mailglass_admin/operator_live_test.exs --seed 0`, then `mix verify.support_contract.admin`, and the `node --test` command above | exists |
| ABSS-03 (SC1) | real database: one delivered row reads "Not enough history yet"; a seeded flowing history with zero queued reads "Delivery reports are arriving" and earns "No issues found"; the same history plus one real stuck queued row does not | 05 / T1 | LiveView over real Postgres | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_live_test.exs --seed 0` | W0 |
| ABSS-03 | every verdict failure shape (raise, exit, malformed, unavailable verdict, timeout) reads "Can't check right now", never healthy; every queue failure shape withholds the all-clear; rest of the overview still renders | 05 / T2 ; 03 / T2 | LiveView with reader seam + contract | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_live_test.exs test/mailglass_admin/phase189_absence_contract_test.exs --seed 0` | W0 |
| ABSS-03 (SC3) | no Account selected: "Choose an Account", neither reader called, no card; Account selected: exact filter maps; a late result after the Account was cleared is not applied (assigns); PubSub refreshes coalesce | 05 / T2 ; 03 / T2 | LiveView + assigns + source detector | same two files as the row above | W0 |
| ABSS-03 | the two live all-clear tests flipped to the earned all-clear by arming a flowing reader and a zero queue reader, withheld cases (insufficient data, positive queue count) kept; full admin lane green | 05 / T3 | regression + full gate | `cd mailglass_admin && mix test test/mailglass_admin/operator_live_test.exs --seed 0` then `mix verify.support_contract.admin` | exists |
| ABSS-03 | no `telemetry: true` in admin lib; one anchored `DeliveryAbsence.verdict` call or capture and one anchored `read_tenant` call or capture | 05 / T1 ; 03 / T1 | count gates | greps in the plan verify blocks | n/a |
| ABSS-03 (SC2) | stalled and unconfirmable cards link to the awaiting-report list; queued link only when the count is above 0; following each link lists the real rows | 03 / T1 | LiveView over real rows | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_links_test.exs --seed 0` | W0 |
| ABSS-03 | prohibition contract: all-clear iff flowing with known-zero queue, literal gated by both predicates, unavailable never healthy, no cross-Account read, banned words (incl. "no problems"), detectors have teeth, mutants M8 to M14 | 03 / T2 | contract + mutation run | `cd mailglass_admin && mix test test/mailglass_admin/phase189_absence_contract_test.exs --seed 0` | W0 |
| ABSS-04 (SC4) | story set equals `DeliveryAbsence.verdicts()` (drift), every state plus loading plus two whole screens renders through the production components; scenario module carries the Boundary guard | 04 / T1, T2 | scenario + render | `cd mailglass_admin && mix test test/mailglass_admin/operator/absence_scenarios_test.exs --seed 0` | W0 |
| ABSS-04 (SC4) | 375 px frame, iframe container, test hooks on the frame only, index entry, Health story passes `absence` and `absence_queued`, pinned manifest JSON, Axe files, e2e specs and evidence scripts untouched | 04 / T2 | story-file scan + pinned-inventory gate | same test file plus the git-diff gate against PHASE_BASE | W0 |
| ABSS-04 | the guides state the card and the gate; existing Health guide assertions hold; core docs contract, brand guide contract and docs check green | 04 / T3 | docs tests | `cd mailglass_admin && mix test test/mailglass_admin/operator/health_overview_test.exs --seed 0 && cd .. && mix test test/mailglass/docs_contract_test.exs test/scripts/brand_design_md_test.exs --seed 0 && mix mailglass.docs.check` | exists |
| ABSS-03, ABSS-04 | whole admin lane green including the bundle check; new tests are in the lane | 05 / T3 ; 03 / T2 ; 04 / T3 | full gate | `cd mailglass_admin && mix verify.support_contract.admin` | exists |

## Wave 0 Requirements

- [ ] `test/mailglass/operator/deliveries_absence_filter_test.exs` (tracer, plan 01)
- [ ] `mailglass_admin/test/support/absence_live.ex` (shared LiveView helpers, plan 01; `seed_flowing!/1`, `failure_readers/0` and `queue_failure_readers/0` added in plan 05)
- [ ] `mailglass_admin/test/mailglass_admin/operator/absence_drill_in_test.exs` (plan 01)
- [ ] `mailglass_admin/test/mailglass_admin/operator/absence_card_test.exs` (plan 02)
- [ ] `mailglass_admin/test/mailglass_admin/operator/absence_live_test.exs` (plan 05; `async: false`, arms a global registry)
- [ ] `mailglass_admin/test/mailglass_admin/operator/absence_links_test.exs` (plan 03; `async: false`)
- [ ] `mailglass_admin/test/mailglass_admin/phase189_absence_contract_test.exs` (plan 03)
- [ ] `mailglass_admin/test/mailglass_admin/operator/absence_scenarios_test.exs` (plan 04)
- [ ] updated by design: `operator/health_overview_test.exs` (render helper gets a flowing `absence` and a zero `absence_queued`, plan 02), `quick_view_projection_test.exs` (`@health_overview_keys` gains `absence` and `absence_queued`, plan 02), `operator_live_test.exs` (two all-clear tests assert the withheld interim state in plan 02, then arm a flowing reader and a zero queue reader and assert the earned all-clear in plan 05; green after both plans)
- [ ] test seam: `OperatorFixtures.arm_absence_reader!/2` (with `queue_reader:` and `timeout_ms:`) and the `TestOperatorHook` assigns (global registry, because the reads run in async tasks; plan 05)
- [ ] no new ExUnit exclusion tag and no tag line of any kind added (core `test/support/suite_floor.ex` and `test/test_helper.exs`, admin `test/test_helper.exs` unchanged); no migration; no `mix.exs` or lockfile edit; the admin `mix.exs` has no `test_paths` or `test_pattern`, so the new files run in the full lane

## Guards (invariants, diff against PHASE_BASE, never HEAD)

| Guard | Command shape | Baseline | Mutation that turns it red |
|-------|---------------|----------|----------------------------|
| No migration, exclusion tag, test-helper, `mix.exs` or lockfile edit; no test tag line added | `git diff --quiet PHASE_BASE -- <paths>`, empty `git status --porcelain` for the paths, and no added `@tag`/`@moduletag` line in `mailglass_admin/test` or `test` | `[HEAD=0 EXPECT==0 @85afb69f]` | blank line in `mailglass_admin/test/test_helper.exs`, or `@moduletag :flaky` in a test file |
| "No issues found" exists once in admin lib source (comments excluded) | `grep -rhF` count | `[HEAD=1 EXPECT==1 @85afb69f]` | a second `@x "No issues found"` line |
| No `telemetry: true` in admin lib | `grep -rn` count | `[HEAD=0 EXPECT==0 @85afb69f]` | a `# telemetry: true` line |
| Atom creation from input in `operator_live.ex` stays at the single `cast_enum` site | `grep -c` count | `[HEAD=1 EXPECT==1 @85afb69f]` | `x = String.to_atom(y)` |
| Candidate predicate defined once in core | `grep -c 'terminal == false'` | `[HEAD=1 EXPECT==1 @85afb69f]` in `delivery_absence.ex`, `[HEAD=0 EXPECT==0 @85afb69f]` in `deliveries.ex` | the predicate added to `deliveries.ex` |
| Admin lane not narrowed | `grep -c 'test_paths\|test_pattern' mailglass_admin/mix.exs` | `[HEAD=0 EXPECT==0 @85afb69f]` | a `# test_pattern` line |
| Pinned Storybook inventories untouched | `git diff --quiet PHASE_BASE -- <manifest JSON, e2e dirs, Axe files, scripts>` | `[HEAD=0 EXPECT==0 @85afb69f]` | a blank line in `mailglass_admin/docs/storybook-axe-approved.json` |
| No internal ids in added admin docs or in `docs/api_stability.md` | git-diff grep against PHASE_BASE | `[HEAD=0 EXPECT==0 @85afb69f]` | a line with `D-05` and `Phase 189` |

All guards were run at plan time at HEAD, mutated, and restored (head 0, mutated 1, restored 0). The two "one reference" counts are acceptance gates, not guards: `grep -rnE 'DeliveryAbsence\.verdict(\(|/[0-9])'` and `grep -rnE 'DeliveryAbsence\.read_tenant(\(|/[0-9])'` over `mailglass_admin/lib` with comment lines removed, each `[HEAD=0 EXPECT==1 @85afb69f]` (they fail at HEAD by design, pass from plan 05). The patterns anchor to the call form (`(` or `/arity`) so `DeliveryAbsence.verdict_defaults/0`, `verdicts/0` and `verdict_reasons/0`, which the card copy needs, are not counted. Sample proof at plan time: a scratch file with a comment mention, one `verdict_defaults` call, one `verdicts` call, one `verdict_reasons` call, one `verdict/2` capture and one `read_tenant/1` capture counted 1 and 1 (the earlier unanchored pattern counted 4); appending a `verdict(` call made the count 2.

## Manual-Only Verifications

None. Every behavior has an automated command (D-52). Prohibitions are mutation-proven contract tests (METHODOLOGY, "Judgment-tier prohibitions are not an owner hand-off"): the recorded mutation runs are F1 to F3 of the core filter (plan 01), M1 to M3 (plan 02), M4 to M7 (plan 05) and M8 to M14 (plan 03), executor evidence in the SUMMARYs, backed by the durable detector teeth tests. Real-browser geometry at 320 to 1440 px and Axe on the new story are not run in this phase: the demo browser lane needs dependencies and a server that this checkout does not have, it is advisory, and its pinned inventories fail closed on additions; the Axe selected-case count is a later plan's decision (recorded in plan 04). The owner reviews the live screens at milestone close; that review is not a gate here.

## Source Coverage Audit (all four source types)

| Source | Item | Covered by |
|--------|------|-----------|
| GOAL | an operator opening the health overview sees the selected Account's verdict in plain words and can drill into the deliveries behind it | 02 (card), 01 and 03 (drill-in) |
| REQ | ABSS-03 verdict in words, drill-down, "select an account" state, no aggregation | 01, 02, 03 |
| REQ | ABSS-04 Storybook shows every verdict with realistic data, mobile first | 04 |
| SC1 | verdict in words; "No issues found" unreachable for any verdict but `:confirmed_flowing` (with a known-zero queue) | 02 T1-T2, 05 T1, 03 T2 |
| SC2 | follow the card to the filtered deliveries behind a stalled or unconfirmable finding | 01 (filter), 02 T2 (link eligibility), 03 T1 (links) |
| SC3 | no Account selected shows "select an account" and never aggregates | 05 T1-T2; 03 T2 |
| SC4 | Storybook shows every verdict, readable at mobile width first | 04 T1-T2 |
| CONTEXT | D-01 all-clear gate, `absence` attr default nil, literal once, mutation-proven; all-clear also withheld when the stuck-queued count is above 0 or unknown; headline "No failed emails recorded"; banned set includes `no problems` | 02 T1-T3, 05 T1-T2, 03 T2 (M3, M8, M14) |
| CONTEXT | D-02 card between observation and status, closed `absence_copy/4`, brand terms, thresholds from defaults and window, embedded icons only | 02 T1-T2 |
| CONTEXT | D-03 Account-present branch only, no read without an Account, tenant tag discards stale results | 05 T1-T2; 03 T1-T2 |
| CONTEXT | D-04 `start_async`, about 8 s timeout, no `telemetry: true`, failures read unavailable | 05 T1-T2 |
| CONTEXT | D-05 `absence` param, `restrict/3` delegation, parity test, hidden input, per-verdict links with counts above 0, queued link | 01 T1-T3, 02 T2, 03 T1 |
| CONTEXT | D-06 new story and scenario module, 375 px first, all verdicts plus loading, no manifest JSON edit, no Axe set extension (recorded) | 04 T1-T2 |
| CONTEXT | D-07 `phase189_absence_contract_test.exs`, teeth, no new tag; old tests updated by design | 03 T2; 02 T1, T3; 05 T3 |
| CONTEXT | D-08 existing classes first, bundle `--check`, inspect the diff | 01 T3, 02 T2, 05 T3, 03 T1 |
| CONTEXT | D-09 full `mix verify.support_contract.admin` is the gate | 05 T3, 03 T2, 04 T3 |
| RESEARCH | all-clear gate, closed copy table, loading as an assign state, link windows, hidden input pitfall, telemetry pitfall, stale async pitfall, pinned inventories, Heroicons, bundle landmine | 01 to 04 as cited above |
| RESEARCH | open question 1 (ship the stuck-queued link) | resolved by D-05: shipped in 03 T1 |
| RESEARCH | open question 2 (quiet links to awaiting rows) | resolved by D-05: `:quiet` shows no awaiting-report link; the card enforces it (02 T2, 03 T2) |

Interpretations recorded in the plans (not changes): the filter composes with `window_hours` and the card sets the finding's own lookback (01, 03); the awaiting-report list follows `read_tenant/1` semantics, so it is a superset of the verdict's `unconfirmed` evidence and the link prints no count (01, 02); the loading state is `aria-busy` with no live region because a Phase 177 markup test refutes `role="status"` in the Health source (02); PubSub-driven refreshes reuse a result under 30 seconds old (05); the queue leg ships in plan 05 with the verdict leg (not in the links plan) because the live all-clear cannot be earned or tested without it; the card, the async legs, the links plus contract, and the stories are four separate plans (02, 05, 03, 04) to keep each inside its context budget; plan 04 runs after plan 05 because plans 05, 03 and 04 edit shared test support files and a global registry, so they run one after another; there is no planned red window anywhere in the phase; the stale-result test observes the assigns after a late release, since LiveView itself prunes a replaced async result of the same name; it is owned by plan 05 Test 5 (mutants M5 and M6) and not duplicated in plan 03's contract file.

No item is MISSING. Deferred and excluded (not gaps): Axe selected-case extension, per-provider split, any notifier or email, Phase 190 sender preflight.

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
