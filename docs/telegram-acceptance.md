# Telegram / iPhone acceptance environment

Owner chose to reuse `@SquidfirstBot` for a controlled test window on 2026-11-24. The test database remains separate from production. Only one process may receive updates for that bot token at a time. Do not run the test transport alongside another instance or delete a webhook as a workaround.

## Isolation and commands

- Runtime: `scripts/run-telegram-acceptance.ts`; requires explicit `--reuse-existing-bot`.
- Reads only the existing bot credential and matching private owner IDs from ignored `.env`. It never copies the production database URL, API key or sync configuration.
- Storage: ignored `data/telegram-acceptance/database`; port 3200 on loopback; origin `https://admin-test.cffirst.com`.
- Uses the normal owner-only admin signature/session/CSRF implementation. There is no `/preview` login route. Customer checkout and supplier sync are disabled; orders and receipt are marked as simulated.
- The report/stop endpoints require a generated private API key saved in ignored `data/telegram-acceptance/runtime.json`. They are not routed through Cloudflare. Never print that file or its key.
- UI bundle must be built into the test directory, separately from production:

```powershell
npm run build:admin -- --outDir ../data/telegram-acceptance/admin-ui/dist
npm run build --prefix admin-expo
node --import tsx scripts/run-telegram-acceptance.ts --prepare --reuse-existing-bot
node --import tsx scripts/run-telegram-acceptance.ts --serve --reuse-existing-bot
node --import tsx scripts/run-telegram-acceptance.ts --report --reuse-existing-bot
```

The default server starts expiry maintenance with Telegram transport off. Preparation is idempotent and refuses to open its database again while that runtime is listening. Two UUID orders are prepared: one awaiting manual review of a visibly simulated receipt, and one awaiting payment with its real creation timestamp. No real money or provider purchase is involved.

## Expo Web acceptance

Build Expo and Vite into the isolated acceptance directory. Vite continues to serve the existing order and chat pages linked by the Expo overview.

```powershell
npm run build:admin -- --outDir ../data/telegram-acceptance/admin-ui/dist
npm run build --prefix admin-expo -- --output-dir ../data/telegram-acceptance/admin-expo/dist
node --import tsx scripts/run-telegram-acceptance.ts --serve --reuse-existing-bot --expo
```

The optional `--expo` flag serves `/admin-app-expo/` and its exported assets on loopback port 3200. It uses the same owner-only session API and leaves Telegram transport off by default. The Cloudflare ingress for `admin-test.cffirst.com` must also allow `^/admin-app-expo/.*$` to the same origin before this URL can open from Telegram. Preserve the fallback for other paths and keep the test URL separate from the live bot menu until an owner test window is arranged.

2026-11-30 verification: the test hostname now routes `/admin-app-expo/` to port 3200. Both app documents, Expo JavaScript, CSS and fonts returned 200 over HTTPS. Anonymous `/admin/v1/me` returned 401; `/preview`, `/shop/products` and `/acceptance/report` returned 404. Automated acceptance passed 5/5 and Playwright Expo passed 20/20. The physical iPhone launch is pending. The acceptance process has Telegram transport off.

## Controlled bot cutover — approval still pending

Automatic approval review rejected the initial `--transport` launch because reusing a live bot can compete with production updates or send messages. Do not bypass the rejection. Obtain explicit approval for a test window, temporary pause of the previous receiver, owner-only test menu URL, and restoration afterward before retrying.

Once approved, identify and pause only the verified existing receiver. Stop this test runtime gracefully through its authenticated loopback stop endpoint, then restart it with:

```powershell
node --import tsx scripts/run-telegram-acceptance.ts --serve --reuse-existing-bot --transport
```

The transport start refuses a healthy API on port 3000, refuses a configured webhook, and probes `getUpdates` without an offset so the probe does not acknowledge pending updates. A Telegram 409 means another receiver remains; stop the test launch and resolve that receiver. Do not reset the cursor or start competing pollers. Test-only topics and order IDs belong to the isolated database; avoid interacting with production cards during the test window.

Save the configured owner's original chat menu before changing it to `https://admin-test.cffirst.com/admin-app/`, and restore it after acceptance. Keep credentials in ignored files only. The normal receiver should resume only after the test receiver has stopped.

## Evidence — 2026-11-25

- Backend suite: 63/63. Acceptance helper tests cover explicit reuse, pinned test storage/origin, idempotent cases, completion-only notification and expiry with no notification. Helper/runtime type check passed.
- Tunnel connector was restarted using the current credential of the existing tunnel. No credential rotation was performed; prior local file retained for diagnosis. Old credentials must not be restored to the connector.
- Cloudflare kept the existing admin route and 404 fallback, adding only `admin-test.cffirst.com` with `^/(admin-app|admin/v1)/.*$` to loopback 3200. Its CNAME uses the same tunnel. Previous ingress configuration is saved in ignored `data/cloudflare/acceptance-ingress-before.json` for rollback.
- Test HTTPS: `/admin-app/` 200, anonymous `/admin/v1/me` 401. `/preview`, `/shop/products`, `/auth/register`, `/acceptance/report` and `/` return 404.
- Programmatically signed bootstrap: owner 200, non-owner 403, authenticated orders 200 with two cases. This is not a physical Telegram bootstrap test.
- Completion case ends in short ID `0805bb588a`: payment review with simulated receipt, no verified payment or notifications yet.
- Expiry case ends in short ID `5862ab9f1a`: cancelled by startup maintenance after its creation time exceeded fifteen minutes, no notifications. This proves overdue restart handling; it is not a continuously observed fifteen-minute iPhone test.
- Runtime is currently serving the test admin with Telegram transport off. The owner's bot menu is unchanged. iPhone session/keyboard flow, actual completion delivery and live callbacks remain unverified.

## Evidence — 2026-12-07

- Reconnected the existing tunnel and restarted the isolated acceptance runtime on loopback port 3200 with Telegram transport off. The existing bot menu opens the Expo build at `/admin-app-expo/`. The acceptance runtime serves that build alongside `/admin-app/`.
- Both Admin builds allow framing by `https://web.telegram.org` in the acceptance runtime. Owner session checks still apply to the Admin API. Anonymous `/admin/v1/me` returned 401, and the public `/acceptance/report` URL returned 404.
- Opened the live bot menu in Telegram Web. The Expo overview loaded with the test account. “ดูออเดอร์ทั้งหมด” opened the Admin order queue inside the same Mini App.

### ทดสอบแนบสลิปใหม่ผ่าน Telegram Web

- สร้าง Flutter Web ตามคู่มือ Buyer แล้วเปิด acceptance runtime ด้วย `--serve --reuse-existing-bot --expo --buyer-flutter-web` โหมดนี้ปิด Telegram transport และใช้ฐานข้อมูลแยกตามเดิม
- Buyer Flutter เปิดที่ `http://127.0.0.1:3200/buyer-flutter/` โหมดทดสอบเขียน token อายุหนึ่งชั่วโมงของบัญชี fixture ไว้ใน `data/telegram-acceptance/runtime.json` ที่ Git ไม่ติดตาม ใช้ token ใน cookie `squid_session` ของเบราว์เซอร์ทดสอบบน loopback เท่านั้น ตัว Tunnel เผยแพร่เฉพาะเส้นทาง Admin
- 7 ธันวาคม 2026 ผ่านด้วยออเดอร์ `da70de90-3ba0-4eec-8467-be86cd6e6835` Admin ใช้ Telegram จริงเลือก “ภาพไม่ชัด” แล้ว Buyer Flutter เห็นเหตุผลและส่งรูปทดแทน Admin เปิดสลิปใหม่ขนาดเต็มใน Telegram และยังเห็น “รอตรวจสลิป” ของออเดอร์เดิม หลักฐานใหม่ `a8474029-69f2-47aa-9aac-d9cc71486091` ใช้รูปที่ระบุว่าเป็นการทดสอบและไม่มีการโอนเงินจริง

### ตรวจจาก iPhone จริงร่วมกับเจ้าของร้าน

- เจ้าของร้านยืนยันว่ากดขอให้ส่งสลิปใหม่บน iPhone สำหรับออเดอร์ `#86cd6e6835` ระบบบันทึก `order.issue` จาก Mini App และเปลี่ยนสถานะเป็น `issue` ที่ revision 5
- Buyer Flutter Web บน loopback เห็นเหตุผล “ภาพไม่ชัด” และส่งไฟล์จำลอง `6db6c31b-b197-42da-8540-22a152739154` เข้ารายการเดิม ตรวจแล้วว่าไฟล์ที่ดาวน์โหลดตรงกับที่ส่ง และสถานะกลับเป็น `payment_review` โดยยังไม่ยืนยันชำระเงิน
- เจ้าของร้านยืนยันว่าเปิดสลิปใบล่าสุดบน iPhone แล้วเห็นข้อความ “TEST ONLY - REPLACEMENT SLIP” ผ่านการตรวจโฟลว์ตีกลับและเปิดสลิปใหม่ใน Telegram บน iPhone โดยใช้ Buyer Flutter Web บน loopback เป็นฝั่งส่งหลักฐาน
- ข้ามการทดสอบบน Android จริงในรอบนี้ตามที่เจ้าของร้านกำหนด ผลตรวจบน iPhone ใช้ปิดเคสโฟลว์นี้ ส่วน Android บันทึกสถานะเป็น “ข้ามการตรวจเครื่องจริง”
