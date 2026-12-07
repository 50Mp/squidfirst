import {expect, test} from '@playwright/test';
import {randomUUID} from 'node:crypto';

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
    ['/store/fx', 'อัตราแลกเปลี่ยน (FX Settings)'],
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
      if (index === 0) {
        await page.locator('.order-workspace').evaluate(el => { el.setAttribute('data-navigation-probe', 'preserved'); });
        await expect(page.locator('.stitch-order-list-topbar .app-monogram')).toHaveText('SQ');
      }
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

test('B01 compares the four Stitch order states using orders stored in the preview database', async ({page}) => {
  await page.setViewportSize({width:390,height:1928});
  const fixtures = [
    ['SQ-98421', 'refunded'], ['SQ-98420', 'processing'],
    ['SQ-98419', 'completed'], ['SQ-98418', 'issue'],
  ] as const;
  await page.route('**/admin/v1/orders?include_mock=true', async route => {
    const response = await route.fetch();
    const listing = await response.json();
    const data = fixtures.map(([id, status]) => {
      const order = listing.data.find((item: {id:string;status:string}) => item.id === id);
      expect(order?.status).toBe(status);
      return order;
    });
    await route.fulfill({response,json:{...listing,data,next_cursor:null}});
  });
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('tab',{name:/^ออเดอร์/}).click();
  const navigation = page.getByRole('navigation',{name:'เมนูหลัก'});
  const ordersTab = navigation.getByRole('button',{name:'ออเดอร์',exact:true});
  await expect(ordersTab).toHaveAttribute('aria-current','page');
  await expect(page.locator('.app-shell > .sidebar')).toHaveCSS('height','56px');
  await expect(ordersTab).toHaveCSS('color','rgb(37, 99, 235)');
  await expect(navigation.locator('.overview-tab-symbol')).toHaveCount(4);
  await expect(navigation.locator('.nav-badge[data-kind="chats"][data-stale="false"]')).toHaveCSS('background-color','rgb(37, 99, 235)');
  await expect(page.locator('.order-card')).toHaveCount(fixtures.length);
  const card = (id:string) => page.locator('.order-card[data-order-id="'+id+'"]');
  await expect(card('SQ-98421').getByRole('button',{name:'ดูใบสำคัญคืนเงิน'})).toBeDisabled();
  await expect(card('SQ-98419').getByRole('button',{name:'ดูประวัติ'})).toBeEnabled();
  await expect(card('SQ-98418').getByRole('button',{name:'แก้ไข UID'})).toBeDisabled();
  for (const id of ['SQ-98420','SQ-98418']) await card(id).getByRole('checkbox').check();
  await page.evaluate(() => document.fonts.ready.then(() => undefined));
  await page.screenshot({path:'artifacts/expo-a01/b01-stitch-comparison-390.png',animations:'disabled'});
});

test('store hub uses the overview tab bar and opens FX and supplier details', async ({page}) => {
  await page.setViewportSize({width:390,height:1502});
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('tab',{name:'จัดการร้าน',exact:true}).click();
  const navigation=page.getByRole('navigation',{name:'เมนูหลัก'});
  const storeTab=navigation.getByRole('button',{name:'จัดการร้าน',exact:true});
  await expect(storeTab).toHaveAttribute('aria-current','page');
  await expect(storeTab.locator('[data-symbol="storefront"]')).toHaveCSS('font-size','24px');
  await expect(page.locator('.app-shell > .sidebar')).toHaveCSS('height','56px');
  await expect(page.locator('.stitch-store-hub-topbar .app-monogram')).toHaveText('SQ');
  const summary=page.getByRole('region',{name:'สถานะซัพพลายเออร์และอัตราแลกเปลี่ยน'});
  const fx=summary.getByRole('button',{name:/อัตราแลกเปลี่ยน FX/});
  const sources=summary.getByRole('button',{name:/สถานะการดึงข้อมูลซัพพลายเออร์/});
  await expect(fx).toContainText('LAK');
  await expect(sources).toBeVisible();
  await page.evaluate(()=>document.fonts.ready.then(()=>undefined));
  await page.screenshot({path:'artifacts/expo-a01/e01-store-overview-tabs-390.png',animations:'disabled'});
  await fx.click();
  await expect(page.getByRole('heading',{name:'อัตราแลกเปลี่ยน (FX Settings)',exact:true})).toBeVisible();
  const activeRate=page.getByRole('complementary',{name:'เรทกำหนดเองที่ใช้งาน'});
  await expect(activeRate).toContainText('22,675.43 LAK');
  await expect(page.getByText('เปิดใช้งานอยู่ (Active Override)',{exact:true})).toBeVisible();
  await page.getByRole('radio',{name:/LFX อัตโนมัติ/}).check();
  await expect(activeRate).toContainText('22,675.43 LAK');
  await expect(page.getByText('เปิดใช้งานอยู่ (Active Override)',{exact:true})).toBeHidden();
  await page.getByRole('radio',{name:/กำหนดเอง/}).check();
  const rateHistory=page.getByRole('list',{name:'ประวัติการปรับเรทล่าสุด'});
  await expect(rateHistory.getByRole('listitem').filter({hasText:'ดึงอัตโนมัติ LFX'})).toContainText('Auto');
  await expect(rateHistory.getByRole('listitem').filter({hasText:'บันทึกเรทกำหนดเอง'})).toContainText('Manual');
  await page.getByLabel('เรท LAK ต่อ USD').fill('23500');
  await expect(page.getByRole('region',{name:'ส่วนต่างจากเรท LFX'})).toContainText('+811.55 LAK/USD');
  await expect(activeRate).toContainText('22,675.43 LAK');
  await page.setViewportSize({width:390,height:2286});
  await expect(navigation).toBeHidden();
  await expect(page.getByRole('button',{name:'ย้อนกลับ',exact:true}).locator('[data-symbol="arrow_back_ios_new"]')).toBeVisible();
  await expect.poll(()=>page.evaluate(()=>{
   const dock=document.querySelector('.fx-save-dock')!.getBoundingClientRect();
   return Math.abs(dock.bottom-innerHeight);
  })).toBeLessThanOrEqual(2);
  await page.evaluate(()=>document.fonts.ready.then(()=>undefined));
  await page.screenshot({path:'artifacts/expo-a01/e04-manual-rate-390.png',animations:'disabled'});
  await page.setViewportSize({width:360,height:640});
  await expect(page.getByRole('button',{name:'บันทึกการตั้งค่า',exact:true})).toBeInViewport();
  await expect(navigation).toBeHidden();
  await page.getByRole('link',{name:'ดูกิจกรรมการเปลี่ยนเรท'}).click();
  await expect(page.getByRole('heading',{name:'กิจกรรมล่าสุด',exact:true})).toBeVisible();
  await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
  await expect(activeRate).toBeVisible();
  await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
  await sources.click();
  await expect(page.getByRole('heading',{name:'ร้านต้นทาง',exact:true})).toBeVisible();
  await expect(page.locator('.stitch-store-hub-topbar .app-monogram')).toHaveText('SQ');
  await expect(storeTab).toHaveAttribute('aria-current','page');
  await expect(page.getByRole('button',{name:'รีเฟรชข้อมูล',exact:true})).toBeHidden();
  await expect(page.getByRole('button',{name:'รีเฟรช',exact:true})).toBeVisible();
  await expect.poll(()=>navigation.locator('[data-symbol]').evaluateAll(icons=>icons.map(icon=>icon.getAttribute('data-symbol'))))
    .toEqual(['dashboard','receipt_long','chat','storefront']);
  await page.setViewportSize({width:390,height:844});
  await page.evaluate(()=>document.fonts.ready.then(()=>undefined));
  await page.screenshot({path:'artifacts/expo-a01/e05-suppliers-mobile-390.png',animations:'disabled'});
  await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
  await expect(storeTab).toHaveAttribute('aria-current','page');
});

test('E05 excludes a disabled supplier from the real storefront quote and restores the cheapest route when enabled', async ({page})=>{
  await page.route('https://telegram.org/js/**',route=>route.fulfill({
    contentType:'application/javascript',
    body:`window.Telegram={WebApp:{ready(){},expand(){},isVersionAtLeast(){return false},showConfirm(){throw new Error('WebAppMethodUnsupported')}}}`,
  }));
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('tab',{name:'จัดการร้าน',exact:true}).click();
  await page.setViewportSize({width:1280,height:900});
  await page.getByRole('region',{name:'สถานะซัพพลายเออร์และอัตราแลกเปลี่ยน'})
    .getByRole('button',{name:/สถานะการดึงข้อมูลซัพพลายเออร์/}).click();
  const table=page.getByRole('table',{name:'รายชื่อซัพพลายเออร์'});
  const details=page.getByRole('complementary',{name:'รายละเอียดซัพพลายเออร์'});
  const toggle=details.getByRole('switch',{name:'ใช้ร้านนี้เลือกต้นทุน'});
  const pickGGXG=table.getByRole('button',{name:'ตรวจสอบ GGXG Store',exact:true});
  const pickJorJee=table.getByRole('button',{name:'ตรวจสอบ JorJee Game Store',exact:true});

  async function confirmDisable(accept:boolean){
    const confirmation=page.waitForEvent('dialog').then(dialog=>accept?dialog.accept():dialog.dismiss());
    await Promise.all([toggle.click(),confirmation]);
  }

  type Offer={source_id:string;game_id:string;zone:string;price:number};
  type Quote={available:boolean;source_id?:string;cost_lak?:number;details?:{price_usd:string}};
  async function catalogProduct(){
    const response=await page.request.get('/admin/v1/products?game_id=free-fire');
    expect(response.ok()).toBe(true);
    const {data}=await response.json() as {data:{id:string;name:string;zone:string;offers:Offer[];preview:Quote}[]};
    const product=data.find(item=>item.name==='1,080 + 108 Diamonds'&&item.zone==='th');
    expect(product).toBeDefined();
    return product!;
  }
  async function storefrontProduct(id:string){
    const response=await page.request.get('/shop/products');
    expect(response.ok()).toBe(true);
    const {data}=await response.json() as {data:{id:string;zone:string;price_usd:string}[]};
    return data.find(item=>item.id===id);
  }

  const product=await catalogProduct();
  const original=product.preview;
  const fallback=product.offers.find(offer=>offer.source_id==='jorjee');
  expect(original).toMatchObject({available:true,source_id:'ggxg'});
  expect(fallback).toMatchObject({game_id:'free-fire',zone:'th'});
  expect(fallback!.price).toBeGreaterThan(original.cost_lak!);
  expect(await storefrontProduct(product.id)).toMatchObject({zone:'th',price_usd:original.details!.price_usd});

  await pickGGXG.click();
  await expect(toggle).toBeChecked();
  await confirmDisable(false);
  await expect(toggle).toBeChecked();
  expect((await catalogProduct()).preview.source_id).toBe('ggxg');
  await confirmDisable(true);
  await expect(toggle).not.toBeChecked();
  const next=(await catalogProduct()).preview;
  expect(next).toMatchObject({available:true,source_id:'jorjee',cost_lak:fallback!.price});
  expect(Number(next.details!.price_usd)).toBeGreaterThan(Number(original.details!.price_usd));
  expect(await storefrontProduct(product.id)).toMatchObject({zone:'th',price_usd:next.details!.price_usd});

  await pickJorJee.click();
  await expect(toggle).toBeChecked();
  await confirmDisable(true);
  await expect(toggle).not.toBeChecked();
  expect((await catalogProduct()).preview.available).toBe(false);
  expect(await storefrontProduct(product.id)).toBeUndefined();

  await toggle.click();
  await expect(toggle).toBeChecked();
  await pickGGXG.click();
  await toggle.click();
  await expect(toggle).toBeChecked();
  expect((await catalogProduct()).preview).toMatchObject({source_id:'ggxg',cost_lak:original.cost_lak});
  expect(await storefrontProduct(product.id)).toMatchObject({zone:'th',price_usd:original.details!.price_usd});
});

test('E04 and E05 preserve checkout snapshots when the supplier and exchange rate change',async({page,request})=>{
  await page.goto('/preview?ui=expo-flow');
  const origin=new URL(page.url()).origin;
  const csrf=(await page.context().cookies()).find(cookie=>cookie.name==='squid_admin_csrf')!.value;
  const adminHeaders={origin,'x-csrf-token':csrf};
  const registration=await request.post('/auth/register',{headers:{origin},data:{username:'snapshot_'+randomUUID().slice(0,8),password:randomUUID()}});
  expect(registration.ok()).toBe(true);

  type ShopProduct={id:string;name:string;zone:string;price_usd:string;required_fields:string[]};
  async function shopProduct(id?:string){
    const response=await request.get('/shop/products');
    expect(response.ok()).toBe(true);
    const {data}=await response.json() as {data:ShopProduct[]};
    const item=data.find(product=>id?product.id===id:product.name==='1,080 + 108 Diamonds'&&product.zone==='th');
    expect(item).toBeDefined();
    return item!;
  }
  async function orderDetails(id:string){
    const response=await page.request.get('/admin/v1/orders/'+id);
    expect(response.ok()).toBe(true);
    const order=await response.json();
    return {status:order.status,details:order.details,internal:order.internal};
  }
  async function setGGXG(enabled:boolean){
    const {data}=await (await page.request.get('/admin/v1/sources')).json() as {data:{id:string;revision:number}[]};
    const response=await page.request.patch('/admin/v1/sources/ggxg',{headers:adminHeaders,data:{enabled,expected_revision:data.find(source=>source.id==='ggxg')!.revision,idempotency_key:randomUUID()}});
    expect(response.ok()).toBe(true);
  }
  async function setRate(rate:string){
    const {revision}=await (await page.request.get('/admin/v1/fx')).json();
    const response=await page.request.patch('/admin/v1/fx',{headers:adminHeaders,data:{mode:'manual',rate,revision,idempotency_key:randomUUID()}});
    expect(response.ok()).toBe(true);
  }

  const originalPrice=await shopProduct();
  const player=Object.fromEntries(originalPrice.required_fields.map((field,index)=>[field,String(1010101010+index)]));
  const submit=(price:string,idempotencyKey=randomUUID())=>request.post('/orders',{
    headers:{origin,'idempotency-key':idempotencyKey},data:{product_id:originalPrice.id,player,expected_price_usd:price},
  });
  const originalKey=randomUUID();
  const first=await submit(originalPrice.price_usd,originalKey);
  expect(first.status()).toBe(201);
  const original=await first.json();
  const originalDetails=await orderDetails(original.id);
  expect(originalDetails).toMatchObject({status:'awaiting_payment',details:{price_usd:originalPrice.price_usd,zone:'th'},internal:{source_id:'ggxg',lak_per_usd:'22675.43'}});

  const newRate='21000';
  await setGGXG(false);
  try{
    await setRate(newRate);
    const currentPrice=await shopProduct(originalPrice.id);
    expect(Number(currentPrice.price_usd)).toBeGreaterThan(Number(originalPrice.price_usd));
    expect((await submit(originalPrice.price_usd)).status()).toBe(409);
    const second=await submit(currentPrice.price_usd);
    expect(second.status()).toBe(201);
    const latest=await second.json();
    expect(latest.id).not.toBe(original.id);
    expect(await orderDetails(latest.id)).toMatchObject({status:'awaiting_payment',details:{price_usd:currentPrice.price_usd,zone:'th'},internal:{source_id:'jorjee',lak_per_usd:newRate}});

    const replay=await submit(originalPrice.price_usd,originalKey);
    expect(replay.status()).toBe(201);
    expect((await replay.json()).id).toBe(original.id);
    expect(await orderDetails(original.id)).toEqual(originalDetails);
    const buyerRead=await request.get('/orders/'+original.id);
    expect(buyerRead.ok()).toBe(true);
    expect((await buyerRead.json()).details).toEqual(original.details);
  }finally{
    await setRate(originalDetails.internal.lak_per_usd);
    await setGGXG(true);
  }
});

test('G02 records supplier and FX changes, filters both scopes and returns to the entry screen',async({page})=>{
  await page.route('https://telegram.org/js/**',route=>route.fulfill({
    contentType:'application/javascript',
    body:`window.Telegram={WebApp:{ready(){},expand(){}}}`,
  }));
  page.on('dialog',dialog=>dialog.accept());
  await page.setViewportSize({width:390,height:1079});
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('tab',{name:'จัดการร้าน',exact:true}).click();
  const summary=page.getByRole('region',{name:'สถานะซัพพลายเออร์และอัตราแลกเปลี่ยน'});
  const openSuppliers=summary.getByRole('button',{name:/สถานะการดึงข้อมูลซัพพลายเออร์/});
  const openFX=summary.getByRole('button',{name:/อัตราแลกเปลี่ยน FX/});
  const back=page.getByRole('button',{name:'ย้อนกลับ',exact:true});

  await openSuppliers.click();
  const ggxg=page.locator('.source-settings .panel').filter({has:page.getByRole('heading',{name:'GGXG Store',exact:true})});
  const toggle=ggxg.getByRole('switch',{name:'ใช้ร้านนี้เลือกต้นทุน'});
  await expect(toggle).toBeChecked();
  await toggle.click();
  await expect(toggle).not.toBeChecked();
  await back.click();

  await openFX.click();
  const rate=page.getByLabel('เรท LAK ต่อ USD');
  const originalRate=await rate.inputValue();
  const newRate=originalRate==='23123'?'23234':'23123';
  const save=page.getByRole('button',{name:'บันทึกการตั้งค่า',exact:true});
  await rate.fill(newRate);
  await save.click();
  await expect(page.getByText('บันทึกเรทแล้ว ออเดอร์เดิมยังใช้เรทเดิม')).toBeVisible();
  const fx=await (await page.request.get('/admin/v1/fx')).json();
  expect(fx.rate.lak_per_usd).toBe(newRate);

  await page.getByRole('link',{name:'ดูกิจกรรมการเปลี่ยนเรท'}).click();
  const filter=page.getByRole('group',{name:'ประเภทกิจกรรม'});
  const activities=page.getByRole('list',{name:'ประวัติกิจกรรม'});
  const fxFilter=filter.getByRole('button',{name:'อัตราแลกเปลี่ยน',exact:true});
  const pricing=filter.getByRole('button',{name:'อัปเดตราคา/ต้นทุน',exact:true});
  await expect(fxFilter).toHaveAttribute('aria-pressed','true');
  await expect(activities.getByRole('listitem').first()).toContainText('เปลี่ยนอัตราแลกเปลี่ยน');
  await expect(activities).not.toContainText('เปลี่ยนสถานะร้านต้นทาง');
  await pricing.click();
  await expect(page).toHaveURL(/#\/store\/audit\?category=pricing&from=fx$/);
  await expect(activities).toContainText('เปลี่ยนสถานะร้านต้นทาง');
  await expect(activities).toContainText('เปลี่ยนอัตราแลกเปลี่ยน');
  const {data}=await (await page.request.get('/admin/v1/audit?category=pricing')).json();
  expect(data.find((entry:{action:string;entity_id:string})=>entry.action==='source.toggle'&&entry.entity_id==='ggxg')).toMatchObject({
    channel:'miniapp',before_data:{enabled:true},after_data:{enabled:false},
  });
  expect(data.find((entry:{action:string})=>entry.action==='fx.select')).toMatchObject({channel:'miniapp',entity_id:fx.rate.id,after_data:{mode:'manual'}});
  await back.click();
  await expect(page).toHaveURL(/#\/store\/fx$/);
  await expect(rate).toHaveValue(newRate);
  await rate.fill(originalRate);
  await save.click();
  await expect(page.getByText('บันทึกเรทแล้ว ออเดอร์เดิมยังใช้เรทเดิม')).toBeVisible();
  await back.click();

  await page.getByRole('button',{name:/^ประวัติการจัดการร้าน/}).click();
  await expect(page).toHaveURL(/#\/store\/audit$/);
  await expect(activities).toContainText('เปลี่ยนสถานะร้านต้นทาง');
  await back.click();
  await expect(page).toHaveURL(/#\/store$/);
  await openSuppliers.click();
  await toggle.click();
  await expect(toggle).toBeChecked();
});

test('G03 creates one encrypted backup and displays it after retrying a lost response',async({page})=>{
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('tab',{name:'จัดการร้าน',exact:true}).click();
  await page.getByRole('button',{name:/^สำรองข้อมูล/}).click();
  await expect(page.getByRole('heading',{name:'สำรองข้อมูล',exact:true})).toBeVisible();
  const completed=page.getByText('สำรองสำเร็จ',{exact:true});
  await expect(completed).toHaveCount(1);

  let release!:()=>void;
  const beforeCreate=new Promise<void>(resolve=>{release=resolve;});
  let originalId:string|undefined;
  await page.route('**/admin/v1/backups',async route=>{
    if(route.request().method()!=='POST'||originalId)return route.continue();
    await beforeCreate;
    const response=await route.fetch();
    expect(response.status()).toBe(202);
    originalId=(await response.json()).id;
    await route.abort('failed');
  });
  const create=page.getByRole('button',{name:'สร้างสำเนาสำรอง',exact:true});
  const posted=page.waitForRequest(request=>request.method()==='POST'&&request.url().endsWith('/admin/v1/backups'));
  try{
    await create.click();
    await posted;
    await expect(create).toBeDisabled();
  }finally{release();}
  await expect(page.getByRole('alert')).toBeVisible();
  const accepted=page.waitForResponse(response=>response.request().method()==='POST'&&response.url().endsWith('/admin/v1/backups'));
  await create.click();
  const response=await accepted;
  expect(response.status()).toBe(202);
  const {id}=await response.json();
  expect(id).toBe(originalId);
  await expect(completed).toHaveCount(2);
  const {data}=await (await page.request.get('/admin/v1/backups')).json();
  expect(data).toHaveLength(2);
  expect(data.find((job:{id:string})=>job.id===id)).toMatchObject({status:'completed',manifest:{receipt_count:1}});
  await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
  await expect(page).toHaveURL(/#\/store$/);
});

test('G03 distinguishes queued, running, failed and expired backups',async({page})=>{
  await page.route('**/admin/v1/backups',route=>route.fulfill({json:{configured:true,data:[
    {id:'queued',status:'queued',created_at:'2026-11-29T05:30:00Z'},
    {id:'running',status:'running',created_at:'2026-11-29T05:31:00Z'},
    {id:'failed',status:'failed',created_at:'2026-11-29T05:32:00Z'},
    {id:'expired',status:'expired',created_at:'2026-11-29T05:33:00Z'},
  ]}}));
  await page.goto('/preview?ui=expo-flow');
  await page.getByRole('tab',{name:'จัดการร้าน',exact:true}).click();
  await page.getByRole('button',{name:/^สำรองข้อมูล/}).click();
  for(const status of ['รอสำรอง','กำลังสำรอง','ไม่สำเร็จ','หมดอายุ']){
    await expect(page.getByText(status,{exact:true})).toHaveCount(1);
  }
});

test('buyer checkout, manual payment review, and fulfillment stay in sync',async({page,browser})=>{
  await page.route('https://telegram.org/js/**',route=>route.fulfill({
    contentType:'application/javascript',body:`window.Telegram={WebApp:{ready(){},expand(){}}}`,
  }));
  await page.goto('/preview?ui=expo-flow');
  const origin=new URL(page.url()).origin;
  await page.getByRole('tab',{name:'จัดการร้าน',exact:true}).click();
  await page.getByRole('button',{name:/^บัญชีรับเงินและการแจ้งเตือน/}).click();
  const instructions=page.getByLabel('คำแนะนำการชำระเงิน');
  const number=page.getByLabel('เลขบัญชี',{exact:true});
  const save=page.getByRole('button',{name:'บันทึกข้อมูลรับเงิน',exact:true});
  const original={instructions:await instructions.inputValue(),number:await number.inputValue()};
  const saved=page.getByText('บันทึกเรียบร้อยแล้ว',{exact:true});

  const buyer=await browser.newContext({baseURL:origin,viewport:{width:390,height:844}});
  try{
    await instructions.fill('คำแนะนำรับชำระ G04 สำหรับทดสอบ');
    await number.fill('0000000001');
    await save.click();
    await expect(saved).toBeVisible();

    const registration=await buyer.request.post('/auth/register',{headers:{origin},data:{username:'g04_'+randomUUID().slice(0,8),password:randomUUID()}});
    expect(registration.ok()).toBe(true);
    const {data}=await (await buyer.request.get('/shop/products')).json();
    const product=data.find((item:{game_id:string;zone:string})=>item.game_id==='free-fire'&&item.zone==='th');
    const player=Object.fromEntries(product.required_fields.map((field:string,index:number)=>[field,String(1010101010+index)]));
    const response=await buyer.request.post('/orders',{headers:{origin,'idempotency-key':randomUUID()},data:{product_id:product.id,expected_price_usd:product.price_usd,player}});
    expect(response.status()).toBe(201);
    const {id}=await response.json();
    const checkout=await buyer.newPage();
    await checkout.goto('/buyer/#orders/'+id);
    await expect(checkout.getByRole('heading',{name:'บัญชีรับโอน',exact:true})).toBeVisible();
    await expect(checkout.getByText('คำแนะนำรับชำระ G04 สำหรับทดสอบ',{exact:true})).toBeVisible();
    await expect(checkout.getByRole('listitem').filter({hasText:'0000000001'})).toBeVisible();
    await expect(checkout.getByRole('button',{name:'ส่งหลักฐาน',exact:true})).toBeVisible();

    await number.fill('0000000002');
    await save.click();
    await expect(saved).toBeVisible();
    await checkout.getByRole('button',{name:'อัปเดตสถานะ',exact:true}).click();
    await expect(checkout.getByRole('listitem').filter({hasText:'0000000002'})).toBeVisible();
    await expect(checkout.getByText(/0000000001/)).toHaveCount(0);

    const fixture=await buyer.newPage();
    await fixture.setViewportSize({width:360,height:170});
    await fixture.setContent('<body style="font:20px sans-serif;padding:16px"><h2>MOCK PAYMENT SLIP</h2><p>Demo only · No money transferred</p></body>');
    const mockSlip=await fixture.screenshot();
    await fixture.getByRole('heading').evaluate(heading=>{heading.textContent='MOCK REPLACEMENT SLIP';});
    const replacementSlip=await fixture.screenshot();
    await fixture.close();
    await checkout.getByLabel('หลักฐานการชำระเงิน').setInputFiles({name:'mock-payment-slip.png',mimeType:'image/png',buffer:mockSlip});
    await checkout.getByRole('button',{name:'ส่งหลักฐาน',exact:true}).click();
    await expect(checkout.getByText('ร้านได้รับหลักฐานแล้ว กรุณารอตรวจสอบรายการเดิม',{exact:true})).toBeVisible();
    await expect(checkout.getByRole('heading',{name:'บัญชีรับโอน',exact:true})).toHaveCount(0);

    await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'ภาพรวม',exact:true}).click();
    await page.getByRole('button',{name:'เปิดคิวตรวจสลิป',exact:true}).click();
    await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
    const orderCard=page.locator('.order-card[data-order-id="'+id+'"]');
    await orderCard.locator('.order-card-summary').click();
    const thumbnail=page.getByAltText('สลิปชำระเงินของออเดอร์');
    await expect(thumbnail).toBeVisible();
    await thumbnail.click();
    await expect(page.getByRole('dialog',{name:'สลิปชำระเงินขนาดเต็ม'})).toBeVisible();
    const detailUrl='/admin/v1/orders/'+id;
    const detail=await (await page.request.get(detailUrl)).json();
    expect(detail).toMatchObject({status:'payment_review',payment_verified:false,receipts:[{mime:'image/png'}]});
    const stored=await page.request.get(detail.receipts[0].url);
    expect(stored.ok()).toBe(true);
    expect(await stored.body()).toEqual(mockSlip);

    await page.getByRole('button',{name:'ปิดสลิป',exact:true}).click();
    await page.getByRole('button',{name:'พบปัญหา',exact:true}).click();
    const issueSheet=page.getByRole('dialog',{name:'แจ้งปัญหาสลิป'});
    const message=issueSheet.getByLabel('ข้อความแจ้งเตือนลูกค้า');
    const requestReplacement=issueSheet.getByRole('button',{name:'ขอส่งสลิปใหม่',exact:true});
    for(const [label,preset] of [
      [ 'ภาพไม่ชัด', 'ภาพสลิปที่แนบมาไม่ชัดเจน' ],
      [ 'สลิปซ้ำ', 'สลิปการโอนนี้เคยถูกใช้งานไปแล้ว' ],
      [ 'บัญชีผู้รับไม่ตรง', 'กรุณาตรวจสอบบัญชีผู้รับ' ],
      [ 'ยอดไม่ตรง', 'ยอดโอนไม่ตรงกับยอดคำสั่งซื้อ' ],
    ]){
      await issueSheet.getByRole('radio',{name:new RegExp(label)}).check();
      await expect(message).toHaveValue(new RegExp('^'+preset));
      await expect(requestReplacement).toBeEnabled();
    }
    await issueSheet.getByRole('radio',{name:/อื่น ๆ/}).check();
    await expect(message).toHaveValue('');
    await expect(requestReplacement).toBeDisabled();
    await issueSheet.getByRole('button',{name:'ยกเลิก',exact:true}).click();
    await expect(issueSheet).toBeHidden();
    expect((await (await page.request.get(detailUrl)).json()).status).toBe('payment_review');

    await page.getByRole('button',{name:'พบปัญหา',exact:true}).click();
    const publicNotice='รูปสลิปอ่านเวลาโอนไม่ได้ กรุณาส่งรูปใหม่';
    const privateNote='ทดสอบบันทึกภายในสำหรับแอดมิน';
    await issueSheet.getByRole('radio',{name:/ภาพไม่ชัด/}).check();
    await message.fill(publicNotice);
    await issueSheet.getByLabel(/บันทึกภายใน/).fill(privateNote);
    await requestReplacement.click();
    await expect(issueSheet).toBeHidden();
    await expect(page.locator('.slip-issue-summary')).toContainText(publicNotice);
    const flagged=await (await page.request.get(detailUrl)).json();
    expect(flagged).toMatchObject({status:'issue',payment_verified:false,slip_issue:{reason:'blurry_slip',customer_message:publicNotice}});
    expect(flagged.messages).toContainEqual(expect.objectContaining({visibility:'internal',text:privateNote}));

    await checkout.getByRole('button',{name:'อัปเดตสถานะ',exact:true}).click();
    await expect(checkout.getByText('สถานะออเดอร์: พบปัญหา',{exact:true})).toBeVisible();
    await expect(checkout.getByText(publicNotice,{exact:true})).toBeVisible();
    await expect(checkout.getByText(privateNote,{exact:true})).toHaveCount(0);
    const chat=await (await buyer.request.get('/chat')).json();
    expect(chat.messages).toContainEqual(expect.objectContaining({text:publicNotice}));
    expect(JSON.stringify(chat)).not.toContain(privateNote);

    await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
    await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
    await expect(orderCard).toHaveCount(0);

    await checkout.getByLabel('หลักฐานการชำระเงิน').setInputFiles({name:'mock-replacement-slip.png',mimeType:'image/png',buffer:replacementSlip});
    await checkout.getByRole('button',{name:'ส่งหลักฐาน',exact:true}).click();
    await expect(checkout.getByText('ร้านได้รับหลักฐานแล้ว กรุณารอตรวจสอบรายการเดิม',{exact:true})).toBeVisible();
    await expect(checkout.getByText(publicNotice,{exact:true})).toHaveCount(0);

    await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'ภาพรวม',exact:true}).click();
    await page.getByRole('button',{name:'เปิดคิวตรวจสลิป',exact:true}).click();
    await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
    await orderCard.locator('.order-card-summary').click();
    const resubmitted=await (await page.request.get(detailUrl)).json();
    expect(resubmitted).toMatchObject({status:'payment_review',payment_verified:false,slip_issue:null});
    expect(resubmitted.receipts).toHaveLength(2);
    expect(resubmitted.receipts[1].url).toBe(detail.receipts[0].url);
    const replacement=await page.request.get(resubmitted.receipts[0].url);
    expect(replacement.ok()).toBe(true);
    expect(await replacement.body()).toEqual(replacementSlip);
    await expect(thumbnail).toHaveCount(2);
    await thumbnail.first().click();
    await expect(page.getByRole('dialog',{name:'สลิปชำระเงินขนาดเต็ม'})).toBeVisible();
    await page.getByRole('button',{name:'ปิดสลิป',exact:true}).click();
    await page.getByRole('button',{name:'ยืนยันรับเงินแล้ว',exact:true}).click();
    await expect(page.getByRole('button',{name:'รับงาน',exact:true})).toBeVisible();
    const verified=await (await page.request.get(detailUrl)).json();
    expect(verified).toMatchObject({status:'paid',payment_verified:true});
    expect(verified.details.price_usd).toBe(detail.details.price_usd);
    await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
    await expect(page.getByLabel('กรองสถานะ')).toHaveValue('payment_review');
    await expect(orderCard).toHaveCount(0);

    await checkout.getByRole('button',{name:'อัปเดตสถานะ',exact:true}).click();
    await expect(checkout.getByText('สถานะออเดอร์: ชำระแล้ว',{exact:true})).toBeVisible();
    await expect(checkout.getByText('การชำระเงิน: ยืนยันแล้ว',{exact:true})).toBeVisible();
    await expect(checkout.getByRole('button',{name:'ส่งหลักฐาน',exact:true})).toHaveCount(0);

    await page.getByLabel('กรองสถานะ').selectOption('paid');
    await orderCard.locator('.order-card-summary').click();
    for(const [action,status,buyerStatus] of [
      ['รับงาน','accepted','รับรายการแล้ว'],
      ['เริ่มเติม','processing','กำลังเติม'],
      ['เติมสำเร็จ','completed','ส่งมอบสำเร็จ'],
    ]){
      const button=page.getByRole('button',{name:action,exact:true});
      if(status==='completed'){
        const confirmation=page.waitForEvent('dialog').then(dialog=>dialog.accept());
        await Promise.all([button.click(),confirmation]);
      }else await button.click();
      await expect.poll(async()=>(await (await page.request.get(detailUrl)).json()).status).toBe(status);
      await checkout.getByRole('button',{name:'อัปเดตสถานะ',exact:true}).click();
      await expect(checkout.getByText('สถานะออเดอร์: '+buyerStatus,{exact:true})).toBeVisible();
    }
    const done=await (await page.request.get(detailUrl)).json();
    expect(done).toMatchObject({status:'completed',payment_verified:true,details:{price_usd:detail.details.price_usd}});
  }finally{
    await buyer.close();
    await page.goto('/admin-app/?design_preview=1&ui=expo-flow#/store/settings');
    await instructions.fill(original.instructions);
    await number.fill(original.number);
    if(await save.isEnabled()){
      await save.click();
      await expect(saved).toBeVisible();
    }
  }
});
