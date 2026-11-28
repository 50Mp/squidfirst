import {expect, test} from '@playwright/test';

test.skip(process.env.SQUID_EXPO_FLOW_PREVIEW !== '1', 'Requires the combined local preview build');

test('Expo preview opens the review order and returns in the same document', async ({page}) => {
  await page.goto('/preview?ui=expo-flow');
  const reviewShortcut = page.getByRole('button', {name: 'เปิดคิวตรวจสลิป', exact: true});
  await expect(reviewShortcut).toBeVisible();
  const tab = page.getByRole('tab', {name: /^ออเดอร์/});
  await expect(tab).toHaveAccessibleName(/รายการ/);
  await page.screenshot({path: 'artifacts/expo-a01/expo-flow-overview-390.png'});
  const documentUrl = page.url().split('#')[0];
  const documentRequests: string[] = [];
  page.on('request', request => {
    if (request.resourceType() === 'document') documentRequests.push(request.url());
  });

  let release!: () => void;
  const waitForRelease = new Promise<void>(resolve => { release = resolve; });
  await page.route('**/admin/v1/orders?**', async route => {
    await waitForRelease;
    await route.continue();
  });
  const skeleton = page.getByRole('status', {name: 'กำลังโหลดออเดอร์'});
  try {
    await reviewShortcut.click();
    await expect(skeleton).toBeVisible();
    await expect(page.getByText('กำลังเตรียมข้อมูลค้นหา...')).toBeVisible();
    await expect(page.getByRole('textbox', {name: 'ค้นหาออเดอร์'})).toBeHidden();
    await expect(page.getByRole('button', {name: 'เลือกทั้งหมด', exact: true})).toBeHidden();
    await expect(page.getByRole('button', {name: /อนุมัติกลุ่ม/})).toBeHidden();
    await expect(skeleton.locator('[data-symbol="progress_activity"]')).toBeVisible();
    await page.setViewportSize({width: 390, height: 1080});
    await page.evaluate(() => document.fonts.ready.then(() => undefined));
    await page.screenshot({path: 'artifacts/expo-a01/b01-loading-390.png'});
  } finally {
    release();
  }
  await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
  await expect(page.getByRole('textbox', {name: 'ค้นหาออเดอร์'})).toBeVisible();
  await expect(skeleton).toBeHidden();
  await page.locator('.order-card-summary').first().click();
  await expect(page.getByRole('heading', {name: 'รายละเอียดออเดอร์', exact: true})).toBeVisible();
  await page.getByRole('button', {name: 'ย้อนกลับ', exact: true}).click();
  await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
  await page.getByRole('navigation', {name: 'เมนูหลัก'}).getByRole('button', {name: 'ภาพรวม', exact: true}).click();
  await expect(reviewShortcut).toBeVisible();
  expect(page.url().split('#')[0]).toBe(documentUrl);
  expect(documentRequests).toEqual([]);
});

test('each preview screen fades in without reloading or remounting the order workspace', async ({page}) => {
  await page.addInitScript(() => {
    const animate = Element.prototype.animate;
    Element.prototype.animate = function (...args: Parameters<Element['animate']>) {
      if (this.tagName === 'MAIN') {
        const root = document.documentElement;
        root.dataset.pageFades = String(Number(root.dataset.pageFades ?? 0) + 1);
      }
      return animate.apply(this, args);
    };
  });
  await page.goto('/preview?ui=expo-flow');
  await expect(page.getByRole('heading', {name:'ภาพรวม', level:1})).toBeVisible();
  const documentRequests: string[] = [];
  page.on('request', request => {
    if (request.resourceType() === 'document') documentRequests.push(request.url());
  });
  async function rows<T>(path: string): Promise<T[]> {
    const response = await page.request.get('/admin/v1' + path);
    expect(response.ok()).toBe(true);
    return (await response.json()).data;
  }
  const [[order], [customer], [product]] = await Promise.all([
    rows<{id:string}>('/orders'),
    rows<{id:string;username:string}>('/customers'),
    rows<{id:string;game_id:string}>('/products?game_id=free-fire'),
  ]);
  const routes = [
    ['/orders', 'ออเดอร์และการจัดส่ง'],
    ['/orders/' + order.id, 'รายละเอียดออเดอร์'],
    ['/orders', 'ออเดอร์และการจัดส่ง'],
    ['/chats', 'ห้องสนทนาล่าสุด'],
    ['/chats/' + customer.id, customer.username],
    ['/customers/' + customer.id, customer.username],
    ['/store', 'จัดการร้าน'],
    ['/store/sources', 'ร้านต้นทาง'],
    ['/store/fx', 'อัตราแลกเปลี่ยน'],
    ['/store/games', 'เกมและโซน'],
    ['/store/products', 'เกมและแพ็กเกจ'],
    ['/store/products?game=' + product.game_id, 'แพ็กเกจขาย'],
    ['/store/products?compare=1', 'เทียบต้นทุนซัพพลายเออร์'],
    ['/store/products?game=' + product.game_id + '&compare=1', 'เทียบต้นทุนซัพพลายเออร์'],
    ['/store/products/new?game=' + product.game_id, 'สร้างแพ็กเกจขาย'],
    ['/store/products/' + product.id + '?game=' + product.game_id, 'ตั้งค่าแพ็กเกจ'],
    ['/store/pricing', 'กำไรเริ่มต้น'],
    ['/store/settings', 'ตั้งค่าร้าน'],
    ['/store/audit', 'กิจกรรมล่าสุด'],
    ['/store/backups', 'สำรองข้อมูล'],
  ] as const;
  const root = page.locator('html');
  for (const [index, [path, heading]] of routes.entries()) {
    await test.step(path, async () => {
      await page.evaluate(route => { location.hash = route; }, path);
      await expect(page.getByRole('heading', {name:heading, level:1, exact:true})).toBeVisible();
      await expect(root).toHaveAttribute('data-page-fades', String(index + 1));
      if (index === 0) await page.locator('.order-workspace').evaluate(el => { el.setAttribute('data-navigation-probe', 'preserved'); });
      if (index === 1 || index === 2) await expect(page.locator('.order-workspace')).toHaveAttribute('data-navigation-probe', 'preserved');
      if (index === 2) {
        await page.getByLabel('กรองสถานะ').selectOption('payment_review');
        await expect(page).toHaveURL(url => {
          const [route, query] = url.hash.slice(1).split('?');
          return route === '/orders' && new URLSearchParams(query).get('status') === 'payment_review';
        });
        await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
        await expect(root).toHaveAttribute('data-page-fades', String(index + 1));
      }
    });
  }
  await page.emulateMedia({reducedMotion:'reduce'});
  await page.evaluate(() => { location.hash = '/store'; });
  await expect(page.getByRole('heading', {name:'จัดการร้าน', level:1, exact:true})).toBeVisible();
  await expect(root).toHaveAttribute('data-page-fades', String(routes.length));
  await page.evaluate(() => { location.hash = '/'; });
  await expect(page.getByRole('heading', {name:'ภาพรวม', level:1, exact:true})).toBeVisible();
  await expect(page.locator('.expo-flow-overview')).toHaveCSS('animation-name', 'none');
  expect(documentRequests).toEqual([]);
});
