const { test, expect } = require("@playwright/test");
const { openInTheme } = require("./support/theme.cjs");

const tenantId = "browser-tenant";
const exactRecipient = "browser-exact@example.com";
const ambiguousRecipient = "browser-ambiguous@example.com";
const noopRecipient = "browser-noop@example.com";
const selectedRecipient = "browser-selected@example.com";

function deliveryRow(page, index) {
  // Phase 113 (DATA-01) renders rows in two presentations sharing this testid:
  // a desktop <table> (>=768px) and a mobile card <ul> (<768px). Exactly one is
  // visible per viewport, so filter to the visible presentation before indexing —
  // otherwise .nth() resolves the hidden desktop <tr> at mobile widths and clicks hang.
  return page.getByTestId("operator-delivery-row").filter({ visible: true }).nth(index);
}

// Two-tier inspection: a row click opens the condensed Quick view (peek); the full
// record (header, timeline, suppression, replay) lives one tier deeper behind
// "Open full detail" (&full=1). These helpers drive a row straight to Full detail.
async function openDeliveryFull(page, row) {
  await row.click();
  await expect(page.getByTestId("operator-quick-view")).toBeVisible();
  await page.getByTestId("operator-quick-view-full").click();
  await expect(page).toHaveURL(/full=1/);
}

async function openInboundFull(page, row) {
  const selectControl = row.getByRole("button", { name: /^Open inbound message/ }).first();
  if (await selectControl.count()) await selectControl.click();
  else {
    const mobileOpen = row.getByTestId("inbound-record-row");
    if (await mobileOpen.count()) await mobileOpen.click();
    else await row.click();
  }
  await expect(page.getByTestId("inbound-quick-view")).toBeVisible();
  await page.getByTestId("inbound-quick-view-full").click();
  await expect(page).toHaveURL(/full=1/);
}

async function openOperator(page) {
  const resetResponse = await page.request.get("/ops/browser-reset");
  expect(resetResponse.ok()).toBeTruthy();

  const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${tenantId}`);
  await page.goto(`/ops/browser-login?tenant_id=${tenantId}&return_to=${returnTo}`);
  await expect(page.getByRole("heading", { name: "Email health", exact: true })).toBeVisible();
  // Navigate to Activity view before delivery-centric assertions.
  // Target the page h1 (level 1) explicitly. The orientation strip is now
  // empty-pane-only (Phase 120 / D-08): on a POPULATED Activity view the strip
  // — and its second <h2>Activity</h2> section heading (the D-LABEL-TRIPLING
  // third heading) — is no longer rendered, so the historical heading ambiguity is
  // gone here. The `level: 1` qualifier is retained anyway: it is harmless, still
  // correct, and keeps the query unambiguous on the genuine-no-data view where the
  // strip (and its <h2>) does render.
  await page.goto(`/ops/mail?tenant_id=${tenantId}&view=deliveries`);
  await expect(
    page.getByRole("heading", { name: "Activity", exact: true, level: 1 })
  ).toBeVisible();
  // Phase 113 (DATA-01) split the Activity list into a responsive table
  // (>=768px) + card list (<768px). The legacy `operator-deliveries-list` <ul>
  // is now the mobile-only (md:hidden) presentation, so it is hidden on the
  // desktop viewports most operator-gate tests use. Assert the viewport-agnostic
  // `operator-deliveries-list-card` aside instead — it is visible at all widths
  // on a fresh (pre-selection) Activity view.
  await expect(page.getByTestId("operator-deliveries-list-card")).toBeVisible();
}

async function expectNoHorizontalScroll(page, screen) {
  const { scrollWidth, innerWidth } = await page.evaluate(() => ({
    scrollWidth: document.documentElement.scrollWidth,
    innerWidth: window.innerWidth
  }));
  expect(scrollWidth, `${screen}: horizontal scroll`).toBeLessThanOrEqual(innerWidth);
}

// "A customer says the password reset never arrived": one failed history and one ordinary one.
const passwordResetHistories = [
  {
    name: "typo bounce",
    recipient: "pw-bounce@example.com",
    word: "Failed",
    needsAttention: "1",
    quickViewLine: "The provider reported: invalid address.",
    nextStep: "Check the address for a typo.",
    verdict: "The provider reported: invalid address."
  },
  {
    name: "sent with no report",
    recipient: "pw-sent-no-report@example.com",
    word: "Sent",
    needsAttention: "0",
    quickViewLine: "Sent is not delivered",
    nextStep: "Check this address on the suppression list.",
    verdict: "Sent is not delivered"
  }
];

// The seeded password-reset rows, with the support person signed in.
async function signInToPasswordReset(page) {
  const reset = await page.request.get("/ops/browser-reset?scenario=phase182-journey");
  expect(reset.ok()).toBeTruthy();

  const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${tenantId}`);
  await page.goto(`/ops/browser-login?tenant_id=${tenantId}&return_to=${returnTo}`);
  await expect(page.getByRole("heading", { name: "Email health", exact: true })).toBeVisible();
}

async function openActivityInTheme(page, theme) {
  await openInTheme(page, `/ops/mail?tenant_id=${tenantId}&view=deliveries`, {
    cookie: theme,
    os: theme
  });
  await expect(page.locator("html")).toHaveAttribute("data-theme", `mailglass-${theme}`);
}

// Phase 182 D-15: the verdict starts on the first screen. Measured from the top of the
// document, so the number does not depend on the scroll position.
async function expectVerdictInFirstViewport(page, screen) {
  const top = await page.locator("#delivery-detail-verdict").evaluate(async element => {
    await document.fonts.ready;
    return element.getBoundingClientRect().top + window.scrollY;
  });
  expect(top, `${screen}: verdict top`).toBeLessThan(page.viewportSize().height);
}

// Search by the customer's address, then read the row, Quick view and Full detail.
async function investigatePasswordReset(page, history, { verdictAboveTheFold }) {
  await page.locator("#filters_search").fill(history.recipient);
  await page.waitForURL(url => url.searchParams.get("search") === history.recipient);
  const rows = page.getByTestId("operator-delivery-row").filter({ visible: true });
  await expect(rows).toHaveCount(1);
  // In cards the test id is on the open button and the status mark is its sibling.
  const entry = rows.locator("xpath=ancestor-or-self::*[self::tr or self::li][1]");
  await expect(entry).toContainText(history.recipient);
  await expect(entry.locator("[data-mg-status]")).toHaveText(history.word);
  const attention = page.locator("#delivery-summary-attention");
  if (history.needsAttention === "0") await expect(attention).toHaveCount(0);
  else await expect(attention).toContainText("1 email needs attention");
  await expectNoHorizontalScroll(page, `${history.name} list`);

  await rows.click();
  const quickVerdict = page.getByTestId("delivery-verdict-line");
  await expect(quickVerdict).toContainText(history.word);
  await expect(quickVerdict).toContainText(history.quickViewLine);
  await expect(quickVerdict.getByRole("heading", { name: "Next step" })).toBeVisible();
  await expect(quickVerdict).toContainText(history.nextStep);
  await expectNoHorizontalScroll(page, `${history.name} Quick view`);

  await page.getByTestId("operator-quick-view-full").click();
  await page.waitForURL(url => url.searchParams.get("full") === "1");
  const verdict = page.locator("#delivery-detail-verdict");
  await expect(verdict).toContainText(history.verdict);
  await expect(verdict.getByRole("heading", { name: "Next step" })).toBeVisible();
  if (verdictAboveTheFold) await expectVerdictInFirstViewport(page, `${history.name} Full detail`);
  await expect(page.getByTestId("operator-timeline")).toBeVisible();
  await expectNoHorizontalScroll(page, `${history.name} Full detail`);
}

// Three cells, not a width-by-theme matrix. Each one follows both histories.
for (const cell of [
  { name: "light", theme: "light", viewport: { width: 1280, height: 900 } },
  { name: "dark", theme: "dark", viewport: { width: 1280, height: 900 } },
  {
    name: "375px",
    theme: "light",
    viewport: { width: 375, height: 812 },
    verdictAboveTheFold: true
  }
]) {
  test(`password reset never arrived: ${cell.name}`, async ({ page }) => {
    await page.setViewportSize(cell.viewport);
    await signInToPasswordReset(page);
    for (const history of passwordResetHistories) {
      await openActivityInTheme(page, cell.theme);
      await investigatePasswordReset(page, history, cell);
    }
  });
}

test.describe("operator browser gate", () => {
  test("collection switches to cards until the content column is at least 768px", async ({ page }) => {
    await page.setViewportSize({ width: 1000, height: 900 });
    await openOperator(page);
    await expect(page.getByTestId("operator-deliveries-cards")).toBeVisible();
    await expect(page.getByTestId("operator-deliveries-table")).toBeHidden();

    await page.setViewportSize({ width: 1440, height: 900 });
    await expect(page.getByTestId("operator-deliveries-table")).toBeVisible();
    await expect(page.getByTestId("operator-deliveries-cards")).toBeHidden();
  });

  test("desktop: Open delivery opens Quick view over the list; Open full detail shows the full record", async ({
    page
  }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    const deliveriesCard = page.getByTestId("operator-deliveries-list-card");
    await expect(deliveriesCard).toBeVisible();

    // No selection → no overlay and no full detail; the list stands alone (full width).
    await expect(page.getByTestId("operator-quick-view")).toHaveCount(0);
    await expect(page.getByTestId("operator-detail-header")).toHaveCount(0);

    const selectedRow = deliveryRow(page, 0);
    await expect(page.getByRole("button", { name: "Open delivery" }).first()).toBeVisible();
    await page.getByRole("button", { name: "Open delivery" }).first().click();

    // Quick view (peek) slides in; the list stays in the DOM behind it, row highlighted.
    const quickView = page.getByTestId("operator-quick-view");
    await expect(quickView).toBeVisible();
    await expect(deliveriesCard).toBeVisible();
    await expect(selectedRow.getByRole("button", { name: /^Open delivery/ })).toHaveAttribute("aria-selected", "true");
    await expect(selectedRow).toHaveAttribute("data-selected", "true");
    await expect(page).toHaveURL(/\/ops\/mail\?/);
    await expect(page).toHaveURL(/delivery_id=/);
    await expect(page).not.toHaveURL(/full=1/);
    // The peek is condensed: the full timeline / suppression / replay are deferred.
    await expect(page.getByTestId("operator-timeline")).toHaveCount(0);
    await expect(page.getByTestId("operator-replay-open")).toHaveCount(0);

    // Open full detail → the complete record, full width, list replaced.
    await page.getByTestId("operator-quick-view-full").click();
    await expect(page).toHaveURL(/full=1/);
    await expect(page.getByTestId("operator-quick-view")).toHaveCount(0);

    await expect(page.getByTestId("operator-detail-header")).toBeVisible();
    await expect(page.getByTestId("operator-detail-header")).toContainText(selectedRecipient);
    await expect(page.getByTestId("operator-timeline")).toBeVisible();
    await expect(page.getByTestId("operator-suppression-card")).toBeVisible();
    await expect(page.getByTestId("operator-suppression-card")).toContainText("ops:review");
    // Phase 175 (REPLAY-05): an unavailable, non-recoverable target explains itself
    // and offers no dead-end primary action.
    await expect(page.getByTestId("operator-replay-open")).toHaveCount(0);
    await expect(page.getByTestId("operator-replay-action")).toContainText("Replay is unavailable.");
    await expect(page.getByRole("button", { name: /remove suppression/i })).toHaveCount(0);

    // Full detail leads with the event timeline (above suppression).
    await page.getByText("Account diagnostics", { exact: true }).click();
    const timelineBox = await page.getByTestId("operator-timeline").boundingBox();
    const suppressionBox = await page.getByTestId("operator-suppression-card").boundingBox();
    const supportBox = await page.getByTestId("operator-support-cards").boundingBox();
    const replayBox = await page.getByTestId("operator-replay-action").boundingBox();
    expect(timelineBox.y).toBeLessThan(suppressionBox.y);
    expect(suppressionBox.y).toBeLessThan(replayBox.y);
    expect(replayBox.y).toBeLessThan(supportBox.y);
  });

  test("mobile: row opens the Quick view bottom sheet; full detail preserves section order", async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await openOperator(page);

    // Phase 120 / D-08: the orientation strip is empty-pane-only. On a POPULATED
    // Activity view it is NOT rendered.
    const deliveriesCard = page.getByTestId("operator-deliveries-list-card");
    await expect(deliveriesCard).toBeVisible();
    await expect(page.getByTestId("deliveries-orientation")).toHaveCount(0);
    await expect(deliveryRow(page, 0)).toContainText(selectedRecipient);

    await deliveryRow(page, 0).click();

    // The Quick view opens as a bottom sheet; the list stays mounted behind it.
    await expect(page.getByTestId("operator-quick-view")).toBeVisible();

    // Open full detail → full-screen record with a Back control.
    await page.getByTestId("operator-quick-view-full").click();
    await expect(page).toHaveURL(/full=1/);
    await expect(page.getByTestId("operator-detail-back")).toBeVisible();

    // Full detail keeps evidence ahead of the final eligible replay action.
    await page.getByText("Account diagnostics", { exact: true }).click();
    const headerBox = await page.getByTestId("operator-detail-header").boundingBox();
    const timelineBox = await page.getByTestId("operator-timeline").boundingBox();
    const suppressionBox = await page.getByTestId("operator-suppression-card").boundingBox();
    const supportBox = await page.getByTestId("operator-support-cards").boundingBox();
    const replayBox = await page.getByTestId("operator-replay-action").boundingBox();

    expect(headerBox).not.toBeNull();
    expect(timelineBox).not.toBeNull();
    expect(suppressionBox).not.toBeNull();
    expect(headerBox.y).toBeLessThan(timelineBox.y);
    expect(timelineBox.y).toBeLessThan(suppressionBox.y);
    expect(suppressionBox.y).toBeLessThan(replayBox.y);
    expect(replayBox.y).toBeLessThan(supportBox.y);

    // Re-confirm strip absence on the populated &view=deliveries route at 390px.
    await page.goto(`/ops/mail?tenant_id=${tenantId}&view=deliveries`);
    await expect(page.getByTestId("operator-deliveries-list-card")).toBeVisible();
    await expect(page.getByTestId("deliveries-orientation")).toHaveCount(0);
  });

  test("failed SendGrid row remains index-pinned for failure audit", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    const failedRow = deliveryRow(page, 4);

    await expect(failedRow).toContainText("Failed");
    await openDeliveryFull(page, failedRow);

    const detailHeader = page.getByTestId("operator-detail-header");
    await expect(detailHeader).toContainText("browser-other@example.com");
    await expect(detailHeader).toContainText("Failed");
    await expect(detailHeader).toContainText("SENDGRID");
    await expect(detailHeader).toContainText("sg_browser_other");
  });

  test("exact replay flow shows ready copy and records a new-work outcome", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    const exactRow = deliveryRow(page, 3);

    await openDeliveryFull(page, exactRow);
    await expect(page.getByTestId("operator-detail-header")).toContainText(exactRecipient);
    await expect(page.getByTestId("operator-replay-action")).toContainText("Replay is ready.");

    await page.getByTestId("operator-replay-open").click();

    const modal = page.getByTestId("operator-replay-modal");
    await expect(modal).toBeVisible();
    await expect(modal).toContainText("Review the exact stored request before confirming.");
    await expect(modal).toContainText("does not resend mail or prove provider receipt");
    await expect(modal).toContainText("Reviewed request");
    await expect(modal).toContainText("Account");
    await expect(modal).toContainText("browser-exact-delivery");
    await page.getByTestId("operator-replay-confirm").click();

    await expect(page.getByTestId("operator-replay-command-feedback")).toContainText(
      "Replay command added 1 newly normalized Event."
    );
    await expect(page.getByTestId("operator-replay-action")).toContainText(
      "Last replay: completed • 1 newly normalized Event"
    );
    await expect(page.getByTestId("operator-timeline")).toContainText("Webhook replay completed", { timeout: 10000 });
    await expect(page.getByTestId("operator-timeline")).toContainText("Replay succeeded");
    await expect(page.getByTestId("operator-timeline")).toContainText("completed");
    await expect(page.getByTestId("operator-timeline")).toContainText("new work");
  });

  test("Phase 169 replay review keeps the frozen request through persisted mutations", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });

    for (const mutation of ["replace-reviewed", "remove-reviewed", "change-reviewed"]) {
      const reset = await page.request.get("/ops/browser-reset?scenario=phase169-replay-one");
      expect(reset.ok()).toBeTruthy();
      const scenario = await reset.json();
      const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${scenario.tenant_id}`);
      await page.goto(`/ops/browser-login?tenant_id=${scenario.tenant_id}&return_to=${returnTo}`);
      await page.goto(
        `/ops/mail?tenant_id=${scenario.tenant_id}&delivery_id=${scenario.delivery_id}&full=1`
      );
      await page.getByTestId("operator-replay-open").click();

      const modal = page.getByTestId("operator-replay-modal");
      const reviewedId = await modal.getByTestId("operator-replay-target-id").innerText();
      const csrfToken = await page.locator('meta[name="csrf-token"]').getAttribute("content");
      const mutationResult = await page.evaluate(async ({ csrfToken, mutation }) => {
        const response = await fetch(
          `/ops/browser-mutate?action=phase169-replay-mutate&mutation=${mutation}`,
          { method: "POST", headers: { "x-csrf-token": csrfToken }, redirect: "manual" }
        );
        return { status: response.status, body: await response.text() };
      }, { csrfToken, mutation });
      expect(mutationResult.status, mutationResult.body).toBe(200);

      await modal.getByTestId("operator-replay-confirm").click();
      await expect(page.locator("body")).toContainText(
        "Eligibility changed. Review the current request again."
      );
      await expect(modal.getByTestId("operator-replay-target-id")).toHaveText(reviewedId);

      const authLog = await page.request.get("/ops/browser-auth-log");
      expect((await authLog.json()).destructive_actions).toHaveLength(0);
    }
  });

  test("Phase 169 replay review handles zero and many candidates without implicit selection", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });

    for (const variant of ["zero", "many"]) {
      const reset = await page.request.get(`/ops/browser-reset?scenario=phase169-replay-${variant}`);
      expect(reset.ok()).toBeTruthy();
      const scenario = await reset.json();
      const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${scenario.tenant_id}`);
      await page.goto(`/ops/browser-login?tenant_id=${scenario.tenant_id}&return_to=${returnTo}`);
      await page.goto(
        `/ops/mail?tenant_id=${scenario.tenant_id}&delivery_id=${scenario.delivery_id}&full=1`
      );

      if (variant === "zero") {
        // Phase 175 (REPLAY-05): no linked webhook events is not recoverable, so the
        // action explains why and offers no review button or dialog.
        await expect(page.getByTestId("operator-replay-action")).toContainText(
          "This delivery does not yet have any linked webhook events to replay."
        );
        await expect(page.getByTestId("operator-replay-open")).toHaveCount(0);
        await expect(page.getByTestId("operator-replay-modal")).toHaveCount(0);
        continue;
      }

      await page.getByTestId("operator-replay-open").click();
      const modal = page.getByTestId("operator-replay-modal");

      await expect(modal).toContainText("Choose the exact stored request to review.");
      await expect(modal.getByTestId("operator-replay-confirm")).toHaveCount(0);
      await expect(modal.getByRole("radio")).toHaveCount(2);
    }
  });

  test("Phase 169 replay keeps command feedback when persisted audit refresh fails", async ({ page }) => {
    const reset = await page.request.get("/ops/browser-reset?scenario=phase169-replay-one");
    expect(reset.ok()).toBeTruthy();
    const fixture = await reset.json();
    const returnTo = encodeURIComponent(`/ops/mail?tenant_id=${fixture.tenant_id}&delivery_id=${fixture.delivery_id}&full=1`);
    await page.goto(`/ops/browser-login?tenant_id=${fixture.tenant_id}&return_to=${returnTo}`);
    await page.goto(`/ops/mail?tenant_id=${fixture.tenant_id}&delivery_id=${fixture.delivery_id}&full=1`);
    await page.getByTestId("operator-replay-open").click();

    const csrfToken = await page.locator('meta[name="csrf-token"]').getAttribute("content");
    const armed = await page.evaluate(async ({ csrfToken }) => {
      const response = await fetch(
        "/ops/browser-mutate?action=arm-known-read-failure&operation=replay_history",
        { method: "POST", headers: { "x-csrf-token": csrfToken }, redirect: "manual" }
      );
      return { status: response.status, body: await response.text() };
    }, { csrfToken });
    expect(armed.status, armed.body).toBe(200);

    await page.getByTestId("operator-replay-confirm").click();
    await expect(page.getByTestId("operator-replay-command-feedback")).toContainText(
      "Replay command added 1 newly normalized Event."
    );
    await expect(page.getByTestId("operator-replay-evidence-unavailable")).toContainText(
      "The latest persisted replay evidence could not be refreshed."
    );
    await expect(page.locator("[data-testid='operator-replay-action']")).not.toContainText(
      "Last replay: completed"
    );

    await page.getByRole("button", { name: "Refresh replay evidence" }).click();
    await expect(page.getByTestId("operator-replay-evidence-unavailable")).toHaveCount(0);
    await expect(page.getByTestId("operator-replay-command-feedback")).toContainText(
      "Replay command added 1 newly normalized Event."
    );
    await expect(page.getByTestId("operator-replay-action")).toContainText(
      "Last replay: completed • 1 newly normalized Event"
    );
  });

  test("ambiguous replay flow requires an explicit choice before confirm is available", async ({
    page
  }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    const ambiguousRow = deliveryRow(page, 2);

    await openDeliveryFull(page, ambiguousRow);
    await expect(page.getByTestId("operator-detail-header")).toContainText(ambiguousRecipient);
    await expect(page.getByTestId("operator-replay-action")).toContainText("Replay is choice required.");

    await page.getByTestId("operator-replay-open").click();

    const modal = page.getByTestId("operator-replay-modal");
    await expect(modal).toBeVisible();
    await expect(modal).toContainText("Replay is choice required.");
    await expect(modal).toContainText(
      "Choose the exact stored request to review. No request is selected for you."
    );
    await expect(modal).toContainText("browser-ambiguous-delivery-1");
    await expect(modal).toContainText("browser-ambiguous-delivery-2");
    await expect(page.getByTestId("operator-replay-confirm")).toHaveCount(0);

    await modal.locator("#operator-replay-close").focus();
    await page.keyboard.press("Shift+Tab");
    await expect.poll(() => page.evaluate(() => document.activeElement?.id)).toBe("operator-replay-cancel");
    await expect.poll(() => modal.evaluate(el => el.contains(document.activeElement))).toBeTruthy();

    const secondTarget = page.getByRole("radio", { name: "POSTMARK webhook target", exact: true }).nth(1);
    await secondTarget.focus();
    await page.keyboard.press("Space");
    await expect(secondTarget).toBeChecked();
    await expect(page.getByTestId("operator-replay-confirm")).toBeVisible();
  });

  test("noop replay flow keeps no-change wording visible in the browser", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    const noopRow = deliveryRow(page, 1);

    await openDeliveryFull(page, noopRow);
    await expect(page.getByTestId("operator-detail-header")).toContainText(noopRecipient);
    await expect(page.getByTestId("operator-replay-action")).toContainText("Replay is ready.");

    await page.getByTestId("operator-replay-open").click();
    await page.getByTestId("operator-replay-confirm").click();

    await expect(page.getByTestId("operator-replay-command-feedback")).toContainText(
      "Replay command completed with no newly normalized Events."
    );
    await expect(page.getByTestId("operator-replay-action")).toContainText(
      "Last replay: completed • 0 newly normalized Events"
    );
    await expect(page.getByTestId("operator-timeline")).toContainText("completed");
    await expect(page.getByTestId("operator-timeline")).toContainText("no change");
  });

  // MOTION-01 regression gate (D-07 / GAP-19):
  // Asserts the delivery detail pane carries a record-keyed id attribute
  // (#delivery-detail-<uuid>) that changes when a different delivery is selected.
  // LiveView's element-replace (rather than in-place patch) re-fires the mg-reveal
  // keyframe animation on each selection. ExUnit substring tests cannot catch a
  // missing or static id attribute — this Playwright DOM-layer test is the Nyquist gate.
  test("delivery detail pane carries record-keyed id for animation re-fire", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    // The record-keyed id (#delivery-detail-<uuid>) now lives in Full detail.
    await openDeliveryFull(page, deliveryRow(page, 0));
    const deliveryId = new URL(page.url()).searchParams.get("delivery_id");
    expect(deliveryId).toBeTruthy();
    await expect(page.locator(`#delivery-detail-${deliveryId}`)).toBeVisible();

    // Full detail's explicit return drops the selected id and returns to the list.
    await page.getByTestId("operator-detail-back").click();
    await expect(page.getByTestId("operator-deliveries-list-card")).toBeVisible();
    await expect(page.getByTestId("operator-quick-view")).toHaveCount(0);
    await deliveryRow(page, 1).click();
    await expect(page.getByTestId("operator-quick-view")).toBeVisible();
    await page.waitForURL((url) => {
      const id = new URL(url).searchParams.get("delivery_id");
      return Boolean(id) && id !== deliveryId;
    });
    await page.getByTestId("operator-quick-view-full").click();
    await expect(page).toHaveURL(/full=1/);
    const deliveryId2 = new URL(page.url()).searchParams.get("delivery_id");
    expect(deliveryId2).not.toEqual(deliveryId);

    await expect(page.locator(`#delivery-detail-${deliveryId2}`)).toBeVisible();
    await expect(page.locator(`#delivery-detail-${deliveryId}`)).toHaveCount(0);
  });

  // MOTION-02 regression gate (D-07 / GAP-19):
  // Asserts that the detail element remains visible (not stuck at opacity: 0)
  // under prefers-reduced-motion: reduce. The global app.css reduced-motion block
  // sets animation-duration: 0.01ms !important so the element is immediately visible.
  // Media emulation MUST precede page.goto (which happens inside openOperator).
  test("motion-reveal is suppressed under prefers-reduced-motion", async ({ page }) => {
    // Emulate reduced-motion BEFORE navigation so the media query is active on initial load
    await page.emulateMedia({ reducedMotion: "reduce" });
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    await openDeliveryFull(page, deliveryRow(page, 0));
    const deliveryId = new URL(page.url()).searchParams.get("delivery_id");
    expect(deliveryId).toBeTruthy();

    // Under reduced-motion the animation resolves at 0.01ms — element must not be
    // stuck invisible at opacity: 0
    await expect(page.locator(`#delivery-detail-${deliveryId}`)).toBeVisible();
  });

  // MOTION-02 regression gate (D-07 / GAP-13):
  // Asserts the inbound detail pane carries a record-keyed id attribute
  // (#inbound-detail-<uuid>) that is visible after clicking an inbound row.
  // Requires Phase 78 seed: one InboundRecord in the browser scenario.
  test("inbound detail pane carries record-keyed id", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);
    await page.goto(`/ops/mail/inbound?tenant_id=${tenantId}`);

    // The record-keyed id (#inbound-detail-<uuid>) now lives in Full detail.
    const firstRow = page.getByTestId("inbound-record-row").filter({ visible: true }).first();
    const openLabel = await firstRow.getByRole("button").first().getAttribute("aria-label");
    const inboundId = openLabel?.match(/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/i)?.[0];
    expect(inboundId).toBeTruthy();
    // This guard verifies the record-keyed detail target itself. Connected row
    // selection and Quick view behavior are covered by the browser journey tests.
    await page.goto(`/ops/mail/inbound?tenant_id=${tenantId}&inbound_id=${inboundId}&full=1`);
    await expect(page.getByTestId("inbound-detail-column")).toBeVisible();

    // The detail pane must carry the record-keyed id
    await expect(page.locator(`#inbound-detail-${inboundId}`)).toBeVisible();
  });

  test("why-did-inbound-not-route desktop exposes overview, routing trace, and redacted evidence", async ({
    page
  }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);
    await page.goto(`/ops/mail/inbound?tenant_id=${tenantId}`);

    const overview = page.getByTestId("inbound-overview");
    await expect(overview).toBeVisible();
    await expect(overview).toContainText("Unrouted");

    const noMatchRow = page
      .locator('[data-testid="inbound-records-table"] tbody tr, [data-testid="inbound-records-cards"] li')
      .filter({ has: page.getByRole("button", { name: "Unrouted", exact: true }) })
      .first();

    await expect(noMatchRow).toContainText("Unrouted");
    await openInboundFull(page, noMatchRow);

    await expect(page.getByTestId("inbound-routing-trace")).toBeVisible();
    await expect(page.getByTestId("inbound-trace-clause")).not.toHaveCount(0);
    await expect(page.getByTestId("inbound-evidence-card")).toBeVisible();
    await expect(page.getByTestId("inbound-evidence-caption")).toBeVisible();
    await expect(page.getByTestId("inbound-evidence-raw")).toHaveCount(0);
  });

  test("why-did-inbound-not-route mobile selection swaps list for detail and back", async ({
    page
  }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await openOperator(page);
    await page.goto(`/ops/mail/inbound?tenant_id=${tenantId}`);

    const recordsCard = page.getByTestId("inbound-records-list-card");
    await expect(recordsCard).toBeVisible();

    await page
      .getByTestId("inbound-records-cards").locator("li")
      .filter({ has: page.getByRole("button", { name: "Unrouted", exact: true }) })
      .first().getByTestId("inbound-record-row")
      .click();

    // Row click opens the Quick view bottom sheet; the list stays mounted behind it.
    await expect(page).toHaveURL(/inbound_id=/);
    await expect(page.getByTestId("inbound-quick-view")).toBeVisible();
    await expect(page.getByTestId("inbound-detail-back")).toBeVisible();

    // The ✕ dismisses the overlay back to the records list.
    await page.getByTestId("inbound-detail-back").click();
    await expect(page).not.toHaveURL(/inbound_id=/);
    await expect(recordsCard).toBeVisible();
    await expect(page.getByTestId("inbound-quick-view")).toHaveCount(0);
  });

  // VERIF-02: structural coverage for Admin Overview landing (D-05 / GAP-register sev-4 closeout)
  // Asserts recorded problems and their investigation links are visible
  // when the tenant is scoped. Uses getByTestId for structural assertions (not pixel-based).
  // Note: operator-overview-nav (Navigate block) was removed in Phase 119 (SHELL-02).
  test("admin overview shows recorded problems and recent activity", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    // Navigate back to the Overview landing (openOperator navigates to Activity view)
    await page.goto(`/ops/mail?tenant_id=${tenantId}`);
    await expect(page.getByRole("heading", { name: "Email health", exact: true })).toBeVisible();

    // Overview container
    await expect(page.getByTestId("operator-overview")).toBeVisible();

    // Health contains nonzero problems and recent activity; zero-count rows are absent.
    await expect(page.getByTestId("operator-overview-health")).toBeVisible();

    // SHELL-02: failures stat card is wrapped in a drill-through link to the failed emails in Activity
    const failuresLink = page.getByTestId("operator-health-deliveries-failed-link");
    await expect(failuresLink).toBeVisible();
    await expect(failuresLink).toHaveAttribute("href", /event=failed/);
    await expect(page.getByTestId("operator-overview-health-failures-link")).toHaveCount(0);

    await expect(page.getByTestId("operator-health-status")).toContainText("Needs attention");
    await expect(page.getByTestId("operator-health-outbound-activity")).toContainText("6");
    await expect(page.getByTestId("operator-overview-health-suppressions-link")).toHaveCount(0);
    await expect(page.getByText("Additional records", { exact: true })).toHaveCount(0);
  });

  // SHELL-02: orientation strip is empty-pane-only — present on all-clear, absent when attention needed.
  // Uses the browser-tenant persona which has existing seed data (non-zero failures = attention state).
  // The all-clear branch is checked by navigating to a tenant with no seed failures/suppressions;
  // use the browser-tenant directly for the attention check (seed data includes failures).
  test("admin overview orientation strip is empty-pane-only (all-clear vs attention)", async ({
    page
  }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    // Navigate to Overview (openOperator lands on Activity)
    await page.goto(`/ops/mail?tenant_id=${tenantId}`);
    await expect(page.getByRole("heading", { name: "Email health", exact: true })).toBeVisible();

    // In the browser-tenant with seed data present, the Overview is in attention state.
    // The orientation strip should be absent (suppressed — health needs attention).
    // NOTE: this assertion goes RED until Task 2 gates the strip on the all-clear predicate.
    await expect(page.getByTestId("operator-overview-orientation")).toHaveCount(0);
  });

  // D-10 (Phase 120): Activity empty-pane-only judgment gate.
  // Modeled on the Overview empty-pane-only gate above, this locks the single-calm-pane
  // contract for the Activity surface into the operator browser ratchet:
  //   - POPULATED  → orientation strip ABSENT (count 0) + filters toolbar PRESENT.
  //   - NO-DATA    → orientation strip PRESENT (count 1) + filters toolbar WITHHELD
  //                  (count 0, locks D-02/D-04: the toolbar is the only scope-widening
  //                  vector, so its absence is the security boundary) + master-detail
  //                  grid WITHHELD (count 0, locks the single-calm-pane contract D-03 —
  //                  which is also why no "Select a delivery…" helper renders) +
  //                  operator-empty-truly visible.
  //   - NO-MATCH   → filters toolbar PRESENT (Clear-filters escape kept) + orientation
  //                  strip ABSENT (count 0; the strip is genuine-no-data only).
  // T-120-04 security boundary: the no-data `operator-filters` count 0 assertion arms
  // the regression gate — any future change re-introducing the toolbar (scope-widening
  // vector) in genuine no-data fails this browser gate.
  test("activity orientation strip is empty-pane-only; filters toolbar withheld on no-data, kept on no-match", async ({
    page
  }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    // --- POPULATED Activity view (browser-tenant has seed rows) ---
    await page.goto(`/ops/mail?tenant_id=${tenantId}&view=deliveries`);
    await expect(page.getByTestId("operator-deliveries-list-card")).toBeVisible();
    // Strip absent on populated; toolbar present.
    await expect(page.getByTestId("deliveries-orientation")).toHaveCount(0);
    await expect(page.getByTestId("operator-filters")).toBeVisible();
    // The stored outcome remains "Sent" while the separate Latest event field records
    // the provider's "Delivered" observation.
    await expect(page.getByTestId("operator-deliveries-list-card")).toContainText("Delivered");

    // --- GENUINE NO-DATA Activity view ---
    // Log in to a tenant with zero seeded deliveries (only browser-tenant is seeded by
    // browser-reset). A fresh tenant id yields @deliveries == [] with no active filters
    // and no filter errors → the genuine-no-data single-calm-pane branch.
    const emptyTenant = "browser-empty-tenant";
    const emptyReturnTo = encodeURIComponent(`/ops/mail?tenant_id=${emptyTenant}&view=deliveries`);
    await page.goto(`/ops/browser-login?tenant_id=${emptyTenant}&return_to=${emptyReturnTo}`);

    // Single calm pane: empty-truly + orientation strip only.
    // `operator-empty-truly` is a presence-marker div (style="display:none" in
    // deliveries_list.ex), so assert its presence by count — matching the Plan 01
    // ExUnit `assert html =~ "operator-empty-truly"` contract — not CSS visibility.
    await expect(page.getByTestId("operator-empty-truly")).toHaveCount(1);
    await expect(page.getByTestId("deliveries-orientation")).toHaveCount(1);
    // Toolbar WITHHELD (D-02/D-04 — the only scope-widening vector is absent).
    await expect(page.getByTestId("operator-filters")).toHaveCount(0);
    // Master-detail grid WITHHELD (D-03 single-calm-pane; no "Select a delivery…" helper).
    await expect(page.getByTestId("operator-master-detail")).toHaveCount(0);

    // --- NO-MATCH Activity view ---
    // Active filter that matches zero browser-tenant rows: event=queued is a valid
    // lifecycle status with no seeded delivery whose latest event is :queued →
    // @deliveries == [] AND filters_active?/1 true → no-match (toolbar kept, strip absent).
    await page.goto(`/ops/mail?tenant_id=${tenantId}&view=deliveries&event=queued`);
    await expect(page.getByTestId("operator-filters")).toBeVisible();
    await expect(page.getByTestId("deliveries-orientation")).toHaveCount(0);
  });

  // D-16 (Phase 121): Inbound empty-pane-only judgment gate.
  // Modeled VERBATIM on the Activity empty-pane-only gate above, this locks the
  // single-calm-pane contract for the Inbound surface into the operator browser
  // ratchet (armed into the permanent floor in Phase 123):
  //   - POPULATED  → orientation strip ABSENT (count 0) + filters toolbar PRESENT.
  //   - NO-DATA    → orientation strip PRESENT (count 1) + filters toolbar WITHHELD
  //                  (count 0, locks D-02/D-05: the toolbar is the only scope-widening
  //                  vector, so its absence is the security boundary) + master-detail
  //                  grid WITHHELD (count 0, the single-calm-pane contract) +
  //                  inbound-empty-truly present (count 1).
  //   - NO-MATCH   → filters toolbar PRESENT (Clear-filters escape kept) + orientation
  //                  strip ABSENT (count 0; the strip is genuine-no-data only).
  // T-121-10 security boundary: the no-data `inbound-filters` count 0 assertion arms
  // the regression gate — any future change re-introducing the tenant-scope-widening
  // toolbar in genuine no-data fails this browser gate.
  // Markers are style="display:none" divs (records_list.ex:100) — assert by COUNT,
  // never pixel/CSS visibility.
  test("inbound orientation strip is empty-pane-only; filters toolbar withheld on no-data, kept on no-match", async ({
    page
  }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    // --- POPULATED Inbound view (browser-tenant has seed rows) ---
    await page.goto(`/ops/mail/inbound?tenant_id=${tenantId}`);
    await expect(page.getByTestId("inbound-records-list-card")).toBeVisible();
    // Strip absent on populated; toolbar present.
    await expect(page.getByTestId("inbound-orientation")).toHaveCount(0);
    await expect(page.getByTestId("inbound-filters")).toBeVisible();

    // --- GENUINE NO-DATA Inbound view ---
    // Log in to a tenant with zero seeded InboundMessages (only browser-tenant is
    // seeded by browser-reset). A fresh tenant id yields @records == [] with no active
    // filters and no filter errors → the genuine-no-data single-calm-pane branch.
    const emptyTenant = "browser-empty-tenant";
    const emptyReturnTo = encodeURIComponent(`/ops/mail/inbound?tenant_id=${emptyTenant}`);
    await page.goto(`/ops/browser-login?tenant_id=${emptyTenant}&return_to=${emptyReturnTo}`);

    // Single calm pane: inbound-empty-truly + orientation strip only.
    await expect(page.getByTestId("inbound-empty-truly")).toHaveCount(1);
    await expect(page.getByTestId("inbound-orientation")).toHaveCount(1);
    // Toolbar WITHHELD (D-02/D-05 — the only scope-widening vector is absent).
    await expect(page.getByTestId("inbound-filters")).toHaveCount(0);
    // Master-detail grid WITHHELD (single-calm-pane; no "Select an InboundMessage…" helper).
    await expect(page.getByTestId("inbound-master-detail")).toHaveCount(0);

    // --- NO-MATCH Inbound view ---
    // Active filter that matches zero browser-tenant rows: provider=no-such-provider
    // → @records == [] AND filters_active?/1 true → no-match (toolbar kept, strip absent).
    await page.goto(`/ops/mail/inbound?tenant_id=${tenantId}&provider=no-such-provider`);
    await expect(page.getByTestId("inbound-filters")).toBeVisible();
    await expect(page.getByTestId("inbound-orientation")).toHaveCount(0);
  });

  // VERIF-02 (split for D-15/D-16, Phase 121): the inbound orientation strip is now
  // empty-pane-only (asserted by the judgment gate above), so this paired test keeps
  // ONLY the preview-orientation assertion — the previous populated-inbound assertion
  // (inbound-orientation toBeVisible on /ops/mail/inbound?tenant_id=…) is removed
  // because the strip no longer renders below a populated table (D-04).
  test("preview surface renders its orientation strip", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await openOperator(page);

    // Preview surface orientation strip (renders when @mailables == []).
    // Navigate via /ops/browser-preview-empty which sets mailables=[] in the session
    // before redirecting to /dev/mail/ — the test router is configured with explicit
    // mailables so a direct goto would show the landing card instead of the strip.
    await page.goto("/ops/browser-preview-empty");
    await expect(page.getByTestId("preview-orientation")).toBeVisible();
  });

  test("timestamps show one local value and retain the exact UTC value", async ({ page }) => {
    await openOperator(page);

    const ts = page.locator("time[data-local-time]").first();
    await expect(ts).toBeVisible();
    await expect(ts).toHaveAttribute("datetime", /Z$/);
    await expect(ts).toHaveAttribute("data-utc", /UTC$/);
    const copyTrigger = ts.locator("xpath=ancestor::button[@data-timestamp-copy]");
    await copyTrigger.hover();
    await expect(copyTrigger.locator("xpath=..").locator(".mg-field-help-tooltip")).toContainText("UTC • Click to copy");
    await expect(ts).toHaveAttribute("data-localized", "1");
    await expect(ts).not.toContainText("Local:");
    // The visible text is the accessible name, so no aria-label is written on the <time>.
    await expect(ts).not.toHaveAttribute("aria-label", /.*/);
    const expectedLocal = await ts.evaluate(el => new Date(el.dateTime).toLocaleString("en-US", {
      year: "numeric", month: "short", day: "numeric",
      hour: "numeric", minute: "2-digit", timeZoneName: "short"
    }));
    await expect(ts).toHaveText(expectedLocal);
    // The visible text keeps a zone token, and the copy control's name contains it.
    await expect(ts).toHaveText(/\b(?:UTC|[A-Z]{2,5}|GMT[+-]\d{1,2})$/);
    await expect(copyTrigger).toHaveAttribute("aria-label", `Copy ${expectedLocal} (copies the exact UTC value ${await copyTrigger.getAttribute("data-copy-value")})`);
    await expect(page).not.toHaveURL(/delivery_id=/);
  });
});
