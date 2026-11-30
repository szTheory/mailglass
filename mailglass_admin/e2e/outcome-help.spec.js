const { test, expect } = require("@playwright/test");
const { openInTheme } = require("./support/theme.cjs");

// The Outcome cell of an Activity row is one help trigger. It has to show on hover,
// keyboard focus and touch, leave on Escape, stay whole inside the viewport and outside
// the table's scroll clipping, and leave row selection as it was, including a mouse
// click on the cell itself.

const tenantId = "browser-tenant";
const recipient = "pw-bounce@example.com";
const explanation =
  "Failed: it bounced. The provider reported it couldn't deliver this email. " +
  "Select the row to see what was recorded and what to do next.";

async function openActivity(page, { search = recipient, theme } = {}) {
  const reset = await page.request.get("/ops/browser-reset?scenario=phase182-journey");
  expect(reset.ok()).toBeTruthy();
  const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${tenantId}`);
  await page.goto(`/ops/browser-login?tenant_id=${tenantId}&return_to=${returnTo}`);
  await expect(page.getByRole("heading", { name: "Email health", exact: true })).toBeVisible();

  const query = search ? `&search=${encodeURIComponent(search)}` : "";
  const url = `/ops/mail?tenant_id=${tenantId}&view=deliveries${query}`;
  if (theme) await openInTheme(page, url, { cookie: theme, os: theme });
  else await page.goto(url);
  await expect(page.getByTestId("operator-deliveries-list-card")).toBeVisible();
  await expect(page.locator("[data-phx-main].phx-connected")).toHaveCount(1);
}

function outcome(page) {
  const cell = page.getByTestId("operator-delivery-outcome").filter({ visible: true }).first();
  return { trigger: cell.getByRole("button"), tooltip: cell.locator('[role="tooltip"]') };
}

// Shown means painted: every corner of the panel is the panel itself, so no scroll
// container clips it and nothing lies over it, and it sits wholly inside the viewport.
async function expectWhollyShown(tooltip) {
  await expect(tooltip).toHaveCSS("visibility", "visible");
  await expect(tooltip).toHaveCSS("opacity", "1");
  await expect.poll(() => tooltip.evaluate(element => {
    const panel = element.getBoundingClientRect();
    const corners = [
      [panel.left + 4, panel.top + 4],
      [panel.right - 4, panel.top + 4],
      [panel.left + 4, panel.bottom - 4],
      [panel.right - 4, panel.bottom - 4]
    ];
    return {
      painted: corners.every(([x, y]) => document.elementFromPoint(x, y) === element),
      inside: panel.left >= 11 && panel.top >= 11 &&
        panel.right <= document.documentElement.clientWidth - 11 &&
        panel.bottom <= window.innerHeight - 11
    };
  })).toEqual({ painted: true, inside: true });
}

for (const width of [1440, 375]) {
  for (const theme of ["light", "dark"]) {
    test(`outcome help: hover, keyboard and Escape at ${width}px in ${theme}`, async ({ page }) => {
      await page.setViewportSize({ width, height: 900 });
      await openActivity(page, { theme });
      const { trigger, tooltip } = outcome(page);

      await expect(tooltip).toHaveCSS("visibility", "hidden");
      await expect(trigger).toHaveAccessibleName("Failed. Latest: Bounced");
      await expect(trigger).toHaveAccessibleDescription(explanation);

      await trigger.hover();
      await expect(tooltip).toHaveText(explanation);
      await expectWhollyShown(tooltip);
      await page.keyboard.press("Escape");
      await expect(tooltip).toHaveCSS("visibility", "hidden");

      // Reach it from the row's own open control, which comes just before it.
      await page.mouse.move(0, 0);
      await page.getByTestId("operator-delivery-row").filter({ visible: true }).first()
        .evaluate(row => (row.matches("button") ? row : row.querySelector("button")).focus());
      await page.keyboard.press("Tab");
      await expect(trigger).toBeFocused();
      await expectWhollyShown(tooltip);
      await page.keyboard.press("Escape");
      await expect(tooltip).toHaveCSS("visibility", "hidden");

      // The keyboard's own activation keys toggle the help and never open the record.
      await page.keyboard.press("Enter");
      await expect(trigger).toHaveAttribute("aria-expanded", "true");
      await expectWhollyShown(tooltip);
      await expect(page.getByTestId("operator-quick-view")).toHaveCount(0);
    });
  }

  test(`outcome help: touch at ${width}px`, async ({ browser, baseURL }) => {
    const context = await browser.newContext({
      baseURL, viewport: { width, height: 900 }, hasTouch: true, isMobile: true
    });
    const page = await context.newPage();
    await openActivity(page);
    const { trigger, tooltip } = outcome(page);

    await trigger.tap();
    await expect(trigger).toHaveAttribute("aria-expanded", "true");
    await expectWhollyShown(tooltip);
    await expect(page.getByTestId("operator-quick-view")).toHaveCount(0);

    await page.getByRole("heading", { name: "Activity", exact: true, level: 1 }).tap();
    await expect(trigger).toHaveAttribute("aria-expanded", "false");
    await expect(tooltip).toHaveCSS("visibility", "hidden");
    await context.close();
  });
}

test("outcome help leaves row selection alone in the table", async ({ page }) => {
  await page.setViewportSize({ width: 1440, height: 900 });
  await openActivity(page);
  await expect(page.getByTestId("operator-deliveries-table")).toBeVisible();
  await expect(page.locator("button button, button a, a button, a a")).toHaveCount(0);

  const row = page.getByTestId("operator-delivery-row").filter({ visible: true }).first();
  const quickView = page.getByTestId("operator-quick-view");

  // The open control, a part of the row that holds no control, and the outcome itself:
  // a mouse reads the help on hover, so its click opens the row.
  for (const target of [
    row.getByRole("button", { name: /^Open delivery for / }),
    row.locator("td").nth(2),
    outcome(page).trigger
  ]) {
    await target.click();
    await expect(quickView).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(quickView).toHaveCount(0);
  }
});

// At these widths the middle of a row falls on the outcome cell.
for (const width of [1100, 1200]) {
  test(`a click in the middle of a row opens it at ${width}px`, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 });
    await openActivity(page);
    await page.getByTestId("operator-delivery-row").filter({ visible: true }).first().click();
    await expect(page.getByTestId("operator-quick-view")).toBeVisible();
  });
}

test("outcome help leaves row selection alone in the cards", async ({ page }) => {
  await page.setViewportSize({ width: 375, height: 900 });
  await openActivity(page);
  await expect(page.getByTestId("operator-deliveries-cards")).toBeVisible();
  await expect(page.locator("button button, button a, a button, a a")).toHaveCount(0);

  await outcome(page).trigger.click();
  await expect(page.getByTestId("operator-quick-view")).toHaveCount(0);
  await page.getByTestId("operator-delivery-row").filter({ visible: true }).first().click();
  await expect(page.getByTestId("operator-quick-view")).toBeVisible();
});

test("outcome help is not clipped by the scrolling table", async ({ page }) => {
  // A short viewport makes the table region scroll, so the last row sits at its edge.
  await page.setViewportSize({ width: 1440, height: 420 });
  await openActivity(page, { search: null });
  const table = page.getByTestId("operator-deliveries-table");
  await expect.poll(() => table.evaluate(el => el.scrollHeight - el.clientHeight)).toBeGreaterThan(0);

  const cell = table.getByTestId("operator-delivery-outcome").last();
  await cell.getByRole("button").hover();
  await expectWhollyShown(cell.locator('[role="tooltip"]'));
});

for (const width of [1440, 375]) {
  test(`the attention help shows on hover at ${width}px`, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 });
    await openActivity(page);
    const help = page.locator("#delivery-summary-attention .mg-field-help");
    await help.getByRole("button").hover();
    await expectWhollyShown(help.locator('[role="tooltip"]'));
  });
}
