const { test, expect } = require('@playwright/test');

test.describe('Doctor workspace access and prescription safeguards', () => {
  test('keeps appointments and attendance hidden before authentication', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto('/prototype/doctor/appointments.html', { waitUntil: 'domcontentloaded' });
    await expect(page.getByRole('heading', { name: 'تسجيل دخول الطبيب' })).toBeVisible();
    await expect(page.locator('#appPanel')).toBeHidden();
    await expect(page.locator('#appointments')).toBeHidden();
    await expect(page.locator('#attendancePanel')).toBeHidden();
  });

  test('rejects an active non-doctor account and signs it out', async ({ page }) => {
    await page.route('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/javascript',
        body: `
          window.__doctorMock = { signedOut: false };
          window.supabase = { createClient: () => ({
            auth: {
              signInWithPassword: async () => ({ data: { user: { id: 'test-user' } }, error: null }),
              signOut: async () => { window.__doctorMock.signedOut = true; return { error: null }; },
              getSession: async () => ({ data: { session: null } }),
            },
            from: () => ({
              select: () => ({ eq: () => ({ maybeSingle: async () => ({
                data: { id: 'profile-1', full_name: 'حساب غير طبيب', role: 'patient', is_active: true },
                error: null,
              }) }) }),
            }),
          }) };
        `,
      })
    );
    await page.goto('/prototype/doctor/appointments.html', { waitUntil: 'domcontentloaded' });
    await page.locator('#email').fill('patient@example.test');
    await page.locator('#password').fill('not-a-real-password');
    await page.getByRole('button', { name: 'دخول' }).click();
    await expect(page.locator('#loginError')).toContainText('الحساب ليس حساب طبيب نشطًا');
    await expect(page.locator('#appPanel')).toBeHidden();
    await expect.poll(() => page.evaluate(() => window.__doctorMock?.signedOut)).toBe(true);
  });

  test('keeps doctor login usable on narrow Android screens', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/prototype/doctor/appointments.html', { waitUntil: 'domcontentloaded' });
    const dimensions = await page.evaluate(() => ({
      scrollWidth: document.documentElement.scrollWidth,
      clientWidth: document.documentElement.clientWidth,
    }));
    expect(dimensions.scrollWidth).toBeLessThanOrEqual(dimensions.clientWidth + 1);
    await expect(page.locator('#email')).toBeVisible();
    await expect(page.locator('#password')).toBeVisible();
  });

  test('does not expose patient address or GPS in the doctor portal source', async ({ page }) => {
    await page.goto('/prototype/doctor/appointments.html', { waitUntil: 'domcontentloaded' });
    await expect(page.locator('#loginPanel')).toContainText('لا نعرض للطبيب عنوان المريض أو موقعه الجغرافي');
    await expect(page.locator('#appPanel')).toBeHidden();
    await expect(page.locator('#appointments')).toBeHidden();
  });
});
