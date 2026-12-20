# v2.12 Owner Runbook: delivery-absence signal

Owner hand-off for Phase 191. Everything automatable was run by Claude (see `191-VERIFICATION.md`). Three items remain, and only the first two need you before ship. Nothing here was executed by the agent that wrote it.

**What could not be checked here.** The demo app's dependencies are not fetched in this environment, so none of the URLs below were opened. Their paths come from the demo router (`reference/demo_app/lib/mailglass_demo_web/router.ex`), the Storybook story names (`189-04-SUMMARY.md`) and `guides/run-the-demo.md` (port 4015). The card states themselves are covered by rendered-component tests (`absence_scenarios_test.exs`, 24 tests). Step 1 is the first time the pages are seen in a browser.

## 1. Review the health card in the browser (brand and visual identity, yours to judge)

Start the demo per `guides/run-the-demo.md` (it prints `Dashboard http://localhost:4015`). Use a 375 px wide window first, then desktop.

Storybook, one story with ten states (open each state in the left list under Areas > Delivery reports):

1. http://localhost:4015/dev/storybook/areas/delivery_absence
   States, in order:
   1. `confirmed_flowing` reads "Delivery reports are arriving".
   2. `quiet` reads as nothing to judge, with three emails still queued and a link.
   3. `stalled` reads "Delivery reports have slowed or stopped", with a link and 38 emails.
   4. `silent` reads "No email sent for longer than usual".
   5. `unconfirmable` reads "Delivery reports cannot be confirmed", with a link and 38 emails.
   6. `insufficient_data` is the new-Account case.
   7. `unavailable` reads "The check did not finish".
   8. `loading` reads "The check is still running".
   9. `whole_screen_unconfirmable`: health with no all-clear (status reads "No failed emails recorded", no issue list).
   10. `whole_screen_stalled_long_unicode`: the stalled card above eight other issues.
2. http://localhost:4015/dev/storybook/areas/health_overview
   Only the northstar variation may say "No issues found"; the other four must not.

Look for: every state carries a word (never color or mark alone); no state reads as healthy except `confirmed_flowing`; nothing overflows at 375 px; dark mode via the Storybook theme switch.

The live screen (demo login sets the operator session, then lands on the overview for the Northstar account):

3. http://localhost:4015/demo/login?return_to=/ops/mail?tenant_id=northstar
   Expect the overview with a Delivery reports card. Which verdict it shows depends on the demo's seeded data, which was not checked. Judge layout and wording; the per-verdict states are in step 1.
4. Drill-in link shape used by the stalled and unconfirmable states (the account id in the stories is `northstar-outfitters`; use `northstar` in the live demo): http://localhost:4015/ops/mail?absence=awaiting_report&tenant_id=northstar&view=deliveries&window_hours=168
   Expect the deliveries list filtered to emails awaiting a delivery report. If the demo has no matching rows it will be empty, which is not a defect by itself.

If a URL does not render, `guides/run-the-demo.md` "`/dev/storybook` returns a 500" explains the one known cause (a demo container that predates the `phoenix_storybook` dep needs a clean boot).

## 2. Optional, non-gating: confirm the Resend sending-only key limit (credentials)

Decision D-02 in `.planning/phases/190-sender-domain-preflight-gated-cuttable/190-CONTEXT.md`. With a real Resend sending-only key in your shell (never paste it into a file or chat):

```bash
curl -sS -w '\n%{http_code}\n' 'https://api.resend.com/domains?limit=1' \
  -H "Authorization: Bearer $RESEND_SENDING_KEY"
```

Expected: HTTP 401 with `restricted_api_key`. That confirms the sender-domain preflight cut. If it returns 200, the flip rule is met: tell Claude, and a follow-up reopens PREF-02/03. Skipping this changes nothing about the release.

## 3. Release path (ship/no-ship is yours; nothing was done here)

Facts, from `CLAUDE.md` "What This Is" and "Commit & Branch Conventions", and `.planning/release-target.json`:

1. Releases go through the fail-closed ledger `.planning/release-target.json`: `inactive` -> `captured` -> `authorized` -> `published` -> `completed` -> `inactive`. It reads `inactive` now (baselines 2.8.0 / 2.8.0 / 2.5.0). It was not touched.
2. v2.12 is documentation, tests and admin surface work. Whether it ships as a release is your decision; no `feat:` commit was added by Phases 190 or 191, and Phase 191 commits are `docs(191):` only.
3. If you ship: Hex publishes only from a protected ref through `publish-hex.yml`'s protected exact candidate-digest dispatch. There is no manual approval step (owner decision 2026-12-10; do not re-add one).
4. Close-out comes after the Hex publish, not before. A separate, reviewed PR returns `.planning/release-target.json` to `inactive` and advances the published baseline of record. Skipping it strands the ledger and fails `release-please` closed. Ledger edits are never mixed into other work.
5. This is ROADMAP Phase 191 success criterion 3. It is recorded as pending owner ship, executed in that close-out PR, and is intentionally not a gap in this phase.
6. Verify published versions from the Hex API (`https://hex.pm/api/packages/mailglass`, `.../mailglass_admin`, `.../mailglass_inbound`), not from docs.
