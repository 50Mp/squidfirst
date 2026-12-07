import {test,expect,type Page} from '@playwright/test';
import {createHmac,randomUUID} from 'node:crypto';

async function open(page:Page){
 const p=new URLSearchParams({auth_date:String(Math.floor(Date.now()/1000)),user:JSON.stringify({id:123}),query_id:randomUUID()});
 const secret=createHmac('sha256','WebAppData').update('123:fake-browser-only').digest();
 p.set('hash',createHmac('sha256',secret).update([...p.entries()].sort(([a],[b])=>a.localeCompare(b)).map(([k,v])=>k+'='+v).join('\n')).digest('hex'));
 await page.route('https://telegram.org/js/**',r=>r.fulfill({contentType:'application/javascript',body:`window.Telegram={WebApp:{initData:${JSON.stringify(p.toString())},ready(){},expand(){},setHeaderColor(){},setBackgroundColor(){}}}`}));
 await page.goto('/admin-app/');await expect(page.locator('main h1')).toBeVisible();
}

test('FX initial failure hides write controls and retry restores the loaded settings',async({page})=>{
 await open(page);let fail=true,writes=0;
 await page.route('**/admin/v1/fx',r=>{if(r.request().method()==='PATCH')writes++;return fail?r.fulfill({status:503,json:{error:'unavailable'}}):r.continue();});
 await page.goto('/admin-app/#/store/fx');await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByRole('button',{name:'บันทึกอัตราแลกเปลี่ยน'})).toHaveCount(0);
 await expect(page.getByRole('radio',{name:'กำหนดเอง',exact:false})).toHaveCount(0);
 expect(writes).toBe(0);fail=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();
 await expect(page.getByRole('radio',{name:'กำหนดเอง',exact:false})).toBeVisible();
 await page.getByRole('radio',{name:'กำหนดเอง',exact:false}).check();await page.getByLabel('เรท LAK ต่อ USD').fill('23123');
 await expect(page.getByRole('button',{name:'บันทึกอัตราแลกเปลี่ยน'})).toBeEnabled();
});

for(const screen of [
 {route:'settings',api:'settings',ready:'เพิ่มบัญชีรับเงิน',empty:''},
 {route:'pricing',api:'settings',ready:'บันทึกกำไรเริ่มต้น',empty:''},
 {route:'audit',api:'audit',ready:'',empty:'ยังไม่มีประวัติในหน้านี้'},
 {route:'backups',api:'backups',ready:'สร้างสำเนาสำรอง',empty:'ยังไม่มีสำเนาสำรอง'},
 {route:'games',api:'games',ready:'',empty:''},
 {route:'products?game=free-fire',api:'products?game_id=free-fire',ready:'เพิ่มแพ็กเกจ',empty:''},
 {route:'sources',api:'sources',ready:'ดึงข้อมูลตอนนี้',empty:''},
])test(screen.route+' initial read failure has retry, no false empty result or writable defaults',async({page})=>{
 // A background refresh from earlier activity can recover the screen before the manual retry click.
 await page.route('**/admin/v1/events?after=*',route=>route.fulfill({json:{data:[],next_cursor:'0'}}));
 await open(page);let fail=true;
 await page.route('**/admin/v1/'+screen.api,r=>fail?r.fulfill({status:503,json:{error:'unavailable'}}):r.continue());
 await page.goto('/admin-app/#/store/'+screen.route);await expect(page.getByRole('alert')).toBeVisible();
 if(screen.empty)await expect(page.getByText(screen.empty,{exact:true})).toHaveCount(0);
 if(screen.ready)for(const button of await page.getByRole('button',{name:screen.ready,exact:true}).all())await expect(button).toBeDisabled();
 fail=false;
 const loaded=page.waitForResponse(response=>response.url().endsWith('/admin/v1/'+screen.api)&&response.ok());
 await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();
 await loaded;
 await expect(page.getByRole('alert')).toHaveCount(0);
 if(screen.ready)await expect(page.getByRole('button',{name:screen.ready,exact:true}).first()).toBeVisible();
});

test('settings refresh failure preserves the draft and blocks writes until recovery',async({page})=>{
 await open(page);let fail=false;
 await page.route('**/admin/v1/settings',r=>fail?r.fulfill({status:503,json:{error:'unavailable'}}):r.continue());
 await page.goto('/admin-app/#/store/settings');await page.getByLabel('คำแนะนำการชำระเงิน').fill('ร่างรับชำระเงิน');
 fail=true;await page.evaluate(()=>window.dispatchEvent(new Event('admin:refresh')));await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByText('กำลังแสดงข้อมูลที่โหลดไว้ก่อนหน้า กรุณาโหลดใหม่ก่อนดำเนินการ')).toBeVisible();
 await expect(page.getByLabel('คำแนะนำการชำระเงิน')).toHaveValue('ร่างรับชำระเงิน');await expect(page.getByRole('button',{name:'บันทึกข้อมูลรับเงิน'})).toBeDisabled();
 fail=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();await expect(page.getByRole('button',{name:'บันทึกข้อมูลรับเงิน'})).toBeEnabled();await expect(page.getByLabel('คำแนะนำการชำระเงิน')).toHaveValue('ร่างรับชำระเงิน');
});

test('E08 keeps the draft and requires review before saving over a newer markup',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'จัดการร้าน',exact:true}).click();
 await page.getByRole('button',{name:/^ราคาขายและกำไร/}).click();
 const markup=page.getByLabel('บวกจากทุน (%)',{exact:true});
 const save=page.getByRole('button',{name:'บันทึกกำไรเริ่มต้น',exact:true});
 const initial=Number(await markup.inputValue());
 await markup.fill('17.25');
 const update=await page.evaluate(async()=>{
  const state=await (await fetch('/admin/v1/settings')).json();
  const csrf=/squid_admin_csrf=([^;]+)/.exec(document.cookie)?.[1]??'';
  return (await fetch('/admin/v1/settings/pricing',{method:'PATCH',headers:{'content-type':'application/json','x-csrf-token':csrf},
   body:JSON.stringify({value:{default_markup_bps:2450},expected_revision:state.pricing.revision,idempotency_key:crypto.randomUUID()})})).status;
 });
 expect(update).toBe(200);
 await page.evaluate(async()=>{
  const pending:Promise<unknown>[]=[];
  window.dispatchEvent(new CustomEvent('admin:refresh',{detail:{waitUntil:(request:Promise<unknown>)=>pending.push(request)}}));
  await Promise.allSettled(pending);
 });
 await expect(markup).toHaveValue('17.25');

 const dismiss=page.waitForEvent('dialog',{timeout:3000}).then(async dialog=>{
  expect(dialog.message()).toContain('24.5%');
  expect(dialog.message()).toContain('17.25%');
  await dialog.dismiss();
 });
 await Promise.all([save.click(),dismiss]);
 expect((await (await page.request.get('/admin/v1/settings')).json()).pricing.value.default_markup_bps).toBe(2450);
 await expect(markup).toHaveValue('17.25');

 const accept=page.waitForEvent('dialog',{timeout:3000}).then(dialog=>dialog.accept());
 await Promise.all([save.click(),accept]);
 const saved=page.getByText('บันทึกเรียบร้อยแล้ว',{exact:true});
 await expect(saved).toBeVisible();
 expect((await (await page.request.get('/admin/v1/settings')).json()).pricing.value.default_markup_bps).toBe(1725);
 await markup.fill(String(initial));
 await save.click();
 await expect(saved).toBeVisible();
});

test('mobile payment and alert settings preserve separate drafts and refresh clean fields',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 await page.goto('/admin-app/#/store/settings');
 const instructions=page.getByLabel('คำแนะนำการชำระเงิน');
 const alerts=page.getByRole('switch',{name:'แจ้งเตือนเมื่อร้านต้นทางดึงข้อมูลไม่สำเร็จ'});
 const initial=(await (await page.request.get('/admin/v1/settings')).json()).alerts.value.enabled;
 const text='ข้อมูลรับชำระเงินสำหรับการทดสอบ';
 await instructions.fill(text);
 const remote=await page.evaluate(async enabled=>{
  const state=await (await fetch('/admin/v1/settings')).json();
  const csrf=/squid_admin_csrf=([^;]+)/.exec(document.cookie)?.[1]??'';
  const result=await fetch('/admin/v1/settings/alerts',{method:'PATCH',headers:{'content-type':'application/json','x-csrf-token':csrf},
   body:JSON.stringify({value:{enabled},expected_revision:state.alerts.revision,idempotency_key:crypto.randomUUID()})});
  window.dispatchEvent(new Event('admin:refresh'));
  return result.status;
 },!initial);
 expect(remote).toBe(200);
 await expect(alerts).toBeChecked({checked:!initial});
 await expect(instructions).toHaveValue(text);
 await alerts.click();
 await page.getByRole('button',{name:'บันทึกข้อมูลรับเงิน'}).click();
 await expect(page.getByRole('status')).toContainText('บันทึกเรียบร้อยแล้ว');
 await expect(alerts).toBeChecked({checked:initial});
 const afterPayment=(await (await page.request.get('/admin/v1/settings')).json());
 expect(afterPayment.payments.value.instructions).toBe(text);
 expect(afterPayment.alerts.value.enabled).toBe(!initial);
 await page.getByRole('button',{name:'บันทึกการแจ้งเตือน'}).click();
 await expect(page.getByRole('status')).toContainText('บันทึกเรียบร้อยแล้ว');
 await page.reload();
 await expect(instructions).toHaveValue(text);
 await expect(alerts).toBeChecked({checked:initial});
});

test('G04 saves a payment draft alongside an independent bank account update and keeps conflicting drafts',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'จัดการร้าน',exact:true}).click();
 await page.getByRole('button',{name:/^บัญชีรับเงินและการแจ้งเตือน/}).click();
 const instructions=page.getByLabel('คำแนะนำการชำระเงิน');
 const save=page.getByRole('button',{name:'บันทึกข้อมูลรับเงิน',exact:true});
 const saved=page.getByText('บันทึกเรียบร้อยแล้ว',{exact:true});
 const csrf=(await page.context().cookies()).find(cookie=>cookie.name==='squid_admin_csrf')!.value;
 const origin=new URL(page.url()).origin;
 async function read(){return (await (await page.request.get('/admin/v1/settings')).json()).payments;}
 async function update(value:{instructions:string;accounts:{bank:string;name:string;number:string}[]}){
  const {revision}=await read();
  const result=await page.request.patch('/admin/v1/settings/payments',{
   headers:{origin,'x-csrf-token':csrf},data:{value,expected_revision:revision,idempotency_key:randomUUID()},
  });
  expect(result.status()).toBe(200);
  await page.evaluate(async()=>{
   const pending:Promise<unknown>[]=[];
   window.dispatchEvent(new CustomEvent('admin:refresh',{detail:{waitUntil:(request:Promise<unknown>)=>pending.push(request)}}));
   await Promise.allSettled(pending);
  });
 }
 const original=(await read()).value;
 const remoteAccounts=[{bank:'Test Bank G04',name:'Test receiver',number:'0000000000'}];
 try{
  await instructions.fill('ร่างคำแนะนำ G04');
  await update({...original,accounts:remoteAccounts});
  await save.click();
  await expect(saved).toBeVisible();
  expect((await read()).value).toEqual({instructions:'ร่างคำแนะนำ G04',accounts:remoteAccounts});
  await expect(page.getByLabel('ธนาคาร',{exact:true})).toHaveValue('Test Bank G04');

  await instructions.fill('ร่างที่แก้พร้อมกัน');
  const remoteChange={instructions:'คำแนะนำที่อีกหน้าต่างบันทึก',accounts:remoteAccounts};
  await update(remoteChange);
  await save.click();
  await expect(page.getByRole('alert')).toBeVisible();
  await expect(instructions).toHaveValue('ร่างที่แก้พร้อมกัน');
  expect((await read()).value).toEqual(remoteChange);
 }finally{await update(original);}
});

test('product editor requires all read dependencies and preserves mappings on a failed refresh',async({page})=>{
 await open(page);const product=(await (await page.request.get('/admin/v1/products')).json()).data[0];let fail=true;
 await page.route('**/admin/v1/catalog?**',r=>fail?r.fulfill({status:503,json:{error:'unavailable'}}):r.continue());
 await page.goto('/admin-app/#/store/products/'+product.id);await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByRole('button',{name:'บันทึกแพ็กเกจ'})).toBeDisabled();await expect(page.getByText('ไม่พบแพ็กเกจในโซนนี้',{exact:true})).toHaveCount(0);
 fail=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();await expect(page.getByRole('button',{name:'บันทึกแพ็กเกจ'})).toBeEnabled();await page.getByLabel('ชื่อแพ็กเกจบนเว็บ').fill('ชื่อฉบับร่าง');
 fail=true;await page.evaluate(()=>window.dispatchEvent(new Event('admin:refresh')));await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByLabel('ชื่อแพ็กเกจบนเว็บ')).toHaveValue('ชื่อฉบับร่าง');await expect(page.locator('.offer-row input:checked')).toHaveCount(product.offer_ids.length);await expect(page.getByRole('button',{name:'บันทึกแพ็กเกจ'})).toBeDisabled();
});

test('FX refresh failure keeps the draft but prevents saving stale settings until retry',async({page})=>{
 await open(page);let fail=false;
 await page.route('**/admin/v1/fx',r=>fail?r.fulfill({status:503,json:{error:'unavailable'}}):r.continue());
 await page.goto('/admin-app/#/store/fx');await page.getByRole('radio',{name:'กำหนดเอง',exact:false}).check();await page.getByLabel('เรท LAK ต่อ USD').fill('23234');
 fail=true;await page.evaluate(()=>window.dispatchEvent(new Event('admin:refresh')));await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByLabel('เรท LAK ต่อ USD')).toHaveValue('23234');await expect(page.getByRole('button',{name:'บันทึกอัตราแลกเปลี่ยน'})).toBeDisabled();
 fail=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();await expect(page.getByRole('alert')).toHaveCount(0);
 await expect(page.getByLabel('เรท LAK ต่อ USD')).toHaveValue('23234');await expect(page.getByRole('button',{name:'บันทึกอัตราแลกเปลี่ยน'})).toBeEnabled();
});

test('E04 recovers a stale rate draft after the server rejects its old revision',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'จัดการร้าน',exact:true}).click();
 await page.getByRole('region',{name:'สถานะซัพพลายเออร์และอัตราแลกเปลี่ยน'}).getByRole('button',{name:/^อัตราแลกเปลี่ยน FX/}).click();
 const initial=(await (await page.request.get('/admin/v1/fx')).json());
 await page.getByRole('radio',{name:/กำหนดเอง/}).check();
 const draft=page.getByLabel('เรท LAK ต่อ USD');
 const save=page.getByRole('button',{name:'บันทึกการตั้งค่า',exact:true});
 await draft.fill('23250');

 let useOldRead=true;
 await page.route('**/admin/v1/fx',route=>{
  const request=route.request();
  if(request.method()==='GET'&&useOldRead)return route.fulfill({json:initial});
  if(request.method()==='PATCH'&&request.postDataJSON().rate==='23250')useOldRead=false;
  return route.continue();
 });
 const remote=await page.evaluate(async revision=>{
  const csrf=/squid_admin_csrf=([^;]+)/.exec(document.cookie)?.[1]??'';
  const response=await fetch('/admin/v1/fx',{method:'PATCH',headers:{'content-type':'application/json','x-csrf-token':csrf},
   body:JSON.stringify({mode:'manual',rate:'24000',revision,idempotency_key:crypto.randomUUID()})});
  return response.status;
 },initial.revision);
 expect(remote).toBe(200);

 const rejected=page.waitForResponse(response=>response.url().endsWith('/admin/v1/fx')&&response.request().method()==='PATCH');
 const confirm=page.waitForEvent('dialog',{timeout:3000}).then(dialog=>dialog.accept());
 await Promise.all([save.click(),confirm]);
 expect((await rejected).status()).toBe(409);
 await expect(page.getByText('ข้อมูลเปลี่ยนแล้ว กรุณาตรวจข้อมูลล่าสุดและลองอีกครั้ง',{exact:true})).toBeVisible();
 await expect(page.locator('.rate-display')).toContainText('24,000');
 await expect(draft).toHaveValue('23250');

 const dismissed=page.waitForEvent('dialog',{timeout:3000}).then(async dialog=>{
  expect(dialog.message()).toContain('24,000');
  expect(dialog.message()).toContain('23250');
  await dialog.dismiss();
 });
 await Promise.all([save.click(),dismissed]);
 await expect(draft).toHaveValue('23250');
 await expect(page.locator('.rate-display')).toContainText('24,000');

 const confirmed=page.waitForEvent('dialog',{timeout:3000}).then(dialog=>dialog.accept());
 await Promise.all([save.click(),confirmed]);
 await expect(page.locator('.rate-display')).toContainText('23,250');
 await expect(save).toBeDisabled();
});

test('customer order read failure is distinct from an empty history and can recover in place',async({page})=>{
 await open(page);const c=(await (await page.request.get('/admin/v1/customers')).json()).data[0];let fail=true;
 await page.route('**/admin/v1/orders?**',r=>fail?r.fulfill({status:503,json:{error:'unavailable'}}):r.continue());
 await page.goto('/admin-app/#/customers/'+c.id);await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByText('ยังไม่มีออเดอร์',{exact:true})).toHaveCount(0);await expect(page.getByText('ไม่มีออเดอร์ที่มีปัญหา',{exact:true})).toHaveCount(0);
 fail=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();await expect(page.locator('.order-row')).not.toHaveCount(0);await expect(page.getByRole('alert')).toHaveCount(0);
 await expect(page.getByRole('heading',{name:c.username,level:1})).toBeVisible();
 await expect(page.locator('.customer-profile').getByText(c.username,{exact:true})).toHaveCount(1);
});

test('PDF receipt download reports a read failure and succeeds on retry',async({page})=>{
 await open(page);let fail=true;
 await page.route('**/admin/v1/orders/browser-order-3',async r=>{const response=await r.fetch(),body=await response.json();body.receipts[0].mime='application/pdf';await r.fulfill({response,json:body});});
 await page.route('**/admin/v1/orders/browser-order-3/receipts/*',r=>fail?r.fulfill({status:503,body:'unavailable'}):r.fulfill({contentType:'application/pdf',body:'%PDF-1.4\n% isolated download fixture\n%%EOF'}));
 await page.goto('/admin-app/#/orders/browser-order-3');await page.getByRole('button',{name:'ดาวน์โหลดสลิป PDF'}).click();await expect(page.getByRole('alert')).toContainText('เปิดสลิปไม่ได้');
 fail=false;const download=page.waitForEvent('download');await page.getByRole('button',{name:'ดาวน์โหลดสลิป PDF'}).click();expect((await download).suggestedFilename()).toBe('payment-receipt.pdf');await expect(page.getByRole('alert')).toHaveCount(0);
});

test('receipt viewer retries an unavailable image and returns focus to the thumbnail',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 let failed=true;
 await page.route(/\/admin\/v1\/orders\/browser-order-3\/receipts\//,route=>
  failed?route.fulfill({status:503,body:'unavailable'}):route.continue());
 await page.goto('/admin-app/#/orders/browser-order-3');
 const thumbnail=page.getByRole('button',{name:/เปิดดูหลักฐานแบบเต็ม/});
 await thumbnail.click();
 const viewer=page.getByRole('dialog',{name:'สลิปชำระเงินขนาดเต็ม'});
 await expect(viewer.getByRole('alert')).toContainText('โหลดรูปสลิปไม่สำเร็จ');
 failed=false;
 await viewer.getByRole('button',{name:'ลองใหม่',exact:true}).click();
 await expect(viewer.getByAltText('สลิปชำระเงินขนาดเต็ม')).toHaveJSProperty('naturalWidth',1);
 await page.keyboard.press('Escape');
 await expect(viewer).toBeHidden();
 await expect(thumbnail).toBeFocused();
});

test('a tall receipt stays readable and scrolls independently of the order',async({page})=>{
 await page.setViewportSize({width:320,height:568});
 await open(page);
 await page.route(/\/admin\/v1\/orders\/browser-order-3\/receipts\//,route=>route.fulfill({
  contentType:'image/svg+xml',
  body:'<svg xmlns="http://www.w3.org/2000/svg" width="590" height="1280"><rect width="590" height="1280" fill="white"/></svg>',
 }));
 await page.goto('/admin-app/#/orders/browser-order-3');
 await page.getByRole('button',{name:/เปิดดูหลักฐานแบบเต็ม/}).click();
 const viewer=page.getByRole('dialog',{name:'สลิปชำระเงินขนาดเต็ม'});
 const image=viewer.getByAltText('สลิปชำระเงินขนาดเต็ม');
 await expect(image).toHaveJSProperty('naturalHeight',1280);
 const scroller=viewer.getByRole('region',{name:'เลื่อนดูรูปสลิปต้นฉบับ'});
 await expect.poll(()=>scroller.evaluate(el=>el.scrollHeight-el.clientHeight)).toBeGreaterThan(0);
 await expect.poll(()=>image.evaluate(el=>el.getBoundingClientRect().width/innerWidth)).toBeGreaterThan(0.75);
 await scroller.focus();
 await page.keyboard.press('End');
 await expect.poll(()=>scroller.evaluate(el=>Math.abs(el.scrollHeight-el.clientHeight-el.scrollTop))).toBeLessThan(2);
 await expect(viewer.getByRole('button',{name:'ปิดสลิป'})).toBeInViewport();
 await expect(viewer.getByText('วันที่ส่งสลิป')).toBeInViewport();
});
