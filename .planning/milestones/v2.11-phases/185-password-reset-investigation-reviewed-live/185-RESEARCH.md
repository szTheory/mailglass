# Phase 185: Password-reset investigation, reviewed live - Research

**Researched:** 2026-11-25
**Domain:** Phoenix LiveView admin, PhoenixStorybook 1.2.0, Playwright, the Phase 182 after-catalog gate
**Confidence:** HIGH for code facts, MEDIUM for commands not run in this session

All paths are relative to the repository root. Product source equals `main` at `224903c0`
(`git status` showed no change under `lib`, `mailglass_admin`, `mailglass_inbound`, `reference`,
`brandbook`, `scripts`, `.github` or `test`). No tests, builds, captures or containers were run or
started. Read-only observations: HTTP GET requests against the demo that was already running on
`127.0.0.1:4015` (including `/demo/login` into a throwaway cookie jar), `docker ps`, `gh run view`,
`gh pr list`, and loading two Node modules without running them.

<user_constraints>
## User Constraints (no CONTEXT.md and no UI-SPEC for Phase 185, by choice)

Sources: `.planning/ROADMAP.md`, `.planning/METHODOLOGY.md`, `.planning/V2.11-BACK-ON-TRACK.md`,
`182-CONTEXT.md`.

### Locked: ROADMAP Phase 185 (verbatim, `.planning/ROADMAP.md:268-280`)

DATA_LQ20NKCG_START
> **Goal:** The owner can follow "a customer says the password reset never arrived" end to end, in Storybook and in the mounted admin, on the running screens. One fix pass follows the owner's review.
> **Depends on:** Phase 182 code on `main` (#331). Nothing from Phase 184.
> **Requirements**: BRADM-01, BRADM-07
> **Success Criteria** (what must be TRUE):
> 1. Storybook shows the investigation at Screen or Flow level with direct links, rendering production components: an ordinary state and at least one meaningful failure or unknown.
> 2. The mounted journey (search by email, Needs attention, Quick view, Full detail with verdict, "sent is not delivered" and a next step) passes in a real browser in light, dark and at 375px on a clean commit.
> 3. The owner reviews the running screens from a runbook with full URLs. Each comment is recorded with its outcome, and one fix pass is applied.
> 4. After the fix pass, the existing after-mode capture and review gate runs once, with a separate review agent and the served SHA recorded after a server restart (BRADM-07).
> 5. Behaviour is covered by existing tests and CI lanes. No new verification script, route or receipt format.
> **Plan budget**: at most 5
> **Notes:** Move `reference/demo_app/storybook/_primitives.index.exs` into `primitives/`; at the root it is likely to label the whole sidebar "Primitives" (checked in source, not rendered).
DATA_LQ20NKCG_END

### Locked: METHODOLOGY "Verification Stays Smaller Than the Product" (verbatim extracts)

DATA_XZ033N25_START
> - A second consecutive plan that changes only verification code or evidence stops the work: bring the owner a plain-language choice.
> - Use ordinary commits, one branch, one pull request and ordinary CI. No one-use routes, copied plan namespaces or immutable receipts as a precondition for retrying.
> - One full gate per commit; at most two fix cycles per check, then narrow it or drop it.
> - Verify only what is committed, from a clean checkout.
> - Stories call production components. Levels are Primitives, Patterns, Areas, Screens, Flows. A catalog row or story ID is not rendered evidence.
> - Do not start with a coverage manifest or state grid, hash-bound screenshots, a width-by-theme matrix, a second gallery or an LLM scorer.
DATA_XZ033N25_END

### Locked: Phase 182 decisions that govern these screens (condensed; read `182-CONTEXT.md` for text)

| ID | Constraint |
|----|------------|
| D-01..D-04 | One verdict per class, computed only in `MailglassAdmin.Copy`. "Sent is not delivered" on every Sent verdict. No retry promise or time. No cause for a nil reason. |
| D-05, D-06 | A row without the lifecycle keys gets "Status cannot be fully determined with this mailglass version." |
| D-07 | "Needs attention" is a summary count plus row marks, not a filter (owner-vetoable; a filter is a deferred core change). |
| D-08..D-10 | Every time shows its zone; status is pane mark plus word. |
| D-11, D-13 | Words: Activity, Admin, Account; mailer plain name with accessible tooltip; no `title`. |
| D-15 | List: h1, email search, summary, rows. Detail: verdict, evidence, raw events collapsed. 375px, no horizontal scroll, 44px controls. |
| D-20 | Required proof is ExUnit; browser lane is advisory. |
| D-21 | Reviewer protocol and gate (below). |
| D-23, D-24 | Class changes rebuild `app.css` and update `superseded.json`; cheap preflight order. |
| D-25 | Core and admin UI never share a commit. |

### Claude's Discretion
Story location and fixtures, test placement, plan split (at most 5), runbook wording.

### Deferred / OUT OF SCOPE
BRADM-06 and the other 10 open requirements; INSIGHT-01..03; a server-side Needs attention filter;
anything from Phase 184 (do not run its routes or copy its patterns, including the hashing and
one-use rules still in `AUTONOMOUS-PLAYBOOK.md`); publishing or releasing; `reset --hard`, `clean`,
`stash`; committing `research/cross-project/`.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description (`REQUIREMENTS.md`) | Research support |
|----|-------------|------------------|
| BRADM-01 | An operator can search by email, find the delivery under Needs attention, and read a timeline with a verdict, "sent is not delivered", and a next step, through the real LiveView in light, dark and 375px. | Server behaviour is already proven in the required lane (Finding 2). Missing: a browser journey in any CI lane, and a faithful Storybook flow (Finding 1). |
| BRADM-07 | A separate agent reviews each scenario against the book with a rejection gate, and evidence is stored at unique paths with the served SHA recorded after a server restart. | Capture driver, rubric, `ReviewGate` and required-lane test exist; review assembly is manual and the last catalog is superseded (Finding 4). |
</phase_requirements>

## Summary

The product screens exist. The gaps are in what the owner will see and in how it gets proven.
Three things are broken or misleading today and should be fixed before the owner looks: (1) the
existing "Delivery investigation" and delivery "Quick view" stories render "Status cannot be fully
determined with this mailglass version." with an "Unknown" badge, because their fixtures lack the
lifecycle keys; (2) the sidebar root is labelled "Primitives"; (3) the demo currently running on
port 4015 is nine days old, serves stale CSS, and holds no password-reset rows.

No CI lane runs the password-reset browser journey. The cheapest existing lane is the Operator
Browser Gate (advisory), with a few tests appended to `mailglass_admin/e2e/operator.spec.js` and one
scenario clause on the existing test-only reset endpoint. The after-mode capture loads on `main` but
cannot run from the owner's checkout (dirty tree) and, with default settings, would take over the
owner's demo; run it from a clean clone under its own Compose project. The review harness that
produced the last verdicts was never committed and has to be reassembled in scratch space.

**Primary recommendation:** four plans: (1) fix and add the Storybook flow plus the browser journey,
(2) prepare the demo, owner review from a runbook, (3) one fix pass, (4) capture and review gate once,
then sign off BRADM-01 and BRADM-07.
(Superseded numbering: the plans on disk are three, 185-01 to 185-03; steps 3 and 4 are both in
185-03.)

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary | Rationale |
|------------|-------------|-----------|-----------|
| Tenant-scoped search and lifecycle fields | API / core (`Mailglass.Operator.Deliveries`) | DB | Already complete; no core change expected |
| Verdict wording | Admin server (`Copy`) | `Components` renders | One computation point (D-01) |
| Search debounce, focus, local time, theme | Browser (admin hooks, root cookie) | LiveView | Only a real browser proves these |
| Storybook flow and fixtures | Demo app dev (`reference/`) | Admin test build compiles `persona_spec` | Dev-only; never shipped |
| Journey proof | Admin test server + Playwright | ExUnit LiveViewTest | Existing lanes |
| Capture and review | Local Docker demo + review agents | Required ExUnit test validates files | Not run by CI |

## Findings

### 1. Storybook (success criterion 1)

**Routes.** `live_storybook("/dev/storybook", ...)` at root scope
(`reference/demo_app/lib/mailglass_demo_web/router.ex:45`). PhoenixStorybook 1.2.0 defines `/`,
`/*story`, `/iframe/*story` under that mount (`deps/phoenix_storybook/lib/phoenix_storybook/router.ex`).

| Existing URL (`http://localhost:4015` +) | Level | Renders |
|---|---|---|
| `/dev/storybook/delivery_investigation` | root, no level | `DetailHeader`, `SuppressionCard`, `ReplayAction`, `ReplayModal` |
| `/dev/storybook/quick_views/delivery` | "Quick views" | `Operator.QuickView.quick_view/1` |
| `/dev/storybook/{account_scope,foundations,health_overview,inbound_evidence,preview_authoring,preview_chrome}` | root | other jobs |
| `/dev/storybook/primitives/{nav_link,nav_pill,stat_card,tenant_chip,theme_picker}`, `/dev/storybook/quick_views/inbound` | primitives / quick views | other |

[VERIFIED: sidebar links in the running demo's rendered HTML] There is no `screens/` or `flows/` folder.

**What `delivery_investigation.story.exs` covers** [VERIFIED: `reference/demo_app/storybook/delivery_investigation.story.exs:6-81`]:
nine variations (`:northstar_complete`, `:fjordline_long_unicode`, `:suppression_stale`,
`:suppression_unavailable`, `:unknown_expiry`, `:replay_ambiguous`, `:replay_unavailable`,
`:replay_denied`, `:replay_failed`). All nine deliveries are `sent` + `delivered`
(`quick_view_scenarios.json`). Missing for criterion 1: email search, Needs attention, the list, Quick
view, the timeline, any failed or unknown delivery, and Flow or Screen placement.

**Defect: every verdict is "undetermined".** The builders omit the lifecycle keys
[VERIFIED: `reference/persona_spec/quick_view_scenarios.ex:49-61` and `:490-504`]:

DATA_FVHGQC1Z_START
```elixir
# investigation_delivery/2 keys, complete list:
id, tenant_id, recipient, subject, status, last_event_type, last_event_at,
provider, provider_message_id, mailable, stream
# copy.ex:175 and :322
@undetermined_sentence "Status cannot be fully determined with this mailglass version."
if Map.has_key?(row, :bounced_at) do
```
DATA_FVHGQC1Z_END

[VERIFIED: runtime observation] Both
`/dev/storybook/iframe/delivery_investigation?variation_id=northstar_complete` and
`/dev/storybook/iframe/quick_views/delivery?variation_id=northstar_normal` render that sentence,
`data-verdict-class="undetermined"` and an "Unknown" badge.

**Do not rewrite or move this story.** Its path, nine ids and scenario counts are pinned by
`delivery-investigation.spec.js:6-48`, the Phase 174/175 checkers and the Storybook axe selection.
Fix the fixtures (Code Examples) and add a separate Flow story.

**Index file.** [VERIFIED: `deps/phoenix_storybook/lib/phoenix_storybook/entries.ex:39,57,65-68,113-149`]
Only files ending `.index.exs` are read, and each applies to the folder that contains it; the root is
built with `content_tree |> root_entry() |> maybe_apply_index()`. The current file
[VERIFIED: `reference/demo_app/storybook/_primitives.index.exs:1-8`]:

DATA_53F22IN3_START
```elixir
def folder_name, do: "Primitives"
def folder_open?, do: true
def folder_index, do: 1
```
DATA_53F22IN3_END

[VERIFIED: runtime observation] The rendered sidebar shows "Primitives" twice: the root and the
folder. This upgrades the roadmap note from "likely" to confirmed. Moving the file into
`primitives/` (same filename) is correct for 1.2.0. **But moving it unchanged breaks a test:**
`folder_open?: true` pre-opens the folder
(`deps/.../live/sidebar.ex:34-40`), and `quick-views.spec.js:74-76` clicks the folder and expects
`phx-click="close-folder"`, which means "now open". Clicking a pre-opened folder closes it. Delete
`folder_open?` (default `false`) in the moved file. `storybook-hooks.spec.js:269` tolerates either.
[VERIFIED: source read; test not run]

**Direct links for a new `storybook/flows/password_reset.story.exs`:**
`/dev/storybook/flows/password_reset` (all variations, anchors use `-` for `_`) and
`/dev/storybook/iframe/flows/password_reset?variation_id=<id>` (one state, no sidebar or code tabs;
best for the owner and for 375px). `?variation_id=` on the non-iframe page does not filter the list
(it selects the playground variation).

**Story mechanics that bite**
- The sandbox CSS is the committed admin bundle. Tailwind scans only `assets/css` and `lib/`
  (`mailglass_admin/assets/css/app.css:12-15`), so a class used only in a story is unstyled. Reuse
  classes production already uses, or inline styles.
- The Light/Dark/System picker is wired for two owners only
  [VERIFIED: `reference/demo_app/dev/mailglass_demo_web/storybook.ex:44-47`: `quick-view-story`,
  `delivery-investigation-story`]. Reuse `data-theme-owner="delivery-investigation-story"` and its
  radio name; adding an owner means updating the pinned review-JS hash. By the same source, pickers in
  the other composed stories do nothing (not observed; off this job).
- Stories compile lazily in dev; a new folder or moved index is picked up by a backend recompile.
  Restart to be certain.

### 2. Mounted journey (success criterion 2)

| Step | `phase182_journey_test.exs` (required lane) | `phase182-journey.spec.js` `@advisory` (no CI lane) |
|---|---|---|
| Search by email | yes (`:581-639`) | yes, typo bounce only |
| Needs attention count | yes (`:49-137`, `:635`) | no |
| Row mark + word | yes | no |
| Quick view verdict line | yes (`:441-458`) | visible only |
| Full detail verdict, next step | yes (`:460-476`) | verdict visible; text not asserted |
| "Sent is not delivered" | yes (`:510-519`) | no |
| Light / dark | dead-render `data-theme` only (`:722-745`) | 375 and 1440, both |
| 375px overflow, 44px, fonts, local time | class tokens only | yes |

The demo spec runs only through the capture driver; no workflow references it
[VERIFIED: grep of `.github/workflows`, `playwright.config.cjs`, the demo evidence script]. It lives
in `./catalog`, outside the demo `testDir`.

| Lane | Required? | Last `main` run | Fit |
|---|---|---|---|
| Support Contract Admin | yes (in `CI Green`) | success, 387 s | ExUnit only |
| **Operator Browser Gate** | **no** | success, 727 s | **Use this.** Real Chromium, mounted admin, journey fixtures already exist |
| Demo Browser Evidence | no | success, 783 s | Needs rows the e2e DB lacks: `JourneySeed` has no HTTP endpoint by design and specs reset the DB; wrapped in Phase 174/175 receipts |

[VERIFIED: `.github/workflows/ci.yml:967-1055,1445-1470` (`ci_green.needs` omits both browser jobs);
`gh run view 45719145904`] Report the browser result as advisory and check it explicitly on the PR;
"CI Green" does not include it. Do not promote it (`MAINTAINING.md:389`).

Smallest change: add one clause beside `endpoint_case.ex:213` mapping
`?scenario=phase182-journey` to `OperatorFixtures.seed_phase182_journey!()` (no new route), and append
tests to `mailglass_admin/e2e/operator.spec.js`. Fixture recipients are `pw-<case>@example.com`
(`pw-bounce`, `pw-sent-no-report`, `pw-nil-reason-bounce`, `pw-bounce-then-open`) on tenant
`browser-tenant` [VERIFIED: `mailglass_admin/test/support/operator_fixtures.ex:1093-1111`].

**Local commands** (not run this session)

```bash
export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27 ASDF_NODEJS_VERSION=22.23.3
cd mailglass_admin
mix format --check-formatted && mix mailglass_admin.assets.build --check
mix test test/mailglass_admin/phase182_journey_test.exs test/mailglass_admin/quick_view_projection_test.exs
mix verify.support_contract.admin
npx playwright install chromium        # Playwright 1.65.1 wants chromium 1255; not in the local cache
npx playwright test --config=playwright.config.cjs --workers=1 e2e/operator.spec.js -g "password reset"
```
Port 4101 (`BROWSER_SERVER_PORT`), Postgres `localhost:5432`, `postgres/postgres`, database
`mailglass_test`; the Playwright config starts the server and seeds it. Outside CI it reuses any
server already on 4101, so confirm the port is free. `npm run test:operator-browser` also rebuilds
`app.css` first. The full demo e2e suite in an isolated, self-cleaning Compose project is
`bash scripts/run_demo_browser_evidence.sh` (never point demo specs at the owner's demo: they reset
its database).

### 3. Owner review runbook (success criterion 3)

Facts the runbook must respect:
- [VERIFIED: runtime observation] The running `mailglass-demo` stack (bound to this checkout, up 9
  days) serves `css-92945867...` while `mailglass_admin/priv/static/app.css` is md5 `e7327f44...`.
  Searching `pw-typo-bounce@northstar.example` returns "No activity matches the current filters".
- `JourneySeed` is never called at boot (`reference/demo_app/lib/mailglass_demo/journey_seed.ex:16-20`).
  Boot runs `mix ecto.setup`, whose seeds call `DemoData.reset!/0`, so **every restart removes the
  rows**. Running the seed twice collides on fixed idempotency keys.
- Delivery IDs are generated per insert (no `id` set in the seed), so **IDs change on every reseed**.
  Recipients and search URLs are stable. The seed prints one `JOURNEY_CASES_JSON=` line with each
  `delivery_id`; build full-detail URLs from it.
- Rows are 12 to 42 minutes old at seed time; the default window is 168 hours.
- Restart after edits. The endpoint has no `plug Phoenix.CodeReloader`; code reload fires from the
  socket transports (`phoenix/transports/websocket.ex:52`, `long_poll.ex:32`), so a first page load
  can be stale, and CSS is embedded at compile time. `restart`, wait healthy, reseed.

Prepare (from this checkout, on the phase branch). `make demo` alone does not force a recreate.

```bash
docker compose -f compose.demo.yml up -d --build --force-recreate --wait demo
docker compose -f compose.demo.yml run --rm --no-deps -T demo mix run -e 'MailglassDemo.JourneySeed.seed!()'
curl -sSL -c "$JAR" -b "$JAR" http://127.0.0.1:4015/dev/mail | grep -o 'css-[a-f0-9]\{32\}' | head -1
md5 -q mailglass_admin/priv/static/app.css     # must match
```
The `run` form is the one that worked in 182-06 (`exec` collides with the listening endpoint)
[CITED: `182-06-SUMMARY.md`].

| Step | URL |
|---|---|
| Sign in | `http://localhost:4015/demo/login?return_to=%2Fops%2Fmail%3Ftenant_id%3Dnorthstar%26view%3Ddeliveries` |
| Failure, search | `http://localhost:4015/ops/mail?tenant_id=northstar&view=deliveries&search=pw-typo-bounce%40northstar.example` |
| Ordinary (sent, no report) | same with `search=pw-sent-no-report%40northstar.example` |
| Unknown cause | `...pw-nil-reason-bounce...` |
| Others | `...pw-bounce-then-open...`, `...pw-deferred...`, `...pw-suppressed...` |
| Quick view | click the row |
| Full detail | `http://localhost:4015/ops/mail?tenant_id=northstar&view=deliveries&delivery_id=<ID>&full=1` |
| Storybook | `http://localhost:4015/dev/storybook/flows/password_reset` plus the iframe links |

Theme: the "Appearance" radios. 375px: browser device toolbar (the demo binds loopback only).
[VERIFIED: sign-in and search URL patterns returned 200 on the running demo] The executor must walk
every URL after seeding, before handing over. Record comments in the standard phase UAT file or plan
summary as: number, URL, comment, outcome (fixed / deferred / declined with reason), commit.

### 4. After-mode capture and gate (success criterion 4, BRADM-07)

**On `main`**

| Piece | Path |
|---|---|
| Driver (`--mode after`) | `reference/demo_app/assets/catalog/capture-before-catalog.cjs` |
| Spec: 14 scenarios + 2 injected defects | `.../catalog/phase182-journey.spec.js` |
| Rubric (R-TIME-1, R-STATUS-1, R-VOICE-1, R-WORDS-1, R-HIER-1, R-TRUTH-1) | `.../catalog/phase182-rubric.md` |
| Gate | `mailglass_admin/test/support/review_gate.ex` |
| Required-lane validator | `mailglass_admin/test/mailglass_admin/after_catalog_manifest_test.exs` |
| Evidence root | `.planning/research/brand-v2-adoption/after-catalog/after-<sha7>-<UTCstamp>/` |
| Existing catalog | `after-1a0b741-20261116T004020Z`, carries a current `superseded.json` |

Served SHA is built in: the driver force-recreates the demo, records container PID and start time and
requires start later than both commit and script start (`capture-before-catalog.cjs:236-270`); the
spec matches served CSS and JS to disk and the git blob (`phase182-journey.spec.js:408-471`).

**Does it run as it stands?** The driver loads and its source-identity helper
(`scripts/check_phase174_evidence.cjs`) computes on this tree. Not executed, so selector health
against the post-#331 UI is unverified (the `data-testid`s and `data-time-zone` it relies on are still
in source). Blockers and traps:
1. Clean tree required (only `.planning/config.json` exempt). This checkout had 39 blocking paths.
   **Run from a clean clone.**
2. `COMPOSE = ["compose", "-f", "compose.demo.yml"]` (`:72`) uses project `mailglass-demo`, the
   owner's demo: it would be recreated, rebound to the clone and reset. **Set
   `COMPOSE_PROJECT_NAME` and both ports.** The variable overrides the file's top-level `name:`
   [CITED: docs.docker.com/compose/how-tos/project-name].
3. The driver's `up` passes no `--build` and waits at most 12 minutes (healthcheck 90 x 5 s). Pre-warm.
4. The clone needs `npm ci` in `reference/demo_app/assets` (Playwright 1.60.0).
5. `--only smoke` is invalid in after mode (spec `:384`). Smoke with explicit ids and `--no-promote`.

**Invocation**

```bash
git clone <repo> <repo>-185-capture && cd <repo>-185-capture && git checkout <phase-branch>   # final fix-pass commit
export ASDF_NODEJS_VERSION=22.23.3
npm --prefix reference/demo_app/assets ci --no-audit --no-fund
(cd reference/demo_app/assets && npx playwright install chromium)
export COMPOSE_PROJECT_NAME=mailglass-185-after MAILGLASS_DEMO_HTTP_PORT=4025 MAILGLASS_DEMO_DB_PORT=5425
docker compose -p mailglass-185-after -f compose.demo.yml up -d --build --wait demo
node reference/demo_app/assets/catalog/capture-before-catalog.cjs --mode after
# ...copy the promoted after-<sha7>-<stamp>/ into the working checkout...
docker compose -p mailglass-185-after -f compose.demo.yml down --volumes --remove-orphans
```
Always pass `-p` on `down --volumes`; without it the owner's volumes are deleted. Follow the simple
lifecycle in `AUTONOMOUS-PLAYBOOK.md` section 5 (baseline, task-named project, remove only own
resources and images).

**What the gate needs (assembled by hand; no committed tool does it)**
- `review/rubric.md` (copy of the rubric) and `review/review-manifest.json` with keys `schema
  catalog_id manifest_sha256 rng_seed rubric_sha256 scenarios calibration prior_iterations`
  [VERIFIED: `after_catalog_manifest_test.exs:66,88-96`; schema `mailglass.after_catalog.review.v1`].
- 14 scenarios, each judged by at least two distinct judges. Only two ids are paired with a
  before shot; their `a`/`b` orders must equal `ReviewGate.assign_orders(rng_seed, id)`.
- Calibration: at least 5 `before_as_after` (from the five ids at test `:130-136`), 2
  `injected_defect`, 1 `known_good`, neutral ids `calib-NN`. So **at least 44 judge runs**.
- Verdict JSON has a closed key set; every `evidence_quote` must be a literal substring of the aria
  file. Invalid output is discarded and rejudged, never edited.
- Inputs per judge: candidate PNG, optional before PNG, aria file, rubric, goal. Nothing else.
- Precedent: fresh `claude -p --safe-mode --tools Read` processes in an empty directory, harness kept
  in scratch space and not committed [CITED: `182-06-SUMMARY.md`]. Reuse the old review manifest as
  the template (goals, calibration sources). Keeping the helper uncommitted satisfies criterion 5.
- Then `mix test test/mailglass_admin/after_catalog_manifest_test.exs
  test/mailglass_admin/before_catalog_manifest_test.exs`.

**"Runs once".** Phase 182 needed three iterations (49 minutes, about 134 judge runs); two failed on
calibration or rubric problems or real wording defects. A recapture changes every screenshot, so all
items are rejudged. Write the stop rule into the plan: one run; on a red gate at most one more
fix-and-recapture, then give the owner a plain choice (METHODOLOGY's two-cycle cap is newer than
D-21's three).

**Order and PR.** Capture after the last `app.css` or `root.html.heex` change. If the fix pass changes
either, update `superseded.json` in **both** the before catalog and `after-1a0b741...` in the same
commit. The catalog must ship in the same PR as code: a `.planning`-only change skips the test lanes
(`ci.yml:47-51`). The test does not require the captured SHA to survive the squash merge.

### 5. Known defects and likely review comments (question 5)

| Item | Evidence | Recommendation |
|---|---|---|
| Stories render "undetermined" / "Unknown" | observed | Fix before review |
| Sidebar root reads "Primitives" | observed | Fix before review |
| Running demo stale and unseeded | observed | Runbook prepare step |
| Summary tiles lead with Delivered, not Needs attention | `182-UI-REVIEW.md`; `operator_live.ex:2797-2803` | Ask the owner |
| Subject/recipient block precedes the verdict at 375px (tension with D-15) | `182-UI-REVIEW.md`; `detail_header.ex:39-56` | Ask the owner; existing browser check only requires verdict top < 900 px (`spec:567`) |
| Missing subject and recipient heading reads "Message" | `182-UI-REVIEW.md` | Small; owner or fix pass |
| Selected row uses a one-sided left border (`border-l-4 border-primary`), a pattern sibling feedback disliked | `deliveries_list.ex:446-447` | Ask the owner |
| A zero summary card is tagged "Tracked" | `operator_live.ex:1043`, observed | Ask the owner |
| Plain mailer name "Password reset" comes from seeded `Module.function`; production stores the module only (`persistence.ex:15`: `mailable: inspect(rendered.mailable)`), so a real host sees "Account mailer". The demo mailer has no `password_reset` function. | source | Tell the owner in the runbook; no data change |
| Opened "Technical details" can close on a LiveView patch | todo `2026-10-25-details-open-reset...`; an older note also asked for it expanded on full detail, while D-15 keeps it collapsed | Log; owner may raise |
| `aria-selected` on the row open button | todo `2026-10-24-delivery-button-invalid-aria-selected` | Backlog |
| Quick view shows no cause or next step; Needs attention is not clickable | D-01, D-07 | Intended; say so |

Do not pre-fix taste items: the point of the phase is that the owner steers them.

## Standard Stack

| Library | Version | Use |
|---|---|---|
| `phoenix_storybook` (demo, `only: :dev`) | 1.2.0 (`reference/demo_app/mix.lock:34`) | Flow story |
| `@playwright/test` (admin) | 1.65.1 (`package-lock.json`) | Browser journey |
| `@playwright/test` (demo) | 1.60.0 | Capture spec |
| ExUnit, LiveViewTest, Floki | locked | Required proof |

**Installation:** none.

## Package Legitimacy Audit

No external packages are added by this phase, so there are no rows. The only download is the
Chromium build that the already pinned Playwright expects.

## Architecture Patterns

### Data flow

```
JourneySeed (demo)              seed_phase182_journey! (admin tests)       persona_spec fixtures (pure)
      |                                   |                                        |
      v                                   v                                        v
Operator.Deliveries projection ---> OperatorLive (search, summary, rows)      Flow story variations
                                      |-> QuickView                                 |
                                      |-> DetailHeader (Copy.delivery_verdict)      |  same production
                                      |-> Timeline -> SuppressionCard   <-----------+  components
      |                                   |                                        |
 owner review + after capture      Operator Browser Gate / LiveViewTest     required ExUnit render check
```

### Component responsibilities

| File | Change |
|---|---|
| `reference/persona_spec/quick_view_scenarios.ex` | add lifecycle keys to both delivery builders |
| `reference/persona_spec/password_reset_scenarios.ex` (new) | pure flow fixtures with a fixed `now` |
| `reference/demo_app/storybook/flows/password_reset.story.exs`, `flows/_flows.index.exs` (new) | Flow level |
| `reference/demo_app/storybook/primitives/_primitives.index.exs` (moved) | without `folder_open?` |
| `mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs` | verdict assertions |
| `endpoint_case.ex`, `e2e/operator.spec.js` | journey in the browser gate |

### Pattern: a Flow story that composes production components
About five variations, one per step or state, no state grid: list with search and summary
(`FiltersForm.search_field`, `Components.stat_card` fed by `OperatorLive.delivery_summary/1`,
`DeliveriesList.deliveries_list`), Quick view (failed), full detail for typo bounce, sent with no
report, and nil-reason bounce (`DetailHeader` **with** `timeline_events` and suppression assigns,
then `Operator.Timeline.timeline`, then `SuppressionCard`, in the order of `operator_live.ex:872-897`).
`DetailHeader`, `Timeline`, `SuppressionCard` and `DeliveriesList` accept `id_prefix` where ids could
repeat. Show the screen itself; skip explanatory authoring headers.

This repeats a few wrapper divs and no component or copy. Extracting a page function from
`OperatorLive` would be more faithful but moves strings across per-file copy baselines
(`copy_contract_test.exs:120-205`) and needs screen-registry entries
(`phase182_time_status_contract_test.exs`); not worth it unless drift shows up.

Fixture rows carry the whole projection
[VERIFIED: `lib/mailglass/operator/deliveries.ex:129-149`]:

DATA_CWJJNWZH_START
```
id tenant_id mailable stream recipient subject provider provider_message_id status
last_event_type delivery_confirmed bounced_at terminal delivered_at complained_at
suppressed_at last_event_at inserted_at
```
DATA_CWJJNWZH_END

### Anti-patterns
- Story fixtures with states the projector cannot produce, or retyped production copy.
- Source-string assertions on story files; assert rendered output instead.
- Asserting look or layout order in tests before the owner has seen the screen.

## Don't Hand-Roll

| Problem | Use instead |
|---|---|
| Verdict text in a story or spec helper | `Copy.delivery_verdict/2` via `DetailHeader` / `QuickView` |
| Browser theme switching | `e2e/support/theme.cjs` `setThemeCookie` (set after login) |
| Journey data | `JourneySeed` (demo), `seed_phase182_journey!` (admin) |
| Screenshots, served SHA, manifest | the existing capture driver |
| Verdict gating | `ReviewGate.gate/1` |

## Common Pitfalls

1. **Fixtures without `bounced_at`** give "undetermined". Detect with a rendered refute of `Copy.undetermined_sentence()`.
2. **Moving the index verbatim** turns the Demo Browser Evidence job red (Finding 1).
3. **Capture from this checkout** refuses; **default Compose project** clobbers the owner's demo.
4. **Reviewing a stale server.** Compare the served CSS md5 first.
5. **Restart without reseed** shows an empty search. IDs in an old runbook are dead.
6. **New `persona_spec` module** is compiled by the admin test build with the boundary compiler and warnings as errors: copy the `use Boundary, top_level?: true, check: [in: false, out: false]` guard (`quick_view_scenarios.ex:17-19`).
7. **Fix-pass copy or class changes** ripple: copy baselines, `phase182_*` contracts, e2e text pins, bundle rebuild, two `superseded.json` files.
8. **Changing story output** may surface new Storybook axe findings against `storybook-axe-approved.json` (unverified); check the demo job on the PR.
9. **Commit kinds.** `reference/`, `test/`, `e2e/` are excluded from release paths: use `chore(demo):` / `test(admin):`. Admin `lib`/`priv` fixes are `fix(admin):`; the squash PR title must reflect that (`release-please-config.json`). Release PR #325 and Dependabot PRs are open; no product PR is.
10. **Dirty planning tree.** Branch with the changes in place and commit by explicit path; `commit_docs` is false.

## Code Examples

Fixture fix (merge into both delivery maps):

```elixir
# The operator projection also returns these; without them the verdict is "undetermined".
defp lifecycle(last_event_type, at) do
  %{
    delivery_confirmed: last_event_type == :delivered,
    delivered_at: if(last_event_type == :delivered, do: at),
    bounced_at: if(last_event_type == :bounced, do: at),
    terminal: last_event_type in [:delivered, :bounced],
    complained_at: nil,
    suppressed_at: nil
  }
end
```

Required-lane check (extend `quick_view_projection_test.exs`): render every retained delivery and
flow variation with the production component, `refute html =~ Copy.undetermined_sentence()`, assert
`data-verdict-class`, and compare the flow's verdicts with those of `seed_phase182_journey!` rows.
Mutation check: drop `bounced_at` and watch it fail.

Browser journey (append to `operator.spec.js`; three cells, not a matrix; not run). Selector
sources: `components.ex:1704-1766`, `detail_header.ex:49`, `quick_view.ex:180`, `theme.cjs:11-37`,
`operator.spec.js:3-66` (`tenantId`, `deliveryRow`, login routes), `phase182_journey_test.exs:590,
725-727, 937-945` (`filters_search`, theme values, summary card).

DATA_8V00CNA5_START
```js
const { setThemeCookie } = require("./support/theme.cjs");

for (const [name, size, theme] of [
  ["light", { width: 1280, height: 900 }, "light"],
  ["dark", { width: 1280, height: 900 }, "dark"],
  ["375px", { width: 375, height: 812 }, "light"]
]) {
  test(`password reset never arrived: ${name}`, async ({ page }) => {
    await page.setViewportSize(size);
    expect((await page.request.get("/ops/browser-reset?scenario=phase182-journey")).ok()).toBeTruthy();
    await page.goto(`/ops/browser-login?tenant_id=${tenantId}&return_to=${encodeURIComponent(`/ops/mail?tenant_id=${tenantId}`)}`);
    await expect(page.getByRole("heading", { name: "Email health", exact: true })).toBeVisible();
    await setThemeCookie(page, theme);               // after login
    await page.emulateMedia({ colorScheme: theme });
    await page.goto(`/ops/mail?tenant_id=${tenantId}&view=deliveries`);
    await page.locator("[data-phx-main].phx-connected").waitFor();
    await expect(page.locator("html")).toHaveAttribute("data-theme", `mailglass-${theme}`);

    await page.locator("#filters_search").fill("pw-bounce@example.com");
    await page.waitForURL(url => url.searchParams.get("search") === "pw-bounce@example.com");
    await expect(page.getByTestId("operator-delivery-row").filter({ visible: true })).toHaveCount(1);
    await expect(page.locator("#delivery-summary-attention p.tabular-nums")).toHaveText("1");
    await deliveryRow(page, 0).click();
    await expect(page.getByTestId("delivery-verdict-line")).toContainText("Failed");
    await page.getByTestId("operator-quick-view-full").click();
    const verdict = page.locator("#delivery-detail-verdict");
    await expect(verdict).toContainText("The provider reported: invalid address.");
    await expect(verdict.getByRole("heading", { name: "Next step" })).toBeVisible();
    // Repeat for pw-sent-no-report@example.com: attention 0, "Sent is not delivered", "Next step".
    // After each screen: document.documentElement.scrollWidth <= window.innerWidth.
  });
}
```
DATA_8V00CNA5_END

## Recommended Plan Split (4 of 5)

Superseded by the plans on disk (three, 185-01 to 185-03). Rows 185-03 and 185-04 below are both in
plan 185-03, the Flow is completed in 185-02, and the branch is pushed only in 185-03.

| Plan | Content | Type |
|---|---|---|
| 185-01 | Fixture fix, Flow story, index move, ExUnit assertions, browser journey in the operator gate; branch and PR; check both advisory lanes | product + its tests |
| 185-02 | Fresh demo, seed, executor walks every URL, runbook, **blocking owner review**, comments recorded | human gate |
| 185-03 | One fix pass, tests, bundle and markers if needed; CI green | product |
| 185-04 | Clean-clone capture, review gate, catalog committed in the same PR, close BRADM-01 and BRADM-07; merge only with owner approval | evidence |

Keeping the browser journey inside 185-01 avoids two verification-only plans in a row.

## Assumptions Log

| # | Claim | Risk if wrong |
|---|-------|---------------|
| A1 | The prepare, seed and capture commands work as written today (read from source and 182-06; not executed) | Debug time in 185-02/03 |
| A2 | No local `PLAYWRIGHT_BROWSERS_PATH` override supplies chromium 1255 (default cache lacks it) | Harmless extra install |
| A3 | A cold build in a new Compose project may exceed the health wait | Pre-warm needs one rerun |
| A4 | Adding lifecycle keys adds no new Storybook axe violation | Demo job red; triage needed |
| A5 | The theme radios work on the direct iframe URL | Use the non-iframe story page |
| A6 | A 375x812 viewport journey passes without layout changes | Real finding for the owner |
| A7 | The capture spec's selectors still match the UI after #331 | Capture fails; fix the spec |

## Open Questions (RESOLVED)

1. **Where owner comments live.** Use the standard UAT file or the 185-02 summary; do not invent a format.
   **RESOLVED:** `185-UAT.md`, standard UAT frontmatter, with an `## Owner Comments` table. Written in
   plan 185-02; outcome and commit columns filled in plan 185-03. No new format.
2. **Hierarchy items from the UI review.** Recommendation: present them to the owner as questions after the first walk-through.
   **RESOLVED:** asked as questions Q1 to Q6 at the single owner review (plan 185-02, Task 3). The 375px
   position is not a question: plan 185-01 tests that the verdict's top is inside a 375x812 first viewport
   and, if it is red, fixes it there by spacing or size only. Q2 asks only which of verdict or subject and
   recipient leads. The default, applied in the plan 185-03 fix pass, is the D-15 order (verdict first);
   today's order stays only on the owner's explicit override.
3. **Red gate after the fix pass.** Recommendation: the one-retry stop rule in Finding 4.
   **RESOLVED:** at most two capture runs, the second only after one diagnosed fix. A second red stops
   capturing; the merge decision (plan 185-03, Task 3) then offers hold, or merging the product work with
   BRADM-07 left open.

## Environment Availability

| Dependency | Needed by | Available | Version / note | Fallback |
|---|---|---|---|---|
| Erlang / Elixir | all | yes | 27.3.4.13 / 1.18.4-otp-27; `.tool-versions` says `elixir 1.18.4`, which asdf reports as not installed, so export the variables | none needed |
| Node | Playwright | yes | 22.23.3 installed; shell default is 26.10.0 | export variable |
| PostgreSQL | admin tests | yes | `localhost:5432` accepting | CI |
| Docker Desktop | demo, capture | yes | running | none for capture |
| Chromium for admin Playwright | local browser run | **no** (rev 1255) | `npx playwright install chromium` | CI lane |
| Chromium for demo Playwright | capture | yes | rev 1223 | n/a |
| `claude` CLI | judges (precedent) | yes | 2.1.332; `--safe-mode`, `--tools` exist | fresh subagents |
| Ports 4101, 4025, 5425 | tests, capture | free at probe time | 4015 and 5415 held by the owner demo | choose others |

## Validation Architecture

### Test framework
| Property | Value |
|----------|-------|
| Framework | ExUnit (admin), Playwright 1.65.1 (admin e2e) |
| Config | `mailglass_admin/mix.exs`, `mailglass_admin/playwright.config.cjs` |
| Quick run | `cd mailglass_admin && mix test test/mailglass_admin/phase182_journey_test.exs test/mailglass_admin/quick_view_projection_test.exs` |
| Full suite | `cd mailglass_admin && mix verify.support_contract.admin` |

### Requirements to tests
| Req / SC | Behaviour | Type | Command or lane | Exists? |
|---|---|---|---|---|
| BRADM-01 | search, summary, verdict, next step | ExUnit, required | quick run | yes |
| BRADM-01 / SC2 | real browser, light, dark, 375px | Playwright, **advisory** | `npx playwright test e2e/operator.spec.js -g "password reset"` | add |
| SC1 | flow renders production components; ordinary, failure, unknown; no undetermined | ExUnit, required | `quick_view_projection_test.exs` | extend |
| SC1 | story pages load, picker works | Playwright, advisory (optional) | add one test to `delivery-investigation.spec.js` | optional |
| SC3 | owner review | manual by design | runbook | n/a |
| BRADM-07 / SC4 | calibrated two-judge gate, served SHA | ExUnit, required, over captured files | after and before catalog tests | yes |
| SC5 | nothing new as a script, route or format | review of diff | n/a | n/a |

### Sampling rate
- Per task commit: format check, `assets.build --check`, quick run.
- Per plan: full admin lane; in 185-01 also the scoped browser tests.
- Phase gate: PR CI green **and** Operator Browser Gate and Demo Browser Evidence read explicitly.

### Wave 0 gaps
- [ ] `phase182-journey` clause in `mailglass_admin/test/support/endpoint_case.ex`
- [ ] browser tests in `mailglass_admin/e2e/operator.spec.js`
- [ ] flow and fixture assertions in `quick_view_projection_test.exs`

## Security Domain

| ASVS category | Applies | Control |
|---|---|---|
| V2 Authentication | no change | demo login is a demo adapter, not adopter policy |
| V3 Session | no change | host session |
| V4 Access control | yes | tenant-scoped reads in `Operator.Deliveries`; do not bypass in fix pass |
| V5 Input validation | yes | search is escaped (`escape_like`); HEEx escaping; no raw HTML |
| V6 Cryptography | no | n/a |

| Threat | STRIDE | Mitigation |
|---|---|---|
| Real PII in stories, fixtures or screenshots | Information disclosure | reserved domains only (`example.com`, `.example`); driver and test reject others |
| Destructive reset reachable | Tampering | test-only clause in test support; demo reset stays token and project gated, loopback bound |
| Storybook shipped to adopters | Disclosure | stays under `reference/`, dependency `only: :dev` |
| Reset token in evidence | Disclosure | required test rejects it |

## Project Constraints (from CLAUDE.md)

- Zero human UAT beyond owner-only items (D-52); machine-observable checks are run by Claude. Runbooks use full URLs. The phase's owner review is design steering and is explicitly in scope.
- Voice: clear, exact, calm; domain words Delivery, Event, Mailable (screen copy follows Phase 182 words).
- No PII in telemetry; open/click tracking never enabled on auth mail; `dispatch` is not `delivered`.
- Do not match errors by message string; do not UPDATE or DELETE events.
- Never change `mailglass_admin/priv/static/` without committing the rebuilt bundle; no Node requirement for adopters.
- Conventional Commits, squash merge, branch first on `main`; no publish without the `hex-publish` approval.
- Do not edit `.planning/STATE.md` or `.planning/release-target.json` by hand.
- No `.claude/skills` or `.agents/skills` directory exists; the knowledge graph is disabled.

## Sources

**Primary (HIGH):** repository files cited inline; installed `deps/phoenix_storybook` and `deps/phoenix`
source; rendered HTML from the running demo; CI run 45719145904.
**Secondary (MEDIUM):** `182-06-SUMMARY.md`, `182-UI-REVIEW.md` (source-only audit),
`docs.docker.com/compose/how-tos/project-name`.

## Metadata

**Confidence:** stack HIGH (locked versions); Storybook and journey findings HIGH; capture invocation
MEDIUM (not executed).
**Valid until:** about 7 days, or the next change to the files cited.
