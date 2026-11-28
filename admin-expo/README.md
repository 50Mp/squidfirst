# พรีวิวหน้าภาพรวม Squid first

## ทดลอง A01 → B01 → B02 ในเอกสารเดียว

หลัง build Expo แล้ว ให้ build แอดมินด้วยตัวเลือกพรีวิวและเปิดเซิร์ฟเวอร์ local

```powershell
$env:SQUID_EXPO_FLOW_PREVIEW='1'
npm run build:admin
$env:SQUID_DESIGN_PREVIEW_PORT='3122'
node --import tsx tests/miniapp/server.ts --design-preview --expo-overview
```

เปิด [พรีวิวเส้นทาง Expo](http://localhost:3122/preview?ui=expo-flow) แล้วเข้า «ตรวจสลิป» เปิดรายละเอียด จากนั้นกดย้อนกลับ เครื่องมือนี้ใช้ A01 จาก Expo และ B01/B02 จากแอดมินเดิมในเอกสารเดียว เป็นพรีวิว local ระหว่างย้าย B01/B02 ไป Expo และใช้กฎออเดอร์เดิมทั้งหมด

พรีวิวใช้การเฟดเนื้อหาเมื่อเปิดหน้าหรือหน้าย่อย และปิดแอนิเมชันเมื่อเครื่องตั้งค่าให้ลดการเคลื่อนไหว การเปลี่ยนคำค้นหาหรือตัวกรองของหน้าเดิมไม่เริ่มแอนิเมชันหน้าใหม่ สถานะ Skeleton ใช้เฉพาะ B01 บนมือถือ ซึ่งมีเฟรม Stitch สำหรับสถานะโหลด ส่วนหน้าอื่นใช้สถานะโหลดที่มีอยู่

```powershell
$env:SQUID_EXPO_FLOW_PREVIEW='1'
npm exec -- playwright test -c playwright.expo.config.ts
```

รันจากโฟลเดอร์หลักของ repo ใน PowerShell

```powershell
npm ci --prefix admin-expo
npm run check --prefix admin-expo
npm run build --prefix admin-expo
npm run build:admin
$env:SQUID_DESIGN_PREVIEW_PORT='3121'
node --import tsx tests/miniapp/server.ts --design-preview --expo-overview
```

เปิดพรีวิว Expo ได้ที่ [หน้าภาพรวม Expo](http://localhost:3121/preview?ui=expo) และเปิดรุ่น React + Vite ได้ที่ [พรีวิวเดิม](http://localhost:3121/preview) หน้าภาพรวมอ่านข้อมูลผ่าน API เดียวกับรุ่นเดิมโดยใช้ฐานข้อมูลทดสอบในหน่วยความจำ ทางลัดไปยังหน้ารุ่นเดิมบน origin เดียวกัน

โค้ดพรีวิวนี้ใช้ตรวจการ build, การโหลดฟอนต์ และการเชื่อม API เฟรม `d5331699295f43b497b546a572dab403` ถูกยกเลิกเป็นแบบอ้างอิงของหน้าภาพรวม รอระบุเฟรมที่ใช้งานจริงก่อนตรวจรับหน้าตา

ทดสอบ build ทั้งสองรุ่นหลังสร้างไฟล์แล้วด้วย `npm exec -- playwright test -c playwright.expo.config.ts` โหมดนี้ทำงานบน loopback และใช้เซสชัน dev ที่สร้างโดยเซิร์ฟเวอร์ทดสอบ

ไอคอนใช้ฟอนต์ Material Symbols Outlined ของ Google แบบ subset ตาม [คู่มือ Material Symbols](https://developers.google.com/fonts/docs/material_symbols) และ [สัญญาอนุญาต](MATERIAL-SYMBOLS-LICENSE.txt)
