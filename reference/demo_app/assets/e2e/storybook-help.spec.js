const { test, expect } = require("@playwright/test");

// A help tooltip shows only once the page script has positioned it. A Storybook preview
// has no admin bundle, so this proves the preview loads that script.

const FLOW = "/dev/storybook/iframe/flows/password_reset?variation_id=search_results";

for (const width of [1280, 375]) {
  test(`a help tooltip shows on hover in a Storybook preview at ${width}px`, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 });
    await page.goto(FLOW);

    for (const scope of [
      "#delivery-summary-attention",
      '[data-testid="operator-delivery-outcome"]'
    ]) {
      const help = page.locator(`${scope} .mg-field-help`).filter({ visible: true }).first();
      const trigger = help.getByRole("button");
      const tooltip = help.locator('[role="tooltip"]');

      await page.mouse.move(0, 0);
      await expect(tooltip, `${scope} starts hidden`).toHaveCSS("visibility", "hidden");
      await trigger.hover();
      await expect(tooltip, `${scope} shows`).toHaveCSS("visibility", "visible");
      await expect(tooltip).toHaveCSS("opacity", "1");
      await expect(tooltip).toHaveAttribute("data-placement", /^(top|bottom)$/);
      await expect.poll(() => tooltip.evaluate(element => {
        const panel = element.getBoundingClientRect();
        return panel.left >= 11 && panel.right <= document.documentElement.clientWidth - 11 &&
          panel.top >= 11 && panel.bottom <= window.innerHeight - 11 &&
          document.elementFromPoint(panel.left + 12, panel.top + 12) === element;
      }), `${scope} is whole`).toBe(true);
      await page.keyboard.press("Escape");
      await expect(tooltip, `${scope} leaves on Escape`).toHaveCSS("visibility", "hidden");
    }
  });
}
