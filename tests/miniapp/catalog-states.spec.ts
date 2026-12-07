import {test,expect,type Page} from '@playwright/test';
import {createHmac,randomUUID} from 'node:crypto';
async function open(page:Page){
 const fields=new URLSearchParams({auth_date:String(Math.floor(Date.now()/1000)),user:JSON.stringify({id:123}),query_id:randomUUID()});
 const secret=createHmac('sha256','WebAppData').update('123:fake-browser-only').digest();fields.set('hash',createHmac('sha256',secret).update([...fields.entries()].sort(([a],[b])=>a.localeCompare(b)).map(([k,v])=>k+'='+v).join('\n')).digest('hex'));
 await page.route('https://telegram.org/js/**',r=>r.fulfill({contentType:'application/javascript',body:`window.Telegram={WebApp:{initData:${JSON.stringify(fields.toString())},ready(){},expand(){},setHeaderColor(){},setBackgroundColor(){}}}`}));
 await page.goto('/admin-app/');await expect(page.locator('main h1')).toBeVisible();
}
for(const width of [390,1440])test('empty sellable-game catalog is explicit and retry distinguishes a failed read at '+width,async({page})=>{
 // Keep a background refresh from recovering the catalog before the manual retry.
 await page.route('**/admin/v1/events?after=*',route=>route.fulfill({json:{data:[],next_cursor:'0'}}));
 await page.setViewportSize({width,height:900});await open(page);let fail=true;
 await page.route('**/admin/v1/products?game_id=free-fire',r=>r.fulfill(fail?{status:503,json:{error:'unavailable'}}:{json:{data:[]}}));
 await page.goto('/admin-app/#/store/products?game=free-fire');await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByText('ยังไม่มีแพ็กเกจขายในเกมนี้',{exact:true})).toHaveCount(0);
 fail=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();await expect(page.getByText('ยังไม่มีแพ็กเกจขายในเกมนี้',{exact:true})).toBeVisible();await expect(page.getByRole('button',{name:'เพิ่มแพ็กเกจ',exact:true})).toBeEnabled();
});
test('empty source-only game catalog offers a useful state after a successful read',async({page})=>{
 await page.setViewportSize({width:390,height:844});await open(page);
 await page.route('**/admin/v1/games',r=>r.fulfill({json:{data:[{id:'source-empty',name:'Source game',required_fields:null,zones:[]}]}}));
 await page.route('**/admin/v1/catalog?game_id=source-empty',r=>r.fulfill({json:{data:[]}}));
 await page.goto('/admin-app/#/store/products?game=source-empty');await expect(page.getByText('ยังไม่มีแพ็กเกจต้นทาง',{exact:true})).toBeVisible();
 await page.screenshot({path:'artifacts/continuation-20261124/catalog-source-empty.png'});
});
test('source-only empty state never hides a failed refresh of game metadata',async({page})=>{
 await page.setViewportSize({width:390,height:844});await open(page);let failGames=false;
 await page.route('**/admin/v1/games',r=>r.fulfill(failGames?{status:503,json:{error:'unavailable'}}:{json:{data:[{id:'source-empty',name:'Source game',required_fields:null,zones:[]}]}}));
 await page.route('**/admin/v1/catalog?game_id=source-empty',r=>r.fulfill({json:{data:[]}}));
 await page.goto('/admin-app/#/store/products?game=source-empty');await expect(page.getByText('ยังไม่มีแพ็กเกจต้นทาง',{exact:true})).toBeVisible();
 failGames=true;await page.evaluate(()=>window.dispatchEvent(new Event('admin:refresh')));await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByText('ยังไม่มีแพ็กเกจต้นทาง',{exact:true})).toHaveCount(0);
 failGames=false;await page.getByRole('button',{name:'ลองโหลดอีกครั้ง'}).click();await expect(page.getByRole('alert')).toHaveCount(0);await expect(page.getByText('ยังไม่มีแพ็กเกจต้นทาง',{exact:true})).toBeVisible();
});
test('mobile catalog keeps TH and ID packages separate and search combines with zone',async({page})=>{
 await page.setViewportSize({width:390,height:844});await open(page);const original=(await (await page.request.get('/admin/v1/products')).json()).data[0];
 const product=(id:string,name:string,zone:string,game_id='free-fire')=>({...original,id,name,zone,game_id});
 await page.route('**/admin/v1/products?game_id=free-fire',r=>r.fulfill({json:{data:[product('test-th','TH Diamonds','th'),product('test-id','ID Diamonds','id'),product('test-other','Other game','th','mobile-legends-bang-bang')]}}));
 await page.goto('/admin-app/#/store/products?game=free-fire');await expect(page.locator('.mobile-product-card')).toHaveCount(2);await expect(page.getByRole('heading',{name:'Other game',exact:true})).toHaveCount(0);
 await page.getByRole('button',{name:'TH',exact:true}).click();await expect(page.locator('.mobile-product-card')).toHaveCount(1);await expect(page.getByRole('heading',{name:'TH Diamonds',exact:true})).toBeVisible();
 await page.getByLabel('ค้นหาแพ็กเกจ').fill('ID Diamonds');await expect(page.locator('.mobile-product-card')).toHaveCount(0);await expect(page.getByText('ไม่พบแพ็กเกจที่ตรงกัน',{exact:true})).toBeVisible();
 await page.getByRole('button',{name:'ล้างตัวกรอง',exact:true}).click();await page.getByRole('button',{name:'ID',exact:true}).click();await expect(page.locator('.mobile-product-card')).toHaveCount(1);await expect(page.getByRole('heading',{name:'ID Diamonds',exact:true})).toBeVisible();
 await page.screenshot({path:'artifacts/continuation-20261124/catalog-zone-id.png'});
});

test('returning from the package editor restores the zone, search and scroll position',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 const {data}=await (await page.request.get('/admin/v1/products?game_id=free-fire')).json();
 const source=data[0];
 const packages=Array.from({length:8},(_,index)=>({...source,id:`test-package-${index}`,name:`Test Diamonds ${index}`,zone:'th'}));
 await page.route('**/admin/v1/products?game_id=free-fire',route=>route.fulfill({json:{data:packages}}));

 await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'จัดการร้าน',exact:true}).click();
 await page.getByRole('button',{name:/^เกมและแพ็กเกจ/}).click();
 await page.getByRole('link',{name:'Free Fire',exact:true}).click();
 await page.getByRole('button',{name:'TH',exact:true}).click();
 await page.getByRole('searchbox',{name:'ค้นหาแพ็กเกจ'}).fill('Test Diamonds');
 const edit=page.getByRole('link',{name:'ตั้งราคา Test Diamonds 5',exact:true});
 await edit.scrollIntoViewIfNeeded();
 const scroll=await page.evaluate(()=>window.scrollY);
 expect(scroll).toBeGreaterThan(0);
 await edit.click();
 await expect(page.getByRole('heading',{name:'ตั้งค่าแพ็กเกจ'})).toBeVisible();

 await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
 await expect(page).toHaveURL(/#\/store\/products\?game=free-fire$/);
 await expect(page.getByRole('button',{name:'TH',exact:true})).toHaveAttribute('aria-pressed','true');
 await expect(page.getByRole('searchbox',{name:'ค้นหาแพ็กเกจ'})).toHaveValue('Test Diamonds');
 await expect.poll(()=>page.evaluate(expected=>Math.abs(window.scrollY-expected),scroll)).toBeLessThanOrEqual(2);
});
test('unknown game has an icon fallback in both its order card and detail',async({page})=>{
 await page.setViewportSize({width:390,height:844});await open(page);const row=(await (await page.request.get('/admin/v1/orders')).json()).data[0];
 row.details={...row.details,game_id:'unknown-game'};
 await page.route('**/admin/v1/orders?**',r=>r.fulfill({json:{data:[row],counts:{payment_review:1}}}));
 await page.route('**/admin/v1/orders/'+row.id,async r=>{const response=await r.fetch(),detail=await response.json();detail.details={...detail.details,game_id:'unknown-game'};await r.fulfill({response,json:detail});});
 await page.goto('/admin-app/#/orders');await expect(page.locator('.order-card .game-mark svg')).toBeVisible();await page.locator('.order-card-summary').click();await expect(page.locator('.detail-game .game-mark svg')).toBeVisible();
});

test('E07 retries a draft whose save response was lost without creating a duplicate',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'จัดการร้าน',exact:true}).click();
 await page.getByRole('button',{name:/^เกมและแพ็กเกจ/}).click();
 await page.getByRole('link',{name:'Free Fire',exact:true}).click();
 await page.getByRole('button',{name:'เพิ่มแพ็กเกจ'}).click();
 const name=`ZZ E07 ${randomUUID().slice(0,8)}`;
 await page.getByLabel('ชื่อแพ็กเกจบนเว็บ').fill(name);
 await page.locator('.offer-row input').first().check();
 await page.getByRole('checkbox',{name:/ตรวจแล้วว่าแพ็กเกจที่เลือก/}).check();

 let lostResponse=true;
 await page.route('**/admin/v1/products',async route=>{
  if(route.request().method()!=='POST'||!lostResponse)return route.continue();
  lostResponse=false;
  const response=await route.fetch();
  expect(response.ok()).toBe(true);
  await route.abort('failed');
 });
 const save=page.getByRole('button',{name:'บันทึกแพ็กเกจ',exact:true});
 await save.click();
 await expect(page.getByRole('alert')).toBeVisible();
 await expect(page.getByLabel('ชื่อแพ็กเกจบนเว็บ')).toHaveValue(name);
 await save.click();
 await expect(page).toHaveURL(/#\/store\/products\?game=free-fire$/);
 const {data}=await (await page.request.get('/admin/v1/products?game_id=free-fire')).json();
 expect(data.filter((item:{name:string})=>item.name===name)).toHaveLength(1);
});

test('E09 separates unavailable suppliers and never compares another game or zone',async({page})=>{
 await page.setViewportSize({width:390,height:844});
 await open(page);
 const {data}=await (await page.request.get('/admin/v1/products?game_id=free-fire')).json();
 const product=data.find((item:{zone:string;offers:unknown[]})=>item.zone==='th'&&item.offers.length);
 const offer=product.offers[0];
 await page.route('**/admin/v1/products?game_id=free-fire',route=>route.fulfill({json:{data:[{...product,offers:[
  {...offer,id:'disabled',name:'ราคาจากร้านที่ปิด',source_id:'ggxg',active:true,price:1},
  {...offer,id:'inactive',name:'ข้อเสนอที่เลิกขาย',active:false,price:2},
  {...offer,id:'other-zone',name:'ราคาผิดโซน',zone:'id'},
  {...offer,id:'other-game',name:'ราคาผิดเกม',game_id:'mobile-legends-bang-bang'},
  offer,
 ]}]}}));
 let sourceReadFails=false;
 await page.route('**/admin/v1/sources',route=>route.fulfill(sourceReadFails?{status:503,json:{error:'unavailable'}}:{json:{data:[
  {id:offer.source_id,name:'ร้านที่เปิด',enabled:true},
  {id:'ggxg',name:'ร้านที่ปิด',enabled:false},
 ]}}));

 await page.getByRole('navigation',{name:'เมนูหลัก'}).getByRole('button',{name:'จัดการร้าน',exact:true}).click();
 await page.getByRole('button',{name:/^เทียบต้นทุนซัพพลายเออร์/}).click();
 await page.getByRole('link',{name:'Free Fire',exact:true}).click();
 await page.getByRole('button',{name:'TH',exact:true}).click();
 const compare=page.getByRole('button',{name:'เทียบต้นทุน '+product.name,exact:true});
 await compare.click();
 const dialog=page.getByRole('dialog',{name:'เทียบต้นทุนซัพพลายเออร์'});
 const rows=dialog.getByRole('listitem');
 await expect(rows).toHaveCount(3);
 await expect(rows.filter({hasText:'ราคาจากร้านที่ปิด'})).toContainText('ร้านปิดใช้งาน');
 await expect(rows.filter({hasText:'ข้อเสนอที่เลิกขาย'})).toContainText('เลิกขายที่ร้านต้นทาง');
 await expect(rows.first()).toContainText(offer.name);
 await expect(dialog.getByText(/ราคาผิดโซน|ราคาผิดเกม/)).toHaveCount(0);
 sourceReadFails=true;
 await page.evaluate(()=>window.dispatchEvent(new Event('admin:refresh')));
 await expect(rows.filter({hasText:offer.name})).toContainText('ยังตรวจสถานะร้านไม่ได้');
 await dialog.getByRole('button',{name:'ปิดเทียบต้นทุน'}).click();
 await expect(page.getByRole('button',{name:'TH',exact:true})).toHaveAttribute('aria-pressed','true');
 await expect(compare).toBeFocused();
 await expect(page.getByRole('link',{name:/^ตั้งราคา/})).toHaveCount(0);
 await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
 await expect(page).toHaveURL(/#\/store\/products\?compare=1$/);
 await expect(page.getByRole('link',{name:'Free Fire',exact:true})).toBeVisible();
 await page.getByRole('button',{name:'ย้อนกลับ',exact:true}).click();
 await expect(page).toHaveURL(/#\/store$/);
});
