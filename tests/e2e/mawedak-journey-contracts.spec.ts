import { test, expect } from '@playwright/test';

test.describe('Mawaedak Pharma journey contracts (no production writes)', () => {
  test('patient can reach the booking criteria and sees the location privacy notice', async ({ page }) => {
    await page.goto('/prototype/patient/availability.html');
    await expect(page.locator('#loginPanel')).toBeVisible();
    await expect(page.locator('#specialty')).toBeVisible();
    await expect(page.locator('#day')).toBeVisible();
    await expect(page.locator('#time')).toBeVisible();
    await expect(page.locator('#caseDifficulty')).toBeVisible();
    await expect(page.locator('#getLocationBtn')).toBeVisible();
    await expect(page.locator('body')).toContainText('ولا يُرسل للطبيب');
    await expect(page.locator('#doctors')).toBeVisible();
  });

  test('doctor prescription composer opens and accepts synthetic draft fields without saving', async ({ page }) => {
    await page.goto('/prototype/doctor/appointments.html');
    await expect(page.locator('#loginPanel')).toBeVisible();
    await expect(page.locator('#appPanel')).toBeHidden();

    // Opens only the client-side composer with a clearly synthetic ID.
    await page.evaluate(() => (window as any).openPrescription('playwright-synthetic-appointment'));
    await expect(page.locator('#prescriptionModal')).toBeVisible();
    await expect(page.locator('#rxItems [data-rx="medicine_name"]')).toBeVisible();
    await page.locator('#rxItems [data-rx="medicine_name"]').fill('دواء اختبار غير حقيقي');
    await expect(page.locator('#rxItems [data-rx="medicine_name"]')).toHaveValue('دواء اختبار غير حقيقي');
    await expect(page.locator('#rxFollowAt')).toBeVisible();
    await expect(page.locator('#rxFollowNote')).toBeVisible();
    await page.evaluate(() => (window as any).closePrescription());
    await expect(page.locator('#prescriptionModal')).toBeHidden();
  });

  test('pharmacy and courier operational workspaces stay gated before authentication', async ({ page }) => {
    await page.goto('/prototype/pharmacy/index.html');
    await expect(page.locator('#login')).toBeVisible();
    await expect(page.locator('#app')).toBeHidden();

    await page.goto('/prototype/courier/index.html');
    await expect(page.locator('#login')).toBeVisible();
    await expect(page.locator('#app')).toBeHidden();
  });

  test('patient medical records remain behind the patient login screen', async ({ page }) => {
    await page.goto('/prototype/patient/account.html');
    await expect(page.locator('#login')).toBeVisible();
    await expect(page.locator('#records')).toBeHidden();
  });

  test('admin settings and notification controls remain behind admin authentication', async ({ page }) => {
    await page.goto('/prototype/admin/settings.html');
    await expect(page.locator('#loginPanel')).toBeVisible();
    await expect(page.locator('#settingsPanel')).toBeHidden();

    await page.goto('/prototype/admin/notifications.html');
    await expect(page.locator('#loginPanel')).toBeVisible();
    await expect(page.locator('#adminPanel')).toBeHidden();
  });
});
