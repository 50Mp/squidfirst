import {expect, test} from '@playwright/test';

test('mobile order detail can retry a failed read and return to the original queue', async ({page}) => {
  test.skip(process.env.SQUID_EXPO_FLOW_PREVIEW !== '1', 'Requires the combined local preview build');
  await page.setViewportSize({width:390,height:1123});
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('button', {name:'เปิดคิวตรวจสลิป', exact:true}).click();
  let unavailable = true;
  await page.route(/\/admin\/v1\/orders\/[^/?]+$/, route => unavailable
    ? route.fulfill({status:503,json:{error:'unavailable'}})
    : route.continue());
  await page.locator('.order-card-summary').first().click();
  const banner = page.getByRole('alert').filter({hasText:'โหลดข้อมูลไม่สำเร็จ'});
  await expect(banner).toBeVisible();
  await expect(banner).not.toContainText('กำลังแสดงข้อมูลที่โหลดไว้ก่อนหน้า');
  await expect(page.getByRole('button',{name:'ย้อนกลับ',exact:true})).toBeVisible();
  await page.evaluate(() => document.fonts.ready.then(() => undefined));
  await page.screenshot({path:'artifacts/expo-a01/b02-read-error-390.png'});

  unavailable = false;
  await banner.getByRole('button',{name:'ลองใหม่',exact:true}).click();
  await expect(banner).toBeHidden();
  await expect(page.getByText('ยอดรวมที่ต้องชำระ')).toBeVisible();

  unavailable = true;
  await page.evaluate(() => window.dispatchEvent(new Event('admin:refresh')));
  await expect(banner).toContainText('กำลังแสดงข้อมูลที่โหลดไว้ก่อนหน้า');
  await expect(page.getByText('ยอดรวมที่ต้องชำระ')).toBeVisible();
  await expect(page.getByRole('button',{name:'ยืนยันรับเงินแล้ว',exact:true})).toBeDisabled();
  await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
  await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
});
