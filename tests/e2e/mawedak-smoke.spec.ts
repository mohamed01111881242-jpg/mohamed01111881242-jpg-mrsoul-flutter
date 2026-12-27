import { test, expect } from '@playwright/test';

const publicPages = [
  { path: '/', title: /بوابات المنظومة/ },
  { path: '/prototype/patient/account.html', title: /ملفي الطبي/ },
  { path: '/prototype/doctor/appointments.html', title: /مواعيد الطبيب/ },
  { path: '/prototype/pharmacy/index.html', title: /بوابة الصيدلية/ },
  { path: '/prototype/courier/index.html', title: /مهام المندوب/ },
  { path: '/prototype/admin/index.html', title: /الإدارة/ },
  { path: '/prototype/admin/settings.html', title: /إعدادات التشغيل/ },
  { path: '/prototype/admin/applications.html', title: /مراجعة طلبات الشركاء/ },
  { path: '/prototype/admin/notifications.html', title: /إشعارات الإدارة/ },
  { path: '/prototype/partners/apply.html', title: /طلب انضمام شريك/ },
];

test.describe('Mawaedak Pharma browser smoke tests', () => {
  for (const item of publicPages) {
    test(`loads ${item.path} in a real browser`, async ({ page }) => {
      const pageErrors: string[] = [];
      page.on('pageerror', error => pageErrors.push(error.message));

      const response = await page.goto(item.path, { waitUntil: 'domcontentloaded' });
      expect(response, 'navigation should return an HTTP response').not.toBeNull();
      expect(response!.status(), 'page should be served successfully').toBe(200);
      await expect(page).toHaveTitle(item.title);
      await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
      await expect(page.locator('meta[name="viewport"]')).toHaveCount(1);
      expect(pageErrors, 'uncaught browser exceptions').toEqual([]);
    });
  }

  test('home page exposes all five main role portals', async ({ page }) => {
    await page.goto('/');
    const expectedLinks = [
      '/prototype/patient/account.html',
      '/prototype/doctor/appointments.html',
      '/prototype/pharmacy/index.html',
      '/prototype/courier/index.html',
      '/prototype/admin/index.html',
    ];

    for (const href of expectedLinks) {
      await expect(page.locator(`a[href="${href}"]`)).toHaveCount(1);
    }
  });

  test('admin dashboard links to settings, partner reviews and notifications', async ({ page }) => {
    await page.goto('/prototype/admin/index.html');
    await expect(page.locator('a[href="/prototype/admin/settings.html"]')).toHaveCount(1);
    await expect(page.locator('a[href="/prototype/admin/applications.html"]')).toHaveCount(1);
    await expect(page.locator('a[href="/prototype/admin/notifications.html"]')).toHaveCount(1);
  });

  test('main portal remains usable at a narrow mobile viewport', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/');
    await expect(page.locator('h1')).toContainText('موعدك فارما');
    const dimensions = await page.evaluate(() => ({
      viewport: document.documentElement.clientWidth,
      content: document.documentElement.scrollWidth,
    }));
    expect(dimensions.content).toBeLessThanOrEqual(dimensions.viewport + 1);
  });
});
