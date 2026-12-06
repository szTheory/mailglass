const { test, expect } = require("@playwright/test");
const fs = require("node:fs");
const path = require("node:path");

const SCENARIO_MANIFEST = path.resolve(__dirname, "../../../persona_spec/quick_view_scenarios.json");
const RETAINED_IDS = [
  "delivery-investigation-northstar-normal",
  "delivery-investigation-fjordline-long-unicode",
  "delivery-investigation-suppression-stale",
  "delivery-investigation-suppression-unavailable",
  "delivery-investigation-unknown-expiry",
  "delivery-investigation-replay-ambiguous",
  "delivery-investigation-replay-unavailable",
  "delivery-investigation-replay-denied",
  "delivery-investigation-replay-failed"
];

async function loginTo(page, target) {
  await page.goto(`/demo/login?return_to=${encodeURIComponent(target)}`);
  await page.locator("[data-phx-main].phx-connected").waitFor();
}

test("Phase 175 retained Delivery scenario inventory and production composition", async ({ page }) => {
  const manifest = JSON.parse(fs.readFileSync(SCENARIO_MANIFEST, "utf8"));
  const scenarios = manifest.scenarios.filter(scenario =>
    scenario.id.startsWith("delivery-investigation-")
  );
  expect(scenarios.map(scenario => scenario.id).sort()).toEqual([...RETAINED_IDS].sort());
  expect(new Set(scenarios.map(scenario => scenario.id)).size).toBe(9);

  for (const scenario of scenarios) {
    expect(scenario.story_path).toBe("/dev/storybook/areas/delivery_investigation");
    expect(scenario.variation_id).toBeTruthy();
    expect(scenario.role_job).toBeTruthy();
    expect(scenario.source.length).toBeGreaterThan(0);
    expect(scenario.state).toBeTruthy();
    expect(scenario.reason).toBeTruthy();
    expect(scenario.owning_requirements.length).toBeGreaterThan(0);
    expect(scenario.proof_boundary).toMatch(/story-render/);
  }

  const selectedAxeCases = manifest.axe_selection
    .filter(entry => entry.scenario_id.startsWith("delivery-investigation-") && entry.selected)
    .reduce((count, entry) => count + entry.themes.length, 0);
  expect(selectedAxeCases).toBe(8);

  const response = await page.goto("/dev/storybook/areas/delivery_investigation");
  expect(response?.status(), "retained Delivery investigation story loads").toBe(200);

  for (const scenario of scenarios.filter(entry => entry.rendered)) {
    const frame = page.frameLocator(`iframe[id*="${scenario.variation_id}"]`);
    const story = frame.getByTestId("delivery-investigation-story");
    await expect(story, `${scenario.id} current-source story variation is present`).toHaveAttribute(
      "data-scenario-id",
      scenario.id
    );
    await expect(story.getByTestId("operator-detail-header")).toBeVisible();
    await expect(story.getByTestId("operator-suppression-card")).toBeVisible();
    await expect(story.getByTestId("operator-replay-action")).toBeVisible();
  }

  const normal = page.frameLocator('iframe[id*="northstar_complete"]');
  await expect(normal.getByTestId("operator-replay-modal")).toBeVisible();
  await expect(normal.getByTestId("operator-replay-reviewed-target")).toContainText(
    "01a17d39-d300-725e-8c84-d8dbc7425477"
  );

  const long = page.frameLocator('iframe[id*="fjordline_long_unicode"]');
  await expect(long.getByTestId("operator-detail-header")).toContainText(
    "TransactionalEmailWithVeryLongModuleName"
  );
  await expect(long.getByTestId("operator-replay-reviewed-target")).toContainText(
    "01a17764-7250-7f0f-9b23-c6f5da2cec25"
  );

  const stale = page.frameLocator('iframe[id*="suppression_stale"]');
  await expect(stale.getByTestId("operator-suppression-card")).toContainText("Stale");
  await expect(stale.getByTestId("operator-suppression-unavailable")).toContainText(
    "last retrieved record and may be out of date"
  );
  await expect(stale.getByRole("button", { name: "Retry suppression read" })).toBeVisible();

  const unavailable = page.frameLocator('iframe[id*="suppression_unavailable"]');
  await expect(unavailable.getByTestId("operator-suppression-card")).toContainText("Unavailable");
  await expect(unavailable.getByTestId("operator-suppression-card")).not.toContainText(
    "Address or domain"
  );

  const unknownExpiry = page.frameLocator('iframe[id*="unknown_expiry"]');
  await expect(unknownExpiry.getByTestId("operator-suppression-card")).toContainText(
    "Expiry date not recorded"
  );
  await expect(unknownExpiry.getByTestId("operator-suppression-card")).toContainText(
    "mailglass does not allow removal"
  );
  await expect(unknownExpiry.getByTestId("operator-suppression-card")).not.toContainText(
    "Never expires"
  );

  const ambiguous = page.frameLocator('iframe[id*="replay_ambiguous"]');
  await expect(ambiguous.getByTestId("operator-replay-modal")).toContainText(
    "No request is selected for you"
  );
  await expect(ambiguous.locator("#operator-replay-targets").getByRole("radio")).toHaveCount(2);
  await expect(ambiguous.getByTestId("operator-replay-confirm")).toHaveCount(0);

  const replayUnavailable = page.frameLocator('iframe[id*="replay_unavailable"]');
  await expect(replayUnavailable.getByTestId("operator-replay-modal")).toContainText(
    "Historical rows without exact webhook linkage cannot be replayed safely."
  );
  await expect(replayUnavailable.getByTestId("operator-replay-confirm")).toHaveCount(0);

  const denied = page.frameLocator('iframe[id*="replay_denied"]');
  await expect(denied.getByTestId("operator-replay-feedback")).toContainText(
    "Ask an Account administrator to review access."
  );
  await expect(denied.getByTestId("operator-replay-confirm")).toBeDisabled();
  await expect(denied.getByTestId("operator-replay-review-again")).toBeVisible();

  const failed = page.frameLocator('iframe[id*="replay_failed"]');
  await expect(failed.getByTestId("operator-replay-feedback")).toContainText(
    "Review current eligibility before trying again."
  );
  await expect(failed.getByTestId("operator-replay-confirm")).toBeDisabled();
  await expect(failed.getByTestId("operator-replay-review-again")).toBeVisible();
});

test("Phase 175 connected Delivery empty states use exact headings, guidance, and actions", async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 900 });

  const helios = "/ops/mail?tenant_id=helios-void&view=deliveries&window_hours=168";
  await loginTo(page, helios);
  await expect(page.getByRole("heading", { name: "No activity in this time window", exact: true }))
    .toBeVisible();
  await expect(page.getByText(
    "No emails have been recorded for this Account during the selected time window.",
    { exact: true }
  )).toBeVisible();
  await expect(page.getByTestId("operator-delivery-row")).toHaveCount(0);
  await expect(page.getByRole("button", { name: "Clear filters", exact: true })).toHaveCount(0);

  const filtered = "/ops/mail?tenant_id=northstar&view=deliveries&search=phase175-no-match&window_hours=168";
  await page.goto(`/demo/login?return_to=${encodeURIComponent(filtered)}`);
  await page.locator("[data-phx-main].phx-connected").waitFor();
  await expect(page.getByRole("heading", { name: "No activity matches the current filters", exact: true })).toBeVisible();
  await expect(page.getByText("Change or clear a filter to see more.", { exact: true }))
    .toBeVisible();
  await expect(page.getByTestId("operator-empty-reset")).toBeVisible();

  const requestedPage = "/ops/mail?tenant_id=fjordline-aps&view=deliveries&page=2&window_hours=168";
  await page.goto(`/demo/login?return_to=${encodeURIComponent(requestedPage)}`);
  await page.locator("[data-phx-main].phx-connected").waitFor();
  await expect(page.getByRole("heading", { name: "No activity on this page", exact: true }))
    .toBeVisible();
  await expect(page.getByText("Move to an available page to inspect the current results.", { exact: true }))
    .toBeVisible();
  const previousPage = page.getByTestId("operator-pagination").getByTestId("operator-pagination-prev");
  await expect(previousPage).toHaveAttribute("href", /tenant_id=fjordline-aps/);
  await expect(previousPage).not.toHaveAttribute("href", /page=2/);
  await expect(page.getByText("Requested page 2 is beyond the last available page (1).", { exact: true }))
    .toBeVisible();
  await expect(page.getByTestId("operator-empty-reset")).toHaveCount(0);
});

test("password reset flow stories load at their direct links", async ({ page }) => {
  const variationIds = [
    "search_results",
    "quick_view_failed",
    "detail_typo_bounce",
    "detail_sent_no_report",
    "detail_nil_reason_bounce"
  ];

  for (const id of variationIds) {
    const response = await page.goto(`/dev/storybook/iframe/flows/password_reset?variation_id=${id}`);
    expect(response?.status(), `${id} loads at its direct link`).toBe(200);
    await page.locator("[data-phx-main].phx-connected").waitFor();

    const flow = page.getByTestId("password-reset-flow");
    await expect(flow).toHaveAttribute("data-variation", id);
    if (id !== "search_results") {
      await expect(flow.locator("[data-verdict-class]").first()).toBeVisible();
    }
    if (id === "quick_view_failed") {
      const peek = flow.getByTestId("delivery-verdict-line");
      await expect(peek).toContainText("The provider reported: invalid address.");
      await expect(peek.getByRole("heading", { name: "Next step" })).toBeVisible();
    }
  }

  await page.goto("/dev/storybook");
  // The Storybook shell's LiveView root has no box of its own, so assert the class, not visibility.
  await expect(page.locator("[data-phx-main]")).toHaveClass(/phx-connected/);
  const sidebar = page.locator("#psb-sidebar");
  await expect(sidebar.getByText("Primitives", { exact: true })).toHaveCount(1);
  await expect(sidebar.getByText("Flows", { exact: true })).toHaveCount(1);

  // The Storybook header picker themes the flow; the flow has no picker of its own.
  await page.emulateMedia({ colorScheme: "light" });
  await page.goto("/dev/storybook/flows/password_reset");
  await expect(page.locator("[data-phx-main]")).toHaveClass(/phx-connected/);
  // password_reset is a :component story, so Storybook renders each preview as a srcdoc iframe
  // whose id ends in the colour mode, and the shell REPLACES that iframe whenever the mode
  // changes (dead render -> "-light", then "-light" -> "-dark" about 300 ms after a header
  // choice). Address the settled, mode-suffixed frame: a looser selector matches the outgoing
  // frame, and a control driven there is lost when the frame is swapped.
  const settledPreview = mode => {
    const frame = page.frameLocator(`iframe[id$="detail_typo_bounce-${mode}"]`);
    return { frame, wrapper: frame.locator('[data-theme-owner="password-reset-story"]') };
  };
  await expect(page.locator('iframe[id$="detail_typo_bounce-light"]')).toHaveCount(1);
  let { frame: preview, wrapper } = settledPreview("light");
  await expect(wrapper).toHaveAttribute("data-theme", "mailglass-light");
  await expect(preview.locator('input[name$="-review-theme"]')).toHaveCount(0);
  await page.locator("button:has(#psb-colormode-dropdown)").click();
  await page.locator("#psb-colormode-dropdown").getByText("Dark", { exact: true }).click();
  await expect(page.locator('iframe[id$="detail_typo_bounce-dark"]')).toHaveCount(1);
  ({ frame: preview, wrapper } = settledPreview("dark"));
  await expect(wrapper).toHaveAttribute("data-theme", "mailglass-dark");

  // Every state says what it shows, directly under its heading.
  await expect(page.locator(".psb-variation-block .psb-doc")).toHaveCount(variationIds.length);

  // The flow shows the whole screen: its navigation, and its own Appearance control.
  await expect(preview.getByTestId("operator-shell")).toBeVisible();
  await expect(preview.getByRole("link", { name: "Activity" }).first()).toBeVisible();
  const appearance = preview.getByRole("group", { name: "Appearance" });
  await expect(appearance.getByRole("radio", { name: "Dark" })).toBeChecked();
  await appearance.getByRole("radio", { name: "Light" }).click();
  await expect(wrapper).toHaveAttribute("data-theme", "mailglass-light");
});
