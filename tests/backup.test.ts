import {test} from 'node:test';import assert from 'node:assert/strict';import {mkdtemp,writeFile,readFile} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';import {randomBytes} from 'node:crypto';import {openDatabase,Repository} from '../src/database.js';import {Accounts} from '../src/accounts.js';import {CustomerChat} from '../src/customer-chat.js';import {OrderService} from '../src/orders.js';import {AdminAuth} from '../src/admin/auth.js';import {AdminService} from '../src/admin/service.js';import {Backups,restoreScratch} from '../src/operations/backup.js';
test('encrypted backup restores order/customer/receipt snapshots to new isolated scratch without transport jobs',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'squid-backup-')),db=await openDatabase('memory:');try{const repo=new Repository(db),accounts=new Accounts(db),chat=new CustomerChat(db,accounts),orders=new OrderService(db,async()=>null);await repo.init();await accounts.init();await chat.init();await orders.init();const auth=new AdminAuth(db,{botToken:'fake',ownerTelegramId:'123',origin:'https://example.com'});await auth.init();await new AdminService(db,orders,chat,repo).init();const customer=await accounts.register('backup_player','long password for testing');await db.query("INSERT INTO orders(id,token_hash,request_key,request_hash,status,public_snapshot,internal_snapshot,customer_id) VALUES('backup-order','unused','backup-key','unused','payment_review',$1,$2,$3)",[JSON.stringify({mock:true,player:{UID:'123'}}),JSON.stringify({cost_lak:42}),customer.user.id]);const receipt=join(dir,'receipt');await writeFile(receipt,'mock receipt');await db.query("INSERT INTO order_receipts(id,order_id,path,mime,size) VALUES('receipt1','backup-order',$1,'image/png',12)",[receipt]);const key=randomBytes(32).toString('base64'),backups=new Backups(db,join(dir,'archives'),key);await backups.init();const actor=await auth.telegramActor(),job=await backups.enqueue(actor,'backup-idempotency-123');assert.equal((await backups.enqueue(actor,'backup-idempotency-123')).id,job.id);await backups.stop();const listed=await backups.list();assert.equal(listed.data[0].status,'completed');assert.equal(listed.data[0].manifest.receipt_count,1);const archive=join(dir,'archives',job.id+'.sqb');assert.equal((await readFile(archive)).includes(Buffer.from('backup_player')),false);await assert.rejects(restoreScratch(archive,randomBytes(32).toString('base64'),join(dir,'bad')));const scratch=join(dir,'restore');const restored=await restoreScratch(archive,key,scratch);assert.equal(restored.receipts,1);const check=await openDatabase('pglite://'+join(scratch,'database'));try{assert.deepEqual((await check.query("SELECT public_snapshot,internal_snapshot FROM orders WHERE id='backup-order'")).rows[0],{public_snapshot:{mock:true,player:{UID:'123'}},internal_snapshot:{cost_lak:42}});assert.equal((await check.query('SELECT COUNT(*)::int n FROM telegram_outbox')).rows[0].n,0);const path=(await check.query('SELECT path FROM order_receipts')).rows[0].path;assert.equal(await readFile(path,'utf8'),'mock receipt');}finally{await check.close();}await assert.rejects(restoreScratch(archive,key,scratch),/must not exist/);
 }finally{await db.close();}
});

test('backup worker records an unreadable receipt as a failed job without a success manifest',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'squid-backup-failure-'));
 const db=await openDatabase('memory:');
 try{
  const repo=new Repository(db),accounts=new Accounts(db),chat=new CustomerChat(db,accounts);
  const orders=new OrderService(db,async()=>null);
  await repo.init();await accounts.init();await chat.init();await orders.init();
  const auth=new AdminAuth(db,{botToken:'fake',ownerTelegramId:'123',origin:'https://example.com'});
  await auth.init();
  await new AdminService(db,orders,chat,repo).init();
  await db.query("INSERT INTO orders(id,token_hash,request_key,request_hash,status,public_snapshot,internal_snapshot) VALUES('failed-backup-order','unused','unused','unused','payment_review','{}','{}')");
  await db.query("INSERT INTO order_receipts(id,order_id,path,mime,size) VALUES('missing-file','failed-backup-order',$1,'image/png',32)",[join(dir,'missing-receipt.png')]);
  const backups=new Backups(db,join(dir,'archives'),randomBytes(32).toString('base64'));
  await backups.init();
  const actor=await auth.telegramActor();
  const job=await backups.enqueue(actor,'backup-failure-request-1');
  await backups.stop();
  const row=(await backups.list()).data.find(entry=>entry.id===job.id);
  assert.equal(row?.status,'failed');
  assert.equal(row?.manifest,null);
  assert.equal((await backups.enqueue(actor,'backup-failure-request-1')).id,job.id);
  assert.equal((await backups.list()).data.length,1);
 }finally{await db.close();}
});
