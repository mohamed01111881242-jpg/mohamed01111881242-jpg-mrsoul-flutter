const { test, expect } = require('@playwright/test');

test.describe('Patient marketplace home', () => {
  test('shows the patient-first service hub and key booking paths', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/patient/home.html');
    await expect(page.getByRole('heading', { name: /كل خدماتك الصحية/ })).toBeVisible();
    await expect(page.getByRole('link', { name: /احجز موعد طبي/ })).toHaveAttribute('href', '/prototype/patient/availability.html');
    await expect(page.getByRole('link', { name: /اطلب دواءك/ })).toHaveAttribute('href', '/prototype/patient/account.html');
    await expect(page.locator('.bottomnav')).toBeVisible();
    const dimensions = await page.evaluate(() => ({
      width: document.documentElement.scrollWidth,
      viewport: document.documentElement.clientWidth,
    }));
    expect(dimensions.width).toBeLessThanOrEqual(dimensions.viewport + 1);
  });

  test('filters service cards in Arabic and displays an empty state', async ({ page }) => {
    await page.goto('/prototype/patient/home.html');
    const search = page.getByRole('searchbox', { name: 'ابحث في خدمات موعدك فارما' });
    await search.fill('طبيب');
    await expect(page.getByRole('link', { name: /احجز مع طبيب/ })).toBeVisible();
    await expect(page.getByRole('link', { name: /اطلب دواءك/ })).toBeHidden();
    await search.fill('كلمة غير موجودة');
    await expect(page.locator('#emptySearch')).toBeVisible();
    await search.clear();
    await expect(page.getByRole('link', { name: /اطلب دواءك/ })).toBeVisible();
  });
});
