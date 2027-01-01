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

  test('rejects an active non-pharmacy account before revealing pharmacy orders', async ({ page }) => {
    await page.route('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/javascript',
        body: `
          window.__pharmacyMock = { signedOut: false };
          window.supabase = { createClient: () => ({
            auth: {
              signInWithPassword: async () => ({ data: { user: { id: 'test-user' } }, error: null }),
              signOut: async () => { window.__pharmacyMock.signedOut = true; return { error: null }; },
              getSession: async () => ({ data: { session: null } }),
            },
            from: () => ({
              select: () => ({
                eq: () => ({ maybeSingle: async () => ({
                  data: { id: 'profile-1', full_name: 'اختبار', role: 'doctor', is_active: true },
                  error: null,
                }) }),
              }),
            }),
          }) };
        `,
      })
    );
    await page.goto('/prototype/pharmacy/index.html', { waitUntil: 'domcontentloaded' });
    await page.locator('#email').fill('doctor@example.test');
    await page.locator('#password').fill('not-a-real-password');
    await page.getByRole('button', { name: 'تسجيل الدخول' }).click();

    await expect(page.locator('#loginError')).toContainText('الحساب ليس حساب صيدلية نشطًا');
    await expect(page.locator('#app')).toBeHidden();
    await expect(page.locator('#quotes')).toBeHidden();
    await expect.poll(() => page.evaluate(() => window.__pharmacyMock?.signedOut)).toBe(true);
  });


  test('blocks an active pharmacy profile until the pharmacy is verified', async ({ page }) => {
    await page.route('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/javascript',
        body: `
          window.__pharmacyVerificationMock = { signedOut: false, pharmacyLookup: false };
          window.supabase = { createClient: () => ({
            auth: {
              signInWithPassword: async () => ({ data: { user: { id: 'test-user' } }, error: null }),
              signOut: async () => { window.__pharmacyVerificationMock.signedOut = true; return { error: null }; },
              getSession: async () => ({ data: { session: null } }),
            },
            from: (table) => ({
              select: () => ({
                eq: () => ({ maybeSingle: async () => table === 'profiles'
                  ? { data: { id: 'profile-1', full_name: 'صيدلية اختبار', role: 'pharmacy', is_active: true }, error: null }
                  : (window.__pharmacyVerificationMock.pharmacyLookup = true,
                    { data: { id: 'pharmacy-1', name: 'صيدلية غير موثقة', is_active: true, is_verified: false }, error: null })
                }),
              }),
            }),
          }) };
        `,
      })
    );
    await page.goto('/prototype/pharmacy/index.html', { waitUntil: 'domcontentloaded' });
    await page.locator('#email').fill('pharmacy@example.test');
    await page.locator('#password').fill('not-a-real-password');
    await page.getByRole('button', { name: 'تسجيل الدخول' }).click();

    await expect(page.locator('#loginError')).toContainText('الصيدلية لم يتم تفعيلها وتوثيقها بعد');
    await expect(page.locator('#app')).toBeHidden();
    await expect(page.locator('#quotes')).toBeHidden();
    await expect.poll(() => page.evaluate(() => window.__pharmacyVerificationMock?.pharmacyLookup)).toBe(true);
    await expect.poll(() => page.evaluate(() => window.__pharmacyVerificationMock?.signedOut)).toBe(true);
  });


  test('hides pharmacy order workspace after logout', async ({ page }) => {
    await page.route('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2', route =>
      route.fulfill({
        status: 200,
        contentType: 'application/javascript',
        body: `
          window.__pharmacyLogoutMock = { signedOut: false };
          window.supabase = { createClient: () => ({
            auth: {
              signInWithPassword: async () => ({ data: { user: { id: 'test-user' } }, error: null }),
              signOut: async () => { window.__pharmacyLogoutMock.signedOut = true; return { error: null }; },
              getSession: async () => ({ data: { session: null } }),
            },
            from: (table) => ({
              select: () => ({
                eq: () => ({ maybeSingle: async () => table === 'profiles'
                  ? { data: { id: 'profile-1', full_name: 'صيدلية اختبار', role: 'pharmacy', is_active: true }, error: null }
                  : { data: { id: 'pharmacy-1', name: 'صيدلية اختبار', is_active: true, is_verified: true }, error: null }
                }),
              }),
            }),
            rpc: async () => ({ data: [], error: null }),
          }) };
        `,
      })
    );
    await page.goto('/prototype/pharmacy/index.html', { waitUntil: 'domcontentloaded' });
    await page.locator('#email').fill('pharmacy@example.test');
    await page.locator('#password').fill('not-a-real-password');
    await page.getByRole('button', { name: 'تسجيل الدخول' }).click();
    await expect(page.locator('#app')).toBeVisible();
    await expect(page.locator('#quotes')).toContainText('لا توجد طلبات تسعير');

    await page.getByRole('button', { name: 'خروج' }).click();
    await expect(page.locator('#app')).toBeHidden();
    await expect(page.locator('#login')).toBeVisible();
    await expect.poll(() => page.evaluate(() => window.__pharmacyLogoutMock?.signedOut)).toBe(true);
  });

});
