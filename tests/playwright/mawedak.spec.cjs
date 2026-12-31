const { test, expect } = require('@playwright/test');

const routes = [
  '/prototype/index.html',
  '/prototype/patient/account.html',
  '/prototype/patient/home.html',
  '/prototype/patient/availability.html',
  '/prototype/doctor/appointments.html',
  '/prototype/pharmacy/index.html',
  '/prototype/courier/index.html',
  '/prototype/support/index.html',
  '/prototype/admin/index.html',
  '/prototype/admin/dashboard.html',
  '/prototype/admin/operations.html',
];

test.describe('Mawaedak role portals — Chromium smoke and responsive checks', () => {
  for (const route of routes) {
    test(`loads ${route} on mobile and desktop`, async ({ page }) => {
      const failures = [];
      page.on('requestfailed', request => {
        if (new URL(request.url()).origin === 'http://127.0.0.1:4173') failures.push(request.url());
      });
      const response = await page.goto(route, { waitUntil: 'domcontentloaded' });
      expect(response, 'navigation response').not.toBeNull();
      expect(response.status(), `HTTP status for ${route}`).toBeLessThan(400);
      if (route === '/prototype/admin/dashboard.html') {
        // The pre-auth dashboard intentionally hides protected app content; the login gate is the visible surface.
        await expect(page.locator('#adminLoginModal')).toBeVisible();
      } else {
        await expect(page.locator('body')).toBeVisible();
      }
      await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
      const desktop = await page.evaluate(() => ({
        width: document.documentElement.scrollWidth,
        viewport: document.documentElement.clientWidth,
      }));
      expect(desktop.width, 'desktop horizontal overflow').toBeLessThanOrEqual(desktop.viewport + 1);

      await page.setViewportSize({ width: 390, height: 844 });
      await page.waitForTimeout(150);
      const mobile = await page.evaluate(() => ({
        width: document.documentElement.scrollWidth,
        viewport: document.documentElement.clientWidth,
      }));
      expect(mobile.width, 'mobile horizontal overflow').toBeLessThanOrEqual(mobile.viewport + 1);
      expect(failures, 'failed local asset requests').toEqual([]);
    });
  }

  test('admin dashboard is gated by login before showing the dashboard', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/admin/dashboard.html', { waitUntil: 'domcontentloaded' });
    const gate = page.locator('#adminLoginModal');
    await expect(gate).toBeVisible();
    await expect(page.locator('body')).not.toHaveClass(/admin-authenticated/);
    await expect(page.locator('.app')).toBeHidden();
    await expect(page.locator('a[href="/prototype/admin/notifications.html"]')).toBeHidden();
    await expect(gate.getByText('دخول مدير النظام')).toBeVisible();
    await expect(page.locator('#adminSessionLabel')).toContainText('غير مسجل الدخول');
    await page.locator('#adminLoginModal button[onclick="closeAdminLogin()"]').click();
    await expect(gate).toBeVisible();
  });

  test('admin sidebar opens and closes with Escape and outside click', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/admin/dashboard.html', { waitUntil: 'domcontentloaded' });
    // Exercise the navigation behavior in isolation without authenticating or reading admin data.
    await page.locator('body').evaluate(el => el.classList.add('admin-authenticated'));
    await page.locator('#adminLoginModal').evaluate(el => el.remove());
    const app = page.locator('.app');
    const toggle = page.locator('#sidebarToggle');
    await toggle.click();
    await expect(app).toHaveClass(/menu-open/);
    await expect(toggle).toHaveAttribute('aria-expanded', 'true');
    await page.keyboard.press('Escape');
    await expect(app).not.toHaveClass(/menu-open/);
    await toggle.click();
    await expect(app).toHaveClass(/menu-open/);
    // The dimmed backdrop is the app's ::after layer; click its uncovered left area.
    await page.locator('.app').click({ position: { x: 20, y: 120 } });
    await expect(app).not.toHaveClass(/menu-open/);
  });

  test('PWA manifest is served and valid JSON', async ({ request }) => {
    const response = await request.get('/prototype/manifest.webmanifest');
    expect(response.status()).toBe(200);
    const manifest = await response.json();
    expect(manifest.name || manifest.short_name).toBeTruthy();
    expect(manifest.start_url).toBeTruthy();
  });
});
