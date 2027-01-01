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

  test('calculates the selected pharmacy split total before approval', async ({ page }) => {
    await page.goto('/prototype/patient/account.html', { waitUntil: 'domcontentloaded' });
    await page.evaluate(() => {
      const card = document.createElement('section');
      card.dataset.orderCard = 'test-order';
      card.innerHTML = '<input class="quote-choice-check" type="checkbox" checked data-total="125.50"><input class="quote-choice-check" type="checkbox" checked data-total="74.25"><input data-partial type="checkbox"><div data-split-summary></div>';
      document.body.append(card);
      window.updateSplitSummary(card.querySelector('.quote-choice-check'));
    });
    await expect(page.locator('[data-split-summary]')).toContainText('الصيدليات المختارة: 2');
    await expect(page.locator('[data-split-summary]')).toContainText('199.75 جنيه');
  });

  test('shows partial-availability consent in the split summary', async ({ page }) => {
    await page.goto('/prototype/patient/account.html', { waitUntil: 'domcontentloaded' });
    await page.evaluate(() => {
      const card = document.createElement('section');
      card.dataset.orderCard = 'test-order';
      card.innerHTML = '<input class="quote-choice-check" type="checkbox" checked data-total="80"><input data-partial type="checkbox" checked><div data-split-summary></div>';
      document.body.append(card);
      window.updateSplitSummary(card.querySelector('[data-partial]'));
    });
    await expect(page.locator('[data-split-summary]')).toContainText('موافقة على المتاح فقط');
  });

  test('does not show a split total until at least one pharmacy quote is selected', async ({ page }) => {
    await page.goto('/prototype/patient/account.html', { waitUntil: 'domcontentloaded' });
    await page.evaluate(() => {
      const card = document.createElement('section');
      card.dataset.orderCard = 'test-order';
      card.innerHTML = '<input class="quote-choice-check" type="checkbox" data-total="80"><div data-split-summary></div>';
      document.body.append(card);
      window.updateSplitSummary(card.querySelector('.quote-choice-check'));
    });
    await expect(page.locator('[data-split-summary]')).toHaveText('اختر عرضًا لمراجعة إجمالي الصيدليات المختارة.');
  });

});
