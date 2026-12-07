# SQUID FIRST Buyer · Flutter

แอป Buyer สำหรับ Android และ iOS ช่วงแรกเปิดหน้าพรีวิว F05 ด้วยข้อมูลจำลอง เพื่อทดสอบการเลือกไฟล์และการกลับไปอ่านสถานะของออเดอร์เดิม แบบอ้างอิงคือ [Buyer Stitch F05](https://stitch.google.com/preview/9653504884438224273?node-id=01e445edd6944788ad2d1bad4720ef61)

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

`flutter run` ใช้กับอุปกรณ์ Android หรือ iOS ที่ตั้งค่าไว้แล้ว งานเชื่อมบัญชี ประวัติออเดอร์ และ API เดิมอยู่ใน [โรดแมป Buyer](../docs/superpowers/plans/2026-12-04-buyer-roadmap-and-flows.md#ย้าย-buyer-ไป-flutter)

พรีวิว Flutter บนเว็บจากโฟลเดอร์ `buyer-flutter/`

```sh
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8092
```

เปิด [พรีวิว Buyer](http://127.0.0.1:8092/) แล้วกด «เปิดบัญชีด้วยข้อมูลจำลอง» เพื่อดูทางลัดออเดอร์ล่าสุด หรือเปิดประวัติออเดอร์และ F05 จากเมนูพรีวิวโดยตรง

ทดสอบเว็บ Flutter กับเซสชันและ API เดิมโดยใช้ฐานข้อมูลในหน่วยความจำ

```sh
flutter build web --base-href /buyer-flutter/ --no-web-resources-cdn --dart-define=BUYER_WEB_SESSION=true
# จากโฟลเดอร์โปรเจกต์ squidfirst
node --import tsx tests/miniapp/server.ts --buyer-flutter-web
```

เปิด [บัญชี Flutter](http://127.0.0.1:3101/buyer-flutter/#account) แล้วเข้าสู่ระบบด้วยบัญชี fixture `Player2` หรือ `Player3` และรหัสผ่าน `browser-test-password` โหมดนี้ใช้เซสชันเดิมร่วมกับ [Buyer เว็บ](http://127.0.0.1:3101/buyer/#account) ถ้าเปิด [หน้าหลัก Flutter](http://127.0.0.1:3101/buyer-flutter/) จะเข้าหน้าแชท SQUID และใช้เมนูล่างไปหน้าบัญชีหรือร้านค้าได้

ใน fixture ร้านค้าและแชทอ่านแค็ตตาล็อกเดียวกัน เลือกแพ็ก กรอก UID ยืนยันยอด แล้วแนบสลิปทดสอบในออเดอร์ได้ ฟีดใช้ข้อมูลตัวอย่างแยกจากข้อมูลออเดอร์

สำหรับรันบนมือถือ ให้กำหนด origin HTTPS ของ Buyer API ในสภาพแวดล้อมทดสอบด้วย `flutter run --dart-define=BUYER_API_ORIGIN=https://buyer.example.test` เซสชันของมือถือใช้ได้ระหว่างเปิดแอปและล้างเมื่อออกจากระบบ ให้ใช้ URL ของระบบทดสอบจริงแทน URL ตัวอย่าง
