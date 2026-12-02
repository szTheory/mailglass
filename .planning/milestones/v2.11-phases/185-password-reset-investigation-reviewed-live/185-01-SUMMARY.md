---
phase: 185-password-reset-investigation-reviewed-live
plan: 01
subsystem: ui
tags: [phoenix-storybook, liveview, playwright, exunit, mailglass-admin, reference-demo]

requires:
  - phase: 182-admin-words-and-layout-one-job-first
    provides: verdict, timeline and suppression components, seed_phase182_journey!/0, D-15 detail order
provides:
  - Storybook Flow story flows/password_reset (variation detail_typo_bounce) built from production components
  - MailglassDemo.PasswordResetScenarios (variation_ids/0, flow/1, screen/1), shared by the story and the admin test build
  - Retained delivery investigation and delivery Quick view fixtures that read Delivered or Failed instead of undetermined
  - Primitives and Flows folder indexes; the Storybook root is no longer labelled Primitives
  - Three browser tests for the password-reset journey (light, dark, 375px) and the phase182-journey reset scenario
affects: [185-02, 185-03, operator-browser-gate, demo-browser-evidence]

actuals:
  tokens: 5933
  tasks: 3
  commits: 5
plan_head_before: 224903c08daf7274e58d6275f819519850136e91
plan_head_after: 2c1efc1a847847330d54abb9ad6c00df66653a03
commits: 5

tech-stack:
  added: []
  patterns:
    - A Flow story and its required ExUnit test render one shared composition module from reference/persona_spec
    - Shared story compositions import only sigil_H, so they export no component registry

key-files:
  created:
    - reference/persona_spec/password_reset_scenarios.ex
    - reference/demo_app/storybook/flows/password_reset.story.exs
    - reference/demo_app/storybook/flows/_flows.index.exs
  modified:
    - reference/persona_spec/quick_view_scenarios.ex
    - reference/demo_app/storybook/primitives/_primitives.index.exs
    - mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs
    - mailglass_admin/test/support/endpoint_case.ex
    - mailglass_admin/e2e/operator.spec.js

key-decisions:
  - "The Flow story reuses the Delivery investigation theme owner and radio name, so the pinned Storybook review-JS hash is unchanged"
  - "In the browser spec the status mark is read from the enclosing table row or card, because below 768px the row test id sits on the card's open button and the mark is its sibling"
  - "No product screen changed: at 375x812 the verdict top measured 585.6px on both histories, so the Task 4 order checkpoint was not raised"

patterns-established:
  - "Retained delivery story ids are read from quick_view_scenarios.json and each must render the verdict class its recorded last event implies"

requirements-completed: [] # BRADM-01 is shared with 185-02 and 185-03; requirements.ready-ids reports it blocked, so it is not completed here

coverage:
  - id: D1
    description: "Shared composition and Flow story module render a typo bounce through the production DetailHeader, Timeline and SuppressionCard, reading Failed with the recorded cause, matching the persisted bounce row (the served Storybook page was not loaded in this plan)"
    requirement: BRADM-01
    verification:
      - kind: unit
        ref: "mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs#password reset flow"
        status: pass
      - kind: other
        ref: "reference/demo_app: mix run --no-start -e 'Code.compile_file(\"storybook/flows/password_reset.story.exs\")'"
        status: pass
    human_judgment: false
  - id: D2
    description: "All nine retained delivery investigation variations and all four rendered delivery Quick view scenarios render Delivered or Failed, never the undetermined sentence"
    requirement: BRADM-01
    verification:
      - kind: unit
        ref: "mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs#retained delivery stories read a verdict"
        status: pass
    human_judgment: false
  - id: D3
    description: "Primitives index lives in primitives/, Flows has its own index, and the compiled Storybook root is named Storybook"
    verification:
      - kind: other
        ref: "test ! -e reference/demo_app/storybook/_primitives.index.exs && test -f reference/demo_app/storybook/primitives/_primitives.index.exs"
        status: pass
      - kind: other
        ref: "reference/demo_app: mix run --no-start printing MailglassDemoWeb.Storybook.content_tree()"
        status: pass
    human_judgment: false
  - id: D4
    description: "Mounted admin journey in a real browser (search by email, Needs attention count, Quick view, Full detail verdict, sent is not delivered, next step, timeline, no horizontal scroll) in light, dark and at 375px with the verdict inside the first screen"
    requirement: BRADM-01
    verification:
      - kind: e2e
        ref: "mailglass_admin/e2e/operator.spec.js#password reset never arrived: light|dark|375px"
        status: pass
    human_judgment: false

duration: 14min
completed: 2026-11-26
status: complete
---

# Phase 185 Plan 01: Password-reset flow story, truthful retained stories and browser journey Summary

**A typo bounce now reads Failed with its recorded cause in a new Storybook Flow and in the mounted admin in a real browser (light, dark, 375px), and no retained delivery story reads as undetermined.**

## Performance

- **Duration:** about 14 min
- **Started:** 2026-11-26T01:52:00Z
- **Completed:** 2026-11-26T02:06:08Z
- **Tasks:** 3 completed (Task 4 is conditional and did not apply)
- **Files modified:** 8 (450 insertions, 14 deletions)
- **Actuals note:** `actuals.tokens` is chars/4 over the realized diff. Chars/4 over the whole changed files is 35772.

## Order checkpoint

order checkpoint: not raised

Task 3 ended green with no product change, so the owner was asked nothing and no "Order answer:" line exists. Question Q2 in plan 185-02 stays open.

## Measured numbers (committed bundle, Chromium 1255)

| Screen (both histories) | 375x812 | 1280x900 |
|---|---|---|
| List `scrollWidth` / `innerWidth` | 375 / 375 | 1280 / 1280 |
| Quick view `scrollWidth` / `innerWidth` | 375 / 375 | 1280 / 1280 |
| Full detail `scrollWidth` / `innerWidth` | 375 / 375 | 1280 / 1280 |
| Full detail verdict top (typo bounce) | 585.6px (under 812) | not asserted |
| Full detail verdict top (sent, no report) | 585.6px (under 812) | not asserted |

Measured with temporary console logging that was removed before the commit. There is no before/after pair because nothing needed fixing. `mailglass_admin/lib/mailglass_admin/operator/detail_header.ex` did not change (`git diff main...HEAD` is empty for it; `Components.message_identity` at line 39 is still called before `Components.delivery_verdict` at line 47). `app.css` and both `superseded.json` markers did not change.

## Accomplishments

- `MailglassDemo.PasswordResetScenarios` holds the fixtures and one screen composition; the Flow story is at `/dev/storybook/flows/password_reset`.
- The delivery fixtures carry the lifecycle fields the operator projection returns, through a private `lifecycle/2`.
- The sidebar index moved into `primitives/` (pre-open setting removed) and `flows/` has its own index.
- The advisory Operator Browser Gate now holds the password-reset journey in three cells, each covering `pw-bounce@example.com` and `pw-sent-no-report@example.com`.

## Task Commits

Branch `gsd/phase-185-password-reset-reviewed-live`, from `main` at `224903c0`. Not pushed.

1. **Task 1: one path end to end** - `d76dc920` (chore(demo)), `976366ee` (test(admin))
2. **Task 2: truthful stories and sidebar root** - `935ae5a0` (test(admin), RED), `59a3c474` (chore(demo), GREEN)
3. **Task 3: ordinary case, dark and 375px** - `2c1efc1a` (test(admin))

No `.planning` file is committed (`commit_docs: false`).

## Verification evidence

**Task 1**

- `mix test quick_view_projection_test.exs phase182_time_status_contract_test.exs --warnings-as-errors`: 62 tests, 0 failures.
- Story compile: exit 0. It logs "cannot load source for component", which the existing `delivery_investigation.story.exs` also logs under the same command.
- Browser: `1 passed`.
- Tracer gate (interactive, end-of-phase, automated-only verify): re-run on committed content passed; "Tracer verified end-to-end — expanding".
- **Mutation:** with `bounced_at` removed from the fixture, `test password reset flow the typo bounce reads Failed with the recorded cause, as the persisted row does` went red (`data-verdict-class` `["undetermined"]`, expected `["failed"]`). The file was restored and its sha256 matched the pre-mutation value.

**Task 2 RED (before the fixture fix)**

- Command: `mix test test/mailglass_admin/quick_view_projection_test.exs --only describe:"retained delivery stories read a verdict"`, exit 2, 29 tests, 2 failures, 27 excluded.
- `every retained Delivery Quick view scenario reads its recorded outcome`: expected `{"northstar_normal", ["failed"]}`, got `["undetermined"]`.
- `every retained Delivery investigation variation reads its recorded outcome`: expected `{"northstar_complete", ["delivered"]}`, got `["undetermined"]`.
- Semantic assessment: both target tests ran and failed on the planned assertion, for the planned reason (fixtures without lifecycle keys).

**Task 2 GREEN**

- Same filter: 29 tests, 0 failures, 27 excluded.
- With `password reset flow` added to the filter: 29 tests, 0 failures, 25 excluded. Both describe blocks named by the first prohibition pass, so its status in `185-01-PLAN.md` is now `resolved`.
- `quick_view_projection_test.exs` with `phase182_journey_test.exs`, `--warnings-as-errors`: 77 tests, 0 failures.
- `quick_view_scenarios.json` and `delivery_investigation.story.exs` are unchanged against `main`.

**Task 3, on the committed tree at `2c1efc1a`**

- Product, test and reference paths clean.
- Browser: `3 passed` (light, dark, 375px).
- `mix format --check-formatted` (admin and root): exit 0.
- `mix verify.support_contract.admin`: bundle matches a fresh build (138589 bytes); 1833 tests, 0 failures, 1 excluded.

**Lane placement:** the ExUnit assertions are in the required Support Contract Admin lane. The three browser tests are in the Operator Browser Gate, which is advisory and not part of CI Green; plan 185-03 reads it on the pull request.

## Decisions Made

See `key-decisions` above.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Compiler type warning under `--warnings-as-errors`**
- **Found during:** Task 1
- **Issue:** `assert ids != []` in the new test raised a "distinct types" warning, so the run aborted with 62 tests and 0 failures.
- **Fix:** assert that `:detail_typo_bounce` is in the list.
- **Files modified:** `mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs`
- **Committed in:** `976366ee`

**2. [Rule 1 - Bug] Browser locator did not fit the card layout**
- **Found during:** Task 3, first run: light and dark passed, 375px failed.
- **Issue:** below 768px the `operator-delivery-row` test id is on the card's open button, so the status mark is not inside it. This was a spec defect, not a red verdict-position or scroll check, so Task 4 did not apply.
- **Fix:** read the recipient and mark from the enclosing `tr` or `li`. The verdict-position and scroll assertions are as planned.
- **Files modified:** `mailglass_admin/e2e/operator.spec.js`
- **Committed in:** `2c1efc1a`

### Departures from a generic executor step

**3. No machine RED verdict for Task 2.** The generic TDD step asks for `check tdd-red-evidence`. ExUnit output is not one of its formats, and the repository rule for this phase forbids adding a verification script, so no reporter adapter was written and the classifier was not run. The RED record above is manual. `workflow.tdd_mode` is off and the plan type is `execute`.

---

**Total deviations:** 2 auto-fixed (1 blocking, 1 bug in new test code), 1 departure from a generic step.
**Impact on plan:** no scope change and no product code change.

## Issues Encountered

- `mix deps.get` in `mailglass_admin` and `reference/demo_app` changed no lock file. Both runs warned that the local Hex authentication session has expired; public packages resolved without it.
- Chromium 1255 was missing and was installed with `npx playwright install chromium`, with `PLAYWRIGHT_SKIP_BROWSER_GC=1` so other cached browser builds were not removed.

## Known Stubs

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- **Owner demo stack:** `mailglass-demo` bind-mounts this checkout, so its dev code reload can pick up these edits, including half-finished ones while a task runs. It was not started, stopped, restarted, exec'd into or reseeded. One read-only `docker ps` listing confirmed it was still up.
- **Not observed:** no Storybook page was loaded in a browser. Plan 185-02 adds the direct-link browser test and the live walk-through.
- **Axe:** Storybook output changed, so new Storybook axe findings, if any, will surface in the advisory Demo Browser Evidence job (plan 185-02 reads it).
- **Sidebar order (read in PhoenixStorybook source, not rendered):** folders with an index sort first, so Primitives (1) and Flows (2) should now list above the root stories and Quick views. Primitives also starts closed.
- **Possible review comment, unchanged here:** in the card layout only the recipient, subject and mailer block opens Quick view; the status mark, ID and times sit outside that button.
- **BRADM-01** is not marked complete; 185-02 and 185-03 share it.

## Self-Check: PASSED

- All eight changed product, test and reference files and this summary exist.
- Commits `d76dc920`, `976366ee`, `935ae5a0`, `59a3c474` and `2c1efc1a` are ancestors of HEAD.
- Stub scan of the three new files found nothing.

---
*Phase: 185-password-reset-investigation-reviewed-live*
*Completed: 2026-11-26*
