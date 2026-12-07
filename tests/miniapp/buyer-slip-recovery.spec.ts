import { expect, test } from '@playwright/test';

for (const temporarilyOffline of [false, true]) {
  test(`buyer refreshes the same rejected order after losing the upload reply (offline read: ${temporarilyOffline})`, async ({ page }) => {
    const id = 'SQ-DEMO-92044';
    const reason = 'ภาพสลิปไม่ชัด กรุณาแนบสลิปที่เห็นเวลาชำระชัดเจน';
    const order = {
      id,
      status: 'issue',
      payment_verified: false,
      slip_issue: { customer_message: reason },
      details: { name: 'Mobile Legends: 2,400 Diamonds', price_usd: '29.99', player: { UID: '894201234', Zone: '2104' } },
      created_at: '2024-10-14T07:32:00Z',
      receipts: [{ id: 'original' }],
    };
    let uploads = 0;
    await page.setViewportSize({ width: 390, height: 844 });
    await page.route('**/auth/me', route => route.fulfill({ json: { user: { id: 'buyer-test', username: 'testbuyer' } } }));
    let failLatestRead = false;
    await page.route(`**/orders/${id}`, route => {
      if (failLatestRead) {
        failLatestRead = false;
        return route.abort('internetdisconnected');
      }
      return route.fulfill({ json: order });
    });
    await page.route(`**/orders/${id}/receipts`, async route => {
      expect(route.request().method()).toBe('POST');
      uploads++;
      order.receipts.push({ id: 'replacement' });
      order.status = 'payment_review';
      failLatestRead = temporarilyOffline;
      await route.abort('internetdisconnected');
    });
    await page.route('**/orders', route => route.fulfill({ json: { data: [{ ...order, ...order.details }] } }));

    await page.goto('/buyer/#orders');
    await page.getByRole('link', { name: 'ดูสถานะ' }).click();
    await expect(page.getByRole('heading', { name: 'สลิปถูกตีกลับ' })).toBeVisible();
    await expect(page.getByText(reason, { exact: true })).toBeVisible();
    await expect(page.getByRole('link', { name: 'กลับไปประวัติคำสั่งซื้อ' })).toHaveAttribute('href', '#orders');
    await page.getByLabel('หลักฐานการชำระเงิน').setInputFiles({
      name: 'replacement.png', mimeType: 'image/png',
      buffer: Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l3sAAAAASUVORK5CYII=', 'base64'),
    });
    await page.getByRole('button', { name: 'ส่งหลักฐาน' }).click();
    if (temporarilyOffline) {
      await expect(page.getByRole('status')).toHaveText('ยังยืนยันผลไม่ได้ กรุณาอัปเดตสถานะก่อนส่งหลักฐานอีกครั้ง');
      await expect(page.getByRole('button', { name: 'ส่งหลักฐาน' })).toBeDisabled();
      await page.getByRole('button', { name: 'อัปเดตสถานะ' }).click();
    }
    await expect(page.getByText('ร้านได้รับหลักฐานแล้ว กรุณารอตรวจสอบรายการเดิม')).toBeVisible();
    await expect(page).toHaveURL(/#orders\/SQ-DEMO-92044$/);
    await expect(page.getByRole('button', { name: 'ส่งหลักฐาน' })).toHaveCount(0);
    expect(uploads).toBe(1);
  });
}
