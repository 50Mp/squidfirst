import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { test } from 'node:test';

import { Accounts } from '../src/accounts.js';
import { AdminAuth } from '../src/admin/auth.js';
import { AdminService } from '../src/admin/service.js';
import { buildApp } from '../src/app.js';
import { CustomerChat } from '../src/customer-chat.js';
import { openDatabase, Repository } from '../src/database.js';
import { OrderService } from '../src/orders.js';

test('BUY-30 and Admin share case status and private evidence on the same order', async () => {
  const db = await openDatabase('memory:');
  const repo = new Repository(db);
  const accounts = new Accounts(db);
  const chat = new CustomerChat(db, accounts);
  const orders = new OrderService(db, async () => null, accounts);
  const origin = 'http://localhost';
  const botToken = '123:fake';
  const auth = new AdminAuth(db, { origin, botToken, ownerTelegramId: '123' });
  const service = new AdminService(db, orders, chat, repo);
  const app = buildApp(repo, 'internal-test-only', orders, undefined, false, accounts, chat, { auth, service });
  try {
    await repo.init();
    await accounts.init();
    await chat.init();
    await orders.init();
    await auth.init();
    await service.init();

    const buyer = await accounts.register('case_buyer', 'buyer test password');
    const otherBuyer = await accounts.register('another_buyer', 'another test password');
    const buyerHeaders = { authorization: 'Bearer ' + buyer.token };
    const otherHeaders = { authorization: 'Bearer ' + otherBuyer.token };
    const orderId = 'support-order-one';
    await db.query(
      "INSERT INTO orders(id,token_hash,request_key,request_hash,status,public_snapshot,internal_snapshot,customer_id) VALUES($1,'unused',$1,'unused','payment_review','{}','{}',$2)",
      [orderId, buyer.user.id],
    );

    const open = '/orders/' + orderId + '/support-cases';
    const mine = '/account/support-cases';
    const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l3sAAAAASUVORK5CYII=';
    const attachment = { name: 'receipt.png', mime: 'image/png', data: png };
    const payload = { issue: 'delay', description: 'My order is still in progress.', request_key: 'request-for-support-01', attachment };
    assert.equal((await app.inject({ method: 'POST', url: open, headers: buyerHeaders, payload: { ...payload, attachment: { ...attachment, mime: 'image/jpeg' } } })).statusCode, 400);
    assert.equal((await app.inject({ method: 'POST', url: open, headers: otherHeaders, payload })).statusCode, 404);
    const opened = await Promise.all([1, 2].map(() => app.inject({ method: 'POST', url: open, headers: buyerHeaders, payload })));
    assert.deepEqual(opened.map(r => r.statusCode), [201, 201]);
    const item = opened[0].json();
    assert.equal(opened[1].json().id, item.id);
    assert.equal(item.order_id, orderId);
    assert.equal(item.status, 'open');
    assert.deepEqual(item.attachment, { name: 'receipt.png', mime: 'image/png', size: Buffer.from(png,'base64').length });
    assert.equal((await app.inject({ method: 'POST', url: open, headers: buyerHeaders, payload: { ...payload, issue: 'other' } })).statusCode, 409);
    assert.equal((await app.inject({ method: 'POST', url: open, headers: buyerHeaders, payload: { ...payload, attachment: { ...attachment, name: 'replacement.png' } } })).statusCode, 409);
    const listed = (await app.inject({ url: mine, headers: buyerHeaders })).json().data;
    assert.equal(listed.length, 1);
    assert.deepEqual(listed[0].attachment, item.attachment);
    const buyerFile = mine + '/' + item.id + '/attachment';
    assert.equal((await app.inject({ url: buyerFile, headers: otherHeaders })).statusCode, 404);
    const file = await app.inject({ url: buyerFile, headers: buyerHeaders });
    assert.equal(file.statusCode, 200);
    assert.equal(file.headers['cache-control'], 'private, no-store');
    assert.equal(file.headers['x-content-type-options'], 'nosniff');
    assert.deepEqual(file.rawPayload, Buffer.from(png,'base64'));
    assert.equal((await app.inject({ url: mine + '?order_id=' + orderId, headers: otherHeaders })).statusCode, 404);
    assert.deepEqual((await app.inject({ url: mine, headers: otherHeaders })).json().data, []);

    const p = new URLSearchParams({ auth_date: String(Math.floor(Date.now() / 1000)), user: JSON.stringify({ id: 123 }) });
    const secret = createHmac('sha256', 'WebAppData').update(botToken).digest();
    p.set('hash', createHmac('sha256', secret).update([...p.entries()].sort().map(([k, v]) => k + '=' + v).join('\n')).digest('hex'));
    const login = await app.inject({ method: 'POST', url: '/admin/v1/session', headers: { origin }, payload: { initData: p.toString() } });
    assert.equal(login.statusCode, 200);
    const cookie = (login.headers['set-cookie'] as string[]).map(c => c.split(';')[0]).join('; ');
    const adminHeaders = { cookie, origin, 'x-csrf-token': login.json().csrf };
    const queue = await app.inject({ url: '/admin/v1/customers', headers: adminHeaders });
    assert.equal(queue.json().data[0].open_support_cases, 1);
    assert.equal(queue.json().data[0].id, buyer.user.id);
    const adminCases = '/admin/v1/customers/' + buyer.user.id + '/support-cases';
    const adminCase = adminCases + '/' + item.id;
    assert.equal((await app.inject({ url: adminCases })).statusCode, 401);
    assert.equal((await app.inject({ url: adminCases, headers: adminHeaders })).json().data[0].id, item.id);
    assert.equal((await app.inject({ url: adminCase + '/attachment' })).statusCode, 401);
    assert.equal((await app.inject({ url: adminCase.replace(buyer.user.id, otherBuyer.user.id) + '/attachment', headers: adminHeaders })).statusCode, 404);
    const adminFile = await app.inject({ url: adminCase + '/attachment', headers: adminHeaders });
    assert.deepEqual(adminFile.rawPayload, Buffer.from(png,'base64'));
    const review = { status: 'reviewing', expected_revision: 1 };
    assert.equal((await app.inject({ method: 'PATCH', url: adminCase, headers: { cookie, origin }, payload: review })).statusCode, 403);
    assert.equal((await app.inject({ method: 'PATCH', url: adminCase.replace(buyer.user.id, otherBuyer.user.id), headers: adminHeaders, payload: review })).statusCode, 404);
    assert.equal((await app.inject({ method: 'PATCH', url: adminCase, headers: adminHeaders, payload: review })).json().status, 'reviewing');
    assert.equal((await app.inject({ method: 'PATCH', url: adminCase, headers: adminHeaders, payload: review })).json().revision, 2);
    const visible = (await app.inject({ url: mine + '?order_id=' + orderId, headers: buyerHeaders })).json().data[0];
    assert.deepEqual([visible.id, visible.order_id, visible.status], [item.id, orderId, 'reviewing']);
    assert.equal((await app.inject({ method: 'PATCH', url: adminCase, headers: adminHeaders, payload: { status: 'closed', expected_revision: 1 } })).statusCode, 409);
    assert.equal((await app.inject({ method: 'PATCH', url: adminCase, headers: adminHeaders, payload: { status: 'closed', expected_revision: 2 } })).json().status, 'closed');
    assert.equal((await app.inject({ url: mine, headers: buyerHeaders })).json().data[0].status, 'closed');
    assert.equal((await app.inject({ url: '/orders/' + orderId, headers: buyerHeaders })).json().status, 'payment_review');
    assert.equal((await db.query("SELECT COUNT(*)::int AS total FROM admin_audit WHERE entity_id=$1", [item.id])).rows[0].total, 2);
    assert.equal((await db.query("SELECT COUNT(*)::int AS total FROM customer_chat_messages")).rows[0].total, 0);
    const withoutEvidence = await app.inject({
      method: 'POST', url: open, headers: buyerHeaders,
      payload: { issue: 'other', description: 'Another case without evidence.', request_key: 'request-no-evidence-02' },
    });
    assert.equal(withoutEvidence.statusCode, 201);
    assert.equal(withoutEvidence.json().attachment, null);
    assert.equal((await app.inject({ url: mine + '/' + withoutEvidence.json().id + '/attachment', headers: buyerHeaders })).statusCode, 404);
  } finally {
    await app.close();
    await db.close();
  }
});
