const { test, expect } = require('@playwright/test');

test.describe('Patient account and medicine delivery', () => {
  test('keeps private medical records and delivery dialog hidden before login', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/patient/account.html', { waitUntil: 'domcontentloaded' });
    await expect(page.getByRole('heading', { name: 'حساب المريض' })).toBeVisible();
    await expect(page.locator('#records')).toBeHidden();
    await expect(page.locator('#deliveryModal')).toBeHidden();
    await expect(page.getByRole('button', { name: 'إنشاء حساب مريض' })).toBeVisible();
  });

  test('shows the medicine delivery request form only when explicitly opened', async ({ page }) => {
    await page.goto('/prototype/patient/account.html', { waitUntil: 'domcontentloaded' });
    await expect(page.locator('#deliveryAddress')).toBeHidden();
    await expect(page.locator('#deliverySubmit')).toBeHidden();
  });

  test('patient account login remains usable on narrow Android screens', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/prototype/patient/account.html', { waitUntil: 'domcontentloaded' });
    const dimensions = await page.evaluate(() => ({
      scrollWidth: document.documentElement.scrollWidth,
      clientWidth: document.documentElement.clientWidth,
    }));
    expect(dimensions.scrollWidth).toBeLessThanOrEqual(dimensions.clientWidth + 1);
    await expect(page.locator('#email')).toBeVisible();
    await expect(page.locator('#password')).toBeVisible();
  });
});
