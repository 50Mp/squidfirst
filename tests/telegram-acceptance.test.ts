import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import Fastify from 'fastify';
import {openDatabase} from '../src/database.js';
import {buildApp} from '../src/app.js';
import * as adminStatic from '../src/admin/static.js';
import {buildAcceptanceConfig,prepareAcceptance,acceptanceReport} from '../scripts/lib/telegram-acceptance.js';

const source={TELEGRAM_API_TOKEN_BOT:'123:isolated-test',TELEGRAM_ADMIN_CHAT_ID:'123',TELEGRAM_ADMIN_USER_ID:'123',DATABASE_URL:'postgres://production.invalid/live',API_KEY:'production-secret',AUTO_SYNC:'true'};
test('acceptance can serve an Expo export without granting API access',async()=>{
 const root=await mkdtemp(join(tmpdir(),'squid-expo-uat-'));
 const db=await openDatabase('memory:');
 let app:ReturnType<typeof buildApp>|undefined;
 try{
  await writeFile(join(root,'index.html'),'<!doctype html><script src="/admin-app-expo/main.js"></script>');
  await writeFile(join(root,'main.js'),'console.log("test export");');
  const config=buildAcceptanceConfig(root,source,true);
  const context=await prepareAcceptance(db,config,JSON.parse(await readFile(new URL('../jorjee-game-packages.json',import.meta.url),'utf8')).games,{path:join(root,'simulated.png'),size:1});
  const normal=Fastify();
  try{
   adminStatic.adminStatic(normal,root);
   assert.match(String((await normal.inject('/admin-app/')).headers['content-security-policy']),/frame-ancestors 'none'/);
  }
  finally{await normal.close();}
  const staged=Fastify();
  try{
   adminStatic.adminStatic(staged,root,true);
   assert.match(String((await staged.inject('/admin-app/')).headers['content-security-policy']),/frame-ancestors https:\/\/web\.telegram\.org$/);
  }finally{await staged.close();}
  app=buildApp(context.repo,config.apiKey,context.orders,root,false,context.accounts,context.chat,{auth:context.auth,service:context.service});
  adminStatic.serveAdminExpo(app,root,true);
  const document=await app.inject('/admin-app-expo/');
  assert.equal(document.statusCode,200);
  assert.match(document.body,/\/admin-app-expo\/main\.js/);
  assert.match(String(document.headers['content-security-policy']),/script-src 'self' https:\/\/telegram\.org/);
  assert.match(String(document.headers['content-security-policy']),/frame-ancestors https:\/\/web\.telegram\.org$/);
  assert.equal(document.headers['cache-control'],'no-store');
  assert.equal((await app.inject('/admin-app-expo/main.js')).statusCode,200);
  assert.equal((await app.inject('/admin/v1/me')).statusCode,401);
  assert.equal((await app.inject('/sources')).statusCode,401);
 }finally{await app?.close();await db.close();await rm(root,{recursive:true,force:true});}
});
test('Telegram acceptance requires explicit existing-bot reuse and pins isolated storage/origin',()=>{
 assert.throws(()=>buildAcceptanceConfig(process.cwd(),source,false),/explicit/i);
 const config=buildAcceptanceConfig(process.cwd(),source,true);
 assert.equal(config.origin,'https://admin-test.cffirst.com');assert.equal(config.port,3200);assert.equal(config.host,'127.0.0.1');
 assert.match(config.databaseUrl,/telegram-acceptance/);assert.notEqual(config.databaseUrl,source.DATABASE_URL);assert.notEqual(config.apiKey,source.API_KEY);
 assert.throws(()=>buildAcceptanceConfig(process.cwd(),{...source,TELEGRAM_ADMIN_CHAT_ID:'999'},true),/owner/i);
});
test('isolated acceptance seeds idempotent UUID cases and expiry never queues a completion',async()=>{
 const directory=await mkdtemp(join(tmpdir(),'squid-uat-')),receipt=join(directory,'test.png');await writeFile(receipt,Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l3sAAAAASUVORK5CYII=','base64'));
 const config=buildAcceptanceConfig(directory,source,true),catalog=JSON.parse(await readFile(new URL('../jorjee-game-packages.json',import.meta.url),'utf8')).games,db=await openDatabase('memory:');
 try{
  const first=await prepareAcceptance(db,config,catalog,{path:receipt,size:(await readFile(receipt)).length});
  const again=await prepareAcceptance(db,config,catalog,{path:receipt,size:1});assert.deepEqual(again.run,first.run);
  assert.match(first.run.completion_order_id,/^[0-9a-f-]{36}$/);assert.equal((await acceptanceReport(db)).completion.status,'payment_review');assert.equal((await acceptanceReport(db)).expiry.status,'awaiting_payment');
  assert.equal((await db.query('SELECT COUNT(*)::int n FROM telegram_outbox')).rows[0].n,0);
  for(const action of ['approve','accept','start','complete'])await first.orders.action(first.run.completion_order_id,action,'acceptance-'+action,{actor:first.actor});
  const expiry=(await db.query('SELECT created_at FROM orders WHERE id=$1',[first.run.expiry_order_id])).rows[0];await first.orders.expireAwaitingPayment(new Date(new Date(expiry.created_at).getTime()+15*60000));
  const report=await acceptanceReport(db);assert.equal(report.completion.status,'completed');assert.equal(report.expiry.status,'cancelled');assert.equal(report.completion.notifications.length,1);assert.equal(report.expiry.notifications.length,0);
  assert.equal((await db.query('SELECT COUNT(*)::int n FROM orders')).rows[0].n,2);
 }finally{await db.close();}
});
