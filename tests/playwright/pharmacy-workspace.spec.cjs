const { test, expect } = require('@playwright/test');

test.describe('Pharmacy workspace presentation and access gate', () => {
  test('keeps the pharmacy operations workspace hidden before authentication', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/pharmacy/index.html');
    await expect(page.getByRole('heading', { name: 'دخول الصيدلية' })).toBeVisible();
    await expect(page.locator('#app')).toBeHidden();
    await expect(page.getByRole('button', { name: 'تسجيل الدخول' })).toBeVisible();
  });

  test('renders the pharmacy login without horizontal overflow on mobile', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/prototype/pharmacy/index.html');
    const size = await page.evaluate(() => ({
      scrollWidth: document.documentElement.scrollWidth,
      clientWidth: document.documentElement.clientWidth,
    }));
    expect(size.scrollWidth).toBeLessThanOrEqual(size.clientWidth + 1);
    await expect(page.locator('#email')).toBeVisible();
    await expect(page.locator('#password')).toBeVisible();
  });
});
