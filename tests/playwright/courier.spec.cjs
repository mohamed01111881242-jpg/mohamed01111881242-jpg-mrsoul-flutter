const { test, expect } = require('@playwright/test');

test.describe('Courier workspace access and mobile layout', () => {
  test('keeps assigned jobs and customer address hidden before authentication', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/courier/index.html', { waitUntil: 'domcontentloaded' });

    await expect(page.getByRole('heading', { name: 'دخول المندوب' })).toBeVisible();
    await expect(page.locator('#loginForm')).toBeVisible();
    await expect(page.locator('#app')).toBeHidden();
    await expect(page.locator('#jobs')).toBeHidden();
    await expect(page.getByText('عنوان العميل:', { exact: false })).toHaveCount(0);
  });

  test('keeps courier login usable without horizontal overflow on narrow Android screens', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/prototype/courier/index.html', { waitUntil: 'domcontentloaded' });

    const dimensions = await page.evaluate(() => ({
      scrollWidth: document.documentElement.scrollWidth,
      clientWidth: document.documentElement.clientWidth,
    }));
    expect(dimensions.scrollWidth).toBeLessThanOrEqual(dimensions.clientWidth + 1);
    await expect(page.locator('#email')).toBeVisible();
    await expect(page.locator('#password')).toBeVisible();
    await expect(page.getByRole('button', { name: 'دخول' })).toBeVisible();
  });

  test('requires credentials before the courier workspace can be opened', async ({ page }) => {
    await page.goto('/prototype/courier/index.html', { waitUntil: 'domcontentloaded' });
    await expect(page.locator('#app')).toBeHidden();
    await expect(page.locator('#login')).toBeVisible();
    await expect(page.locator('#email')).toHaveAttribute('required', '');
    await expect(page.locator('#password')).toHaveAttribute('required', '');
  });
});
