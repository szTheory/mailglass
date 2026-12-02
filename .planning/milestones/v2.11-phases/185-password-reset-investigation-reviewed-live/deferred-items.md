# Phase 185 deferred items

## 1. Zoom preview test hangs at browser teardown on this Mac (found 2026-11-25, post-wave-1 gate)

- Test: `mailglass_admin/e2e/structural.spec.js:1884`, "Phase 171 rendered: actual 200% zoom retains preview controls and long identity at 320 CSS px".
- Local result: 30s timeout in the regression gate (twice, with retry) and once alone with `--retries=0`. Gate total: 36 passed, 1 failed.
- Trace: every assertion and the screenshot completed. `zoomContext.close()` never returned.
- CI on the branch base `224903c0` (run 45719145904, Operator Browser Gate): the same test passed in 656ms; 355 passed.
- The phase branch at `2c1efc1a` changes no admin `lib/` or `priv/` file and not this spec.
- Not established: why `close()` hangs locally (macOS 26.6.2, Playwright 1.65.1). Not rerun on the base commit locally.
- Disposition: filed, not fixed. Test unchanged. Read the Operator Browser Gate on the pull request in plan 185-03.

Other gate results at `2c1efc1a`: Storybook contracts 44/0, core 82/0, admin 1833/0 (1 excluded), inbound 481 tests and 3 properties/0 (3 excluded).
The first gate attempt stopped before any core test on a local `mix.lock` mismatch; `mix deps.get` in the root and inbound packages fixed it and changed no lock or mix file.

## 2. Storybook "System" theme shows light on a dark OS (found 2026-11-25, plan 185-02 screenshots)

- Observed on the review demo with a dark colour scheme on `flows/password_reset`, `delivery_investigation` and `quick_views/delivery` iframes: `data-theme` reads `mailglass-dark` at load, `mailglass-light` two seconds later, and dark again after an OS scheme change.
- Likely cause (not proven): the LiveView mount patches the server-rendered attributes back over what the review script set. Script: `reference/demo_app/dev/mailglass_demo_web/storybook.ex`.
- Predates this phase's flow (the two older stories do the same). Not changed: editing the script changes the pinned review-JS hash. Workaround: choose the Dark radio.

## 3. One flaky focus check in the local demo browser suite (2026-11-25)

- `reference/demo_app/assets/e2e/storybook-fidelity.spec.js:697`, "inbound normal and boundary quick views fit bounded responsive widths": after Shift+Tab from "Close quick view", focus was expected on "Next delivery" and stayed on the close link; passed on retry.
- Seen once, in the third local run (commit `6304fbda`); passed first time in the runs at `3a225b54`, `6fee7c94` and `178e1189`.
- The step drives the connected admin Quick view; this branch changes no `mailglass_admin/lib` or `priv` file. Not fixed. Left to the pull request's CI.

## 4. Demo evidence script stopped before any test, once (2026-11-25)

- Second local run of `scripts/run_demo_browser_evidence.sh` (commit `6304fbda`, no flags): exit 2, `sh: 1: cannot create /workspace/reference/demo_app/tmp/demo_browser_evidence/playwright-report.json: Directory nonexistent`, before Playwright started.
- The unchanged rerun and two later runs passed. Cause not established.

## 5. Findings from the owner review that no comment asked to change (carried over 2026-11-30)

- Product copy: "Replay is choice required."; space before the colon in "Delivered at <time> UTC :"; webhook replay jargon; "Retry suppression read" / "suppression evidence"; Health counts lack separators and write "account"; Inbound detail shows "Delivered to" twice; `stat_card` says "All clear" with no value; "Latest: Autoresponded" beside the badge "Auto-replied".
- Needs owner OK to edit `lib`: the long Fjordline mailer name and the `del_01JXW...` id come from the persona seed mirrored by `gallery_live.ex`.
- The live demo seed still uses `pw-*` addresses; the Flow story uses realistic ones.
- Missing Flow states (bounce then open, delayed, suppressed); the demo endpoint lacks `Phoenix.CodeReloader`; Inbound filters and summary were not tightened.
- 375 wide: the Time window select clips ("Last 7 da"); "Open full detail" needs a scroll in Quick view. Area previews are two-column (phone width).
- The "Phase 168 Account scope" browser test fails in the local time zone and passes with `TZ=UTC`; not compared against the unchanged tree.
- PhoenixStorybook iframe console error "reading 'document'" predates this phase.
- The owner may still veto: the Sent next step wording ("suppression list"), the stale-suppression sentence, and the outcome explanations (source of truth: `copy.ex`).
- Outcome cell: a mouse click that opens the row was checked in Chromium only.


## 6. Heading order on Full detail after the verdict-first move (2026-11-30, plan 185-03 Task 1)

- The header now reads h3 (verdict word), h4 ("Next step"), then h2 (subject), under the page h1. A verdict with no class has no h3.
- The axe lanes run WCAG tags only, and no test fails, so no heading level was changed (plan 185-03 Task 1).
- Disposition: deferred. Revisit if heading levels are changed for other reasons.


## 7. Flaky Storybook theme test in Demo Browser Evidence (2026-12-02, plan 185-03 Task 2)

- `delivery-investigation.spec.js` "password reset flow stories load at their direct links": the first try expected `mailglass-light` and received `mailglass-dark` on the story's theme owner; the retry passes (run 46798784492 on `3ca9ba25`). It passed on `d2e8f7b0`. Demo Browser Evidence then refuses any flaky case, so the advisory lane reads red.
- Cause not proven (probably a race between the Storybook theme setting and the assertion). This phase changes only a filter wrapper class since the last green run.
- Disposition: deferred; not fixed in this pull request.

## 8. Move the password-reset dark and 375px browser checks into a merge-blocking lane (owner chose follow-up, 2026-12-02)

- BRADM-01's real-browser proof (light, dark, 375px) runs only in Operator Browser Gate, which is advisory. CLAUDE.md says recurring checks belong in a merge-blocking lane.
- Work after this phase. No CI lane changed in Phase 185.
