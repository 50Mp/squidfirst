import { expect, test } from '@playwright/test';

for (const scenario of ['same-package', 'price-changed', 'unpublished'] as const) {
  test(`buyer returns to checkout after login: ${scenario}`, async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 884 });
    await page.goto('/buyer/#store');
    await page.getByRole('button', { name: 'เลือกแพ็ก' }).click();
    await expect(page.getByRole('heading', { name: 'ตรวจผู้รับและยอด' })).toBeVisible();
    await page.getByRole('link', { name: 'เข้าสู่ระบบ' }).click();
    await page.getByLabel('ชื่อผู้ใช้').fill('Player1');
    await page.getByLabel('รหัสผ่าน').fill('browser-test-password');

    if (scenario !== 'same-package') {
      await page.route('**/shop/products', async route => {
        const response = await route.fetch();
        const result = await response.json();
        const selected = result.data.find((item: { name: string }) => item.name === 'Free Fire diamonds');
        expect(selected).toBeDefined();
        if (scenario === 'price-changed') selected.price_usd = '99.99';
        else result.data = result.data.filter((item: { id: string }) => item.id !== selected.id);
        await route.fulfill({ response, json: result });
      });
    }
    const requests: string[] = [];
    page.on('request', request => {
      if (request.method() === 'POST' && new URL(request.url()).pathname === '/orders') requests.push(request.url());
    });
    await page.getByRole('button', { name: 'เข้าสู่ระบบ' }).click();

    if (scenario === 'unpublished') {
      await expect(page.getByRole('heading', { name: 'ร้านค้า' })).toBeVisible();
      await expect(page.getByText('แพ็กเกจนี้ไม่เปิดขายแล้ว กรุณาเลือกแพ็กใหม่')).toBeVisible();
      await expect(page.getByRole('button', { name: 'ยืนยันและสร้างออเดอร์' })).toHaveCount(0);
    } else {
      await expect(page.getByRole('heading', { name: 'ตรวจผู้รับและยอด' })).toBeVisible();
      await expect(page.getByRole('heading', { name: 'Free Fire diamonds' })).toBeVisible();
      await expect(page.getByLabel('UID ผู้เล่น')).toBeVisible();
      await expect(page.getByRole('checkbox')).not.toBeChecked();
      if (scenario === 'price-changed') await expect(page.locator('form .price')).toContainText('99.99');
      await page.reload();
      await expect(page.getByRole('heading', { name: 'ตรวจผู้รับและยอด' })).toBeVisible();
      await page.getByRole('button', { name: 'กลับร้านค้า' }).click();
      await expect(page.getByRole('heading', { name: 'ร้านค้า' })).toBeVisible();
    }
    expect(requests).toEqual([]);
  });
}
