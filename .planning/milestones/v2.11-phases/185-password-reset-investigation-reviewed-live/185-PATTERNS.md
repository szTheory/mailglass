# Phase 185: Password-reset investigation, reviewed live - Pattern Map

**Mapped:** 2026-11-25
**Files analyzed:** 14 rows (8 certain code files, 1 optional spec, 5 conditional or evidence rows)
**Analogs found:** 14 / 14 (one uncommitted helper has no analog, see "No Analog Found")

All paths are relative to the repository root. Every analog named here was checked as git-tracked or
comes from a `git ls-files` listing. Line numbers are from the working tree on 2026-11-25 (product
source clean against `224903c0`). Nothing was built, tested or started during mapping.

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `reference/persona_spec/quick_view_scenarios.ex` (modify) | utility (fixtures) | transform | itself, plus `lib/mailglass/operator/deliveries.ex:129-149` | exact |
| `reference/persona_spec/password_reset_scenarios.ex` (new) | utility (fixtures) | transform | `reference/persona_spec/quick_view_scenarios.ex` | exact |
| `reference/demo_app/storybook/flows/password_reset.story.exs` (new) | component (story) | transform (static render) | `reference/demo_app/storybook/delivery_investigation.story.exs` | role-match (first multi-step flow) |
| `reference/demo_app/storybook/flows/_flows.index.exs` (new) | config | transform | `reference/demo_app/storybook/_primitives.index.exs` | exact |
| `reference/demo_app/storybook/primitives/_primitives.index.exs` (moved) | config | transform | `reference/demo_app/storybook/_primitives.index.exs` | exact |
| `mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs` (modify) | test | transform + CRUD read | itself (`:23-73`, `:509-551`) and `phase182_journey_test.exs` | exact |
| `mailglass_admin/test/support/endpoint_case.ex` (modify) | route (test only) | request-response | same file, `:153-229` | exact |
| `mailglass_admin/e2e/operator.spec.js` (modify) | test (browser) | request-response | same file, `:9-66`, `:229-297`; `e2e/support/theme.cjs` | exact |
| `reference/demo_app/assets/e2e/delivery-investigation.spec.js` (optional) | test (browser) | request-response | same file, `:51-61` | exact |
| Phase dir owner runbook and comment record (new, `.planning`) | config (doc) | request-response | `.planning/research/brand-v2-adoption/SOCIAL-UPLOAD-CHECKLIST.md`; `.planning/phases/183-docs-packaging-and-launch-prep/183-UAT.md` | role-match |
| Fix pass: admin `lib/` and `assets/css/app.css` (depends on owner comments) | component | request-response | the named component itself (see below) | exact |
| `mailglass_admin/priv/static/app.css` (rebuilt only if classes change) | config (bundle) | batch | `mix mailglass_admin.assets.build` | exact |
| `superseded.json` in both catalogs (only if bundle or root layout changes) | config | file-I/O | the two existing markers | exact |
| `.planning/research/brand-v2-adoption/after-catalog/after-<sha7>-<stamp>/` (generated, plus `review/`) | test evidence | batch / file-I/O | `.../after-catalog/after-1a0b741-20261116T004020Z/` | exact |

## Pattern Assignments

### `reference/persona_spec/quick_view_scenarios.ex` (fixtures, transform)

**Change:** add the lifecycle keys to the maps built at `:50-61` (`delivery/1`) and `:490-504`
(`investigation_delivery/2`). The JSON manifest is not edited.

**Builder that lacks the keys** (`:490-504`):

```elixir
  defp investigation_delivery(delivery, tenant_id) do
    %{
      id: delivery["id"],
      tenant_id: tenant_id,
      recipient: delivery["recipient"],
      subject: delivery["subject"],
      status: status_atom(delivery["status"]),
      last_event_type: event_atom(delivery["last_event_type"]),
      last_event_at: optional_datetime(delivery["last_event_at"]),
      provider: delivery["provider"],
      provider_message_id: delivery["provider_message_id"],
      mailable: delivery["mailable"],
      stream: stream_atom(delivery["stream"])
    }
  end
```

**Shape to match** (production projection, `lib/mailglass/operator/deliveries.ex:129-149`):

```elixir
      status: delivery.status,
      last_event_type: delivery.last_event_type,
      delivery_confirmed: not is_nil(delivery.delivered_at),
      bounced_at: delivery.bounced_at,
      terminal: delivery.terminal,
      delivered_at: delivery.delivered_at,
      complained_at: delivery.complained_at,
      suppressed_at: delivery.suppressed_at,
      last_event_at: delivery.last_event_at,
      inserted_at: delivery.inserted_at
```

**Why it matters** (`mailglass_admin/lib/mailglass_admin/copy.ex:321-332`): a row without the
`:bounced_at` key gets class `:undetermined`. The helper snippet is in `185-RESEARCH.md`
"Code Examples". Today's atom converters are closed (`:630-634`: `sent`, `failed`, `delivered`,
`bounced`); keep that closed style, never `String.to_atom/1`.

---

### `reference/persona_spec/password_reset_scenarios.ex` (new; fixtures, transform)

**Analog:** `reference/persona_spec/quick_view_scenarios.ex`

**Module header, required** (`:14-19`). This directory is compiled into the admin test build with
the boundary compiler and warnings as errors (`mailglass_admin/mix.exs:86-87`) and into every demo
build (`reference/demo_app/mix.exs:31-34`), so no new compile path is needed:

```elixir
  # The admin test build compiles this shared fixture source with the boundary
  # compiler enabled. Classify it as test support there, while keeping the demo
  # build independent of the boundary compiler.
  if Code.ensure_loaded?(Boundary) do
    use Boundary, top_level?: true, check: [in: false, out: false]
  end
```

**Public builder style** (`:105-116`): guard on an atom id, raise `ArgumentError` on unknown ids,
return a plain assigns map. Account labels come from `MailglassDemo.Personas.account_labels()`
(`:62`); list and detail paths follow `:612-617`:

```elixir
  defp delivery_list_path(tenant_id) do
    "/ops/mail?tenant_id=#{URI.encode_www_form(tenant_id)}&view=deliveries&window_hours=168"
  end
```

**Histories to mirror** (do not invent states). Admin test seed,
`mailglass_admin/test/support/operator_fixtures.ex:255-263`:

```elixir
    bounce =
      journey_delivery!(:bounce, 6, %{
        last_event_type: :bounced,
        bounced_at: hours_ago(6),
        terminal: true
      })

    insert_event!(bounce, %{type: :sent, occurred_at: hours_ago(7)})
    insert_event!(bounce, %{type: :bounced, occurred_at: hours_ago(6), reject_reason: :invalid})
```

`sent_no_report` is `:246-253` (status `:sent`, one `:sent` event, no lifecycle timestamps);
`nil_reason_bounce` is `:282-295` (`reject_reason: nil`). The demo equivalents are
`reference/demo_app/lib/mailglass_demo/journey_seed.ex:80-111`.

**Two fixture sets differ; pick one deliberately:**

| | Admin test seed | Demo seed |
|---|---|---|
| Typo bounce recipient | `pw-bounce@example.com` | `pw-typo-bounce@northstar.example` |
| Tenant | `browser-tenant` | `northstar` |
| Mailable | `MailglassAdmin.Fixtures.AccountMailer` (only `sent_no_report` adds `.password_reset`) | `MailglassDemoWeb.Mailers.AccountMailer.password_reset` |

**Event row shape** for the timeline and verdict
(`lib/mailglass/operator/timeline.ex:27-37`): `id tenant_id delivery_id type occurred_at
reject_reason metadata normalized_payload inserted_at`.

**Summary input shape** (`lib/mailglass/operator/deliveries.ex:70-92`): `page_meta.outcome_groups`
entries carry `status last_event_type delivery_confirmed bounced_at terminal complained_at
suppressed_at count`. The four lifecycle flags there are `true | nil`, never `false`:

```elixir
        # `true | nil`, never `false`: consumers read any non-nil value as a
        # recorded fact, so these lifecycle flags must stay absent when unset.
        bounced_at: fragment("CASE WHEN ? IS NOT NULL THEN true END", delivery.bounced_at),
```

---

### `reference/demo_app/storybook/flows/password_reset.story.exs` (new; story, static render)

**Analog:** `reference/demo_app/storybook/delivery_investigation.story.exs` (do not edit it).

**Module head** (`:1-12`; the new module name follows the folder, e.g.
`Storybook.Flows.PasswordReset`):

```elixir
defmodule Storybook.DeliveryInvestigation do
  @moduledoc false
  use PhoenixStorybook.Story, :component
  use Phoenix.Component

  alias MailglassAdmin.Operator.DetailHeader
  alias MailglassAdmin.Operator.ReplayAction
  alias MailglassAdmin.Operator.ReplayModal
  alias MailglassAdmin.Operator.SuppressionCard
  alias MailglassDemo.QuickViewScenarios

  def container, do: :iframe
```

**Theme wrapper** (`:14-31`): copy it, keeping
`data-theme-owner="delivery-investigation-story"`, the radio name
`delivery-investigation-review-theme`, the fieldset and `<.psb-variation/>`. The adapter knows only
two owners (`reference/demo_app/dev/mailglass_demo_web/storybook.ex:44-71`); a new owner changes the
pinned JS hash.

**Quick view offsets:** the flow needs both style sets. The investigation story offsets only the
scrim and the replay dialog (`:17-21`). The detail panel offset is in
`reference/demo_app/storybook/quick_views/delivery.story.exs:13-20`; re-scope these selectors to the
reused owner:

```html
<style>
  [data-theme-owner="quick-view-story"] .mg-detail-panel {
    inset-block-start: 96px;
    height: calc(100% - 96px);
    max-height: calc(100% - 96px);
  }
  [data-theme-owner="quick-view-story"] .mg-overlay-scrim { top: 96px; }
</style>
```

**Variations and render function** (`:33-47`, `:85`; id list shortened here):

```elixir
  def variations do
    for id <- [:northstar_complete, :fjordline_long_unicode] do
      %Variation{id: id, attributes: QuickViewScenarios.delivery_investigation(id)}
    end
  end

  def render_case(assigns) do
    ~H"""
    ...
    """
  end

  def function, do: &__MODULE__.render_case/1
```

No existing composed story renders different screens per variation; one `render_case/1` clause per
step is the natural extension (not an existing pattern).

**Production composition to repeat, from `mailglass_admin/lib/mailglass_admin/operator_live.ex`**

Page container (`mailglass_admin/lib/mailglass_admin/admin_shell.ex:71-72`, with `max-w-7xl` passed
by `operator/shell.ex:199`):

```heex
<main class="min-w-0 px-md py-lg md:px-lg md:py-xl">
  <div class={["mx-auto min-w-0", @main_max_width_class]}>
```

Do not copy `max-w-6xl` (investigation story `:55`) or `max-w-3xl` (preview authoring story): neither
was found in the committed `app.css`, so they have no effect. `max-w-7xl` is present.

Search form (`:941-952`; the form struct is built with `to_form(params, as: :filters)`, `:131`):

```heex
<.form for={@filter_form} id="operator-filters" phx-change="validate_filters" ... class="grid gap-md">
  <FiltersForm.search_field
    form={@filter_form}
    committed_search={@filter_params["search"] || ""}
  />
```

Summary (`:1019-1056`), fed by `MailglassAdmin.OperatorLive.delivery_summary/1`
(`:2774-2808`, `@doc false` but public):

```heex
<div class="mg-delivery-summary-counts">
  <Components.stat_card
    :for={{key, label, count, help} <- cards}
    id={"delivery-summary-#{key}"}
    label={label}
    value={count}
    severity={if key == :attention and count > 0, do: :warning, else: :neutral}
    severity_label={
      if key == :attention and count > 0, do: "Needs attention", else: "Tracked"
    }
    compact
  >
    <:label_help>
      <Components.field_help id={"delivery-summary-#{key}-help"} label={label} text={help} />
    </:label_help>
  </Components.stat_card>
</div>
```

`delivery_summary/1` can return `{:undetermined, sentence}` instead of a list; with correct fixtures
it must not.

List (`:1064-1081`; attributes at `operator/deliveries_list.ex:29-51`): pass `deliveries`,
`page_meta`, `account_labels`, `show_account?={false}`.

Full detail, in this order (`:872-897`):

```heex
<div id={"delivery-detail-#{@selected_delivery.id}"} data-region class="motion-reveal space-y-4">
  <DetailHeader.detail_header
    delivery={@selected_delivery}
    account_labels={@account_labels}
    timeline_events={@timeline_events}
    timeline_state={@timeline_state}
    suppression_state={@suppression_state}
    suppression_read_state={@suppression_read_state}
  />
  <OperatorTimeline.timeline
    timeline_events={@timeline_events}
    highlight_event_id={@support_state.event_id}
    read_state={@timeline_state}
    selected_event={@selected_timeline_event}
  />
  <SuppressionCard.suppression_card
    suppression_state={@suppression_state}
    read_state={@suppression_read_state}
  />
```

The existing investigation story passes no `timeline_*` or suppression assigns to `DetailHeader`.
The flow must pass them, or the verdict has no cause (`operator/detail_header.ex:19-22` defaults
`timeline_events` to `[]`).

Quick view: `Operator.QuickView.quick_view/1`, attributes `operator/quick_view.ex:27-38`; for a
static story pass `keyboard?: false` (as `quick_view_scenarios.ex:68`). It uses fixed DOM ids, so
render at most one per variation iframe.

Skip the authoring header block (`delivery_investigation.story.exs:57-62`): research asks for the
screen itself.

---

### `flows/_flows.index.exs` (new) and `primitives/_primitives.index.exs` (moved)

**Analog:** `reference/demo_app/storybook/_primitives.index.exs:1-8` (whole file):

```elixir
defmodule Storybook.Primitives do
  @moduledoc false
  use PhoenixStorybook.Index

  def folder_name, do: "Primitives"
  def folder_open?, do: true
  def folder_index, do: 1
end
```

- Moved file: same module name, delete the `folder_open?` line (default is `false`). Delete the root
  file. Keeping `true` breaks the click at `reference/demo_app/assets/e2e/quick-views.spec.js:74-76`:

```js
  const primitivesFolder = page.locator('#psb-sidebar div[phx-value-path="/dev/storybook/primitives"]');
  await primitivesFolder.click();
  await expect(primitivesFolder).toHaveAttribute("phx-click", "close-folder");
```

- Flows file: `defmodule Storybook.Flows`, `folder_name` "Flows"; `folder_open?` and `folder_index`
  are free choices (no spec found that clicks that folder).
- `git grep` found no tracked reference to the old root index path outside `.planning`.

---

### `mailglass_admin/test/mailglass_admin/quick_view_projection_test.exs` (test)

**Analog:** the same file. Header and aliases are `:1-21`
(`use MailglassAdmin.LiveViewCase, async: false`,
`alias MailglassDemo.QuickViewScenarios`).

**Pure fixture versus persisted projection** (`:29-64`, elided):

```elixir
      OperatorFixtures.seed_persona_cohort!()
      Tenancy.put_current(tenant_id)

      page =
        Deliveries.list_recent_deliveries_page(
          %{tenant_id: tenant_id, window_hours: 168},
          per_page: 20
        )

      assert [persisted] = page.entries
      pure = QuickViewScenarios.delivery_investigation(scenario_id)
      ...
      persisted_html =
        render_component(&DetailHeader.detail_header/1, Map.put(pure, :delivery, persisted))

      pure_html = render_component(&DetailHeader.detail_header/1, pure)
```

For the flow, seed with `OperatorFixtures.seed_phase182_journey!()` (returns
`%{tenant_id:, ids: %{case => id}}`, nine rows, `per_page: 20` covers them). Read events with
`Mailglass.Operator.Timeline.list_delivery_events(%{tenant_id:, delivery_id:}, limit: 101)`
(as `operator_live.ex:1511-1518`).

**Table-driven render check** (`:531-550`, elided):

```elixir
    for {id, needles, absent} <- table do
      ...
      html =
        render_component(&HealthOverview.overview/1, Map.take(scenario, @health_overview_keys))

      assert html =~ ~s(data-testid="operator-health-layout"), "#{id} layout"

      for needle <- needles,
          do: assert(html =~ needle, "#{id}: should contain #{inspect(needle)}")

      for needle <- absent,
          do: refute(html =~ needle, "#{id}: must not contain #{inspect(needle)}")
    end
```

**Composing several components in a test** (`:956-982`, `account_scope_html/1`):
`assigns = %{s: s}` then `rendered_to_string(~H"""...""")`.

**Verdict assertions** (`mailglass_admin/test/mailglass_admin/phase182_journey_test.exs:861-872`):

```elixir
  defp verdict_cause(html) do
    [cause] =
      html |> Floki.parse_document!() |> Floki.find("[data-testid=delivery-verdict-cause]")

    cause |> Floki.text() |> String.trim()
  end

  # Visible text of the verdict block, whitespace collapsed.
  defp verdict_text(html) do
    [verdict] = html |> Floki.parse_document!() |> Floki.find("#delivery-detail-verdict")
    verdict |> Floki.text(sep: " ") |> String.replace(~r/\s+/, " ")
  end
```

Use `MailglassAdmin.Copy.undetermined_sentence()` for the refute. Verdict nodes:
`[data-testid=delivery-verdict]` (full and undetermined) and `[data-testid=delivery-verdict-line]`
(Quick view), both with `data-verdict-class` (`components.ex:1692-1731`).

**Anti-pattern in this file:** `:625-697` assert story *source strings*. Research says assert
rendered output; do not extend that style.

---

### `mailglass_admin/test/support/endpoint_case.ex` (test-only route)

**Analog:** the same `reset/2` function, `:153-229`. Add one clause next to `:213-217`; the route
(`:83`) is unchanged:

```elixir
        "phase177-health-all" ->
          {:ok, OperatorFixtures.seed_phase177_health_all!()}

        _ ->
          :unknown
```

New clause: `"phase182-journey" -> {:ok, OperatorFixtures.seed_phase182_journey!()}`. The existing
`{:ok, payload}` branch (`:221-224`) resets the auth log and returns JSON.

---

### `mailglass_admin/e2e/operator.spec.js` (browser test)

**Analog:** the same file for login and helpers; `e2e/support/theme.cjs` for theme.

**Reuse the helpers at the top of the file** (`:9-25`): `deliveryRow(page, index)` (visible row only)
and `openDeliveryFull(page, row)` (row click, Quick view, "Open full detail", `full=1`).

**Scenario reset and login** (`:233-237`):

```js
      const reset = await page.request.get("/ops/browser-reset?scenario=phase169-replay-one");
      expect(reset.ok()).toBeTruthy();
      const scenario = await reset.json();
      const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${scenario.tenant_id}`);
      await page.goto(`/ops/browser-login?tenant_id=${scenario.tenant_id}&return_to=${returnTo}`);
```

**Theme: use the existing `openInTheme`** (`e2e/support/theme.cjs:44-51`). It does the media
emulation, cookie, goto and connected wait in the right order, so the manual sequence in the research
sketch is not needed:

```js
async function openInTheme(page, url, { cookie = null, os = "light", waitForLiveView = true } = {}) {
  await page.emulateMedia({ colorScheme: os });
  await setThemeCookie(page, cookie);
  await page.goto(url);
  if (waitForLiveView) {
    await page.locator("[data-phx-main].phx-connected").waitFor({ state: "visible" });
  }
}
```

Import as `e2e/theme-ownership.spec.js:2` does:
`const { openInTheme } = require("./support/theme.cjs");`. Call it after login
(`openInTheme(page, url, { cookie: theme, os: theme })`).

**Horizontal overflow assertion** (`e2e/inbound-layout.spec.js:149`):

```js
expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
```

Add tests inside or beside `test.describe("operator browser gate", ...)` (`:68-734`). Titles must
contain "password reset" for the `-g` command in research. Selectors and the three-cell sketch are in
`185-RESEARCH.md` "Code Examples". Recipients here are the admin set (`pw-bounce@example.com`,
`pw-sent-no-report@example.com`), not the demo set.

---

### `reference/demo_app/assets/e2e/delivery-investigation.spec.js` (optional)

**Pattern** (`:51-61`, elided):

```js
  const response = await page.goto("/dev/storybook/delivery_investigation");
  expect(response?.status(), "retained Delivery investigation story loads").toBe(200);

  for (const scenario of scenarios.filter(entry => entry.rendered)) {
    const frame = page.frameLocator(`iframe[id*="${scenario.variation_id}"]`);
    const story = frame.getByTestId("delivery-investigation-story");
    await expect(story, ...).toHaveAttribute("data-scenario-id", scenario.id);
    await expect(story.getByTestId("operator-detail-header")).toBeVisible();
```

`scripts/check_phase175_evidence.cjs:68-73,218-237,614` selects Demo cases by exact title without
`exactReport`, so an extra passing test is tolerated (read in source, not run). Do not rename the two
existing titles.

---

### Owner runbook and comment record (`.planning`, plan 185-02)

**Runbook shape:** `.planning/research/brand-v2-adoption/SOCIAL-UPLOAD-CHECKLIST.md` (numbered steps,
full URLs, expected result, and a statement of what was not done). **Record:** the standard UAT
frontmatter as in `183-UAT.md` (`status`, `phase`, `source`, `started`, `updated`, then `## Tests`
and `## Summary`). Fields per comment (research Finding 3): number, URL, comment, outcome
(fixed / deferred / declined with reason), commit. URLs, seed commands and the CSS md5 check are in
research Finding 3. `commit_docs` is `false` in `.planning/config.json`.

---

### Fix pass (plan 185-03; files depend on the owner)

Edit only what a comment names, plus the D-15 order default (verdict above the identity block unless
the owner keeps subject first). Likely locations, all in `mailglass_admin/lib/mailglass_admin/`:

| Topic | Location | Current code |
|---|---|---|
| Summary tile order | `operator_live.ex:2800-2807` | `Delivered`, `Needs attention`, `Awaiting confirmation` |
| Zero card tag | `operator_live.ex:1041-1044` | `else: "Tracked"` |
| Identity block before verdict | `operator/detail_header.ex:39-56` | `message_identity` then `delivery_verdict` |
| Selected row border | `operator/deliveries_list.ex:446-450` | `"border-l-4 border-primary ..."` / `border-transparent` |
| Verdict wording | `copy.ex` only (D-01) | one computation point |

**Ripples to check in the same commit**

- Per-file copy baselines: `mailglass_admin/test/mailglass_admin/copy_contract_test.exs:120-146`
  (moving or adding literals changes a reviewed count).
- Contracts: `mailglass_admin/test/mailglass_admin/phase182_{journey,words_contract,time_status_contract,cause_contract,status_marks,review_words}_test.exs`.
- Hook changes only: `reference/demo_app/dev/mailglass_demo_web/storybook.ex:127` and `:138` pin the
  review JS md5, which includes the admin hooks; compile raises until both are updated.
- Class changes: `mix mailglass_admin.assets.build`, commit `priv/static/app.css`, then both markers.
- Core and admin UI never share a commit (D-25).

---

### `superseded.json` (only if `app.css` or the root layout changes)

**Analog:** `.planning/research/brand-v2-adoption/after-catalog/after-1a0b741-20261116T004020Z/superseded.json`
(`reason` shortened here):

```json
{
  "schema": "mailglass.after_catalog.superseded.v1",
  "catalog_id": "after-1a0b741-20261116T004020Z",
  "superseded_by": {
    "bundle_sha256": "6021738074f81d9dd634e4d9b8928796fac90c26f8e36a371d91c985f00b84c9",
    "root_layout_git_blob_sha": "c89fca348193f24ea614f0d48e8ff29187d7b519"
  },
  "superseded_in": "v2.11: enforce the secondary text role for input placeholders",
  "reason": "The Admin CSS bundle changed after this capture and review. ..."
}
```

The before catalog marker
(`.planning/research/brand-v2-adoption/before-catalog/before-9eb9dee-20261115T022124Z/superseded.json`)
uses schema `mailglass.before_catalog.superseded.v1`. Values must equal the checkout's current bytes
(`mailglass_admin/test/support/catalog_validators.ex:160-205`); the keys are closed (`:20-21`). A
catalog that matches the current bytes must have **no** marker (`:221-224`), so the new after catalog
gets none.

---

### New after catalog and review (plan 185-03; there is no plan 185-04)

No source code is written. Run the existing driver
(`reference/demo_app/assets/catalog/capture-before-catalog.cjs --mode after`) from a clean clone,
with its own Compose project and ports (research Finding 4; the driver's `COMPOSE` at `:72` otherwise
uses the owner's `mailglass-demo` project).

**Review file shape:** copy from
`.planning/research/brand-v2-adoption/after-catalog/after-1a0b741-20261116T004020Z/review/review-manifest.json`.
One scenario entry (hashes and second judge omitted; each scenario needs at least two judges):

```json
{
 "scenario_id": "deliveries__northstar__reset-search__375__light",
 "after_png": "deliveries__northstar__reset-search__375__light.png",
 "after_png_sha256": "...",
 "aria": "aria/deliveries__northstar__reset-search__375__light.yml",
 "aria_sha256": "...",
 "before_png": null,
 "before_png_sha256": null,
 "goal": "On a phone, a support person searches the Activity list ...",
 "verdicts": [
  {"judge": "a", "file": "review/verdicts/<scenario>.a.json", "sha256": "...",
   "order": "after_only",
   "inputs": ["<after png>", "<aria>", "review/rubric.md", "goal"]}
 ]
}
```

Rules live in `mailglass_admin/test/mailglass_admin/after_catalog_manifest_test.exs:80-143` (closed
key sets, scenario ids, calibration sources) and `mailglass_admin/test/support/review_gate.ex:76-80`
(`assign_orders/2`), `:91` (`validate_verdict/2`), `:208` (`gate/1`). The catalog ships in the same PR
as code.

## Shared Patterns

### Stories call production components
**Source:** `reference/demo_app/storybook/delivery_investigation.story.exs:64-80`
**Apply to:** the flow story and its tests. No retyped verdict or status copy; verdict text comes from
`Copy.delivery_verdict/2` through `DetailHeader` and `QuickView`.

### Story styling is limited to the committed bundle
**Source:** `reference/demo_app/dev/mailglass_demo_web/storybook.ex:11-22`;
`mailglass_admin/assets/css/app.css` (`@source` covers `assets/css` and `lib/` only)
**Apply to:** the flow story. Use classes production already uses, or inline styles.

### Closed conversion tables and fail-loud lookups
**Source:** `reference/persona_spec/quick_view_scenarios.ex:115-116`, `:578-580`, `:630-634`
**Apply to:** both fixture modules.

```elixir
    if is_nil(scenario),
      do: raise(ArgumentError, "unknown retained Delivery investigation scenario #{variation_id}")
```

### Reserved domains only
**Source:** `reference/demo_app/lib/mailglass_demo/journey_seed.ex:33`;
`mailglass_admin/test/support/operator_fixtures.ex:1093-1111`
**Apply to:** fixtures, stories, specs, runbook, catalog (`example.com`, `.example`).

### Authentication and tenancy in tests
**Source:** `phase182_journey_test.exs:948-957` (`operator_conn/1`, LiveView);
`/ops/browser-login` (`endpoint_case.ex:283-301`, browser); `Tenancy.put_current/1` before core reads
(`quick_view_projection_test.exs:30`). Production reads stay tenant-scoped
(`lib/mailglass/operator/deliveries.ex:119-127`).

### Commit kinds
**Source:** `release-please-config.json`. `reference/` and `test/` are excluded from the core release
path; admin `e2e`, `test` and `playwright.config.cjs` are excluded from the admin path. Use
`chore(demo):` / `test(admin):`; admin `lib` or `priv` fixes are `fix(admin):`.

### Verification commands
**Source:** `mailglass_admin/mix.exs:216-219` (`verify.support_contract.admin` = bundle check plus the
whole admin test directory). New ExUnit assertions are gated with no lane change. The browser tests
run only in the advisory Operator Browser Gate (`.github/workflows/ci.yml:967-1055`,
`npm run test:operator-browser`).

## No Analog Found

| File | Role | Data Flow | Reason |
|---|---|---|---|
| Review judge harness (scratch space only) | utility | batch | Never committed by design; `182-06-SUMMARY.md:143` describes it. Keep it uncommitted (success criterion 5). |

Partial gap: no existing story shows a multi-step flow (the composed stories each have one
`render_case/1` layout), and no `flows/` or `screens/` folder exists yet.

## Metadata

**Analog search scope:** `reference/persona_spec`, `reference/demo_app/{storybook,dev,lib,assets}`,
`mailglass_admin/{lib,test,e2e,assets,priv/static}`, `lib/mailglass/operator`, `scripts` (evidence
source lists), brand-v2 catalog directories. Phase 184 files were not used as patterns.
**Files scanned:** about 40 read or searched
**Pattern extraction date:** 2026-11-25
**Note on digest-bound sources:** `scripts/check_phase174_evidence.cjs:102-104` and
`check_phase175_evidence.cjs:34-36` list `quick_view_scenarios.ex` (and, for 175, the investigation
story) as selected sources. The digest is computed from the tree at run time
(`check_phase175_evidence.cjs:174-193`; read in source, not run), so editing the fixture module should
not require updating a committed hash.
