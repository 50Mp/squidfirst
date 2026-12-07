import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/account_orders.dart';
import 'package:squidfirst_buyer/buyer_profile.dart';
import 'package:squidfirst_buyer/main.dart';

void main() {
  testWidgets('saved profile fields appear in preview without the login name', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    BuyerProfile? profile;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountOrdersPage(
          loadAccount: () async =>
              const BuyerAccountOrders(username: 'private_login', orders: []),
          openHistory: () async {},
          loadProfile: () async => profile,
          saveProfile: (value) async {
            if (value.handle == 'taken') throw const BuyerProfileHandleTaken();
            profile = value;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('แก้ไขโปรไฟล์'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Squid Player');
    await tester.enterText(fields.at(1), 'taken');
    await tester.enterText(fields.at(2), 'ชอบเล่น RoV');
    await tester.enterText(fields.at(3), 'RoV, Mobile Legends');
    await tester.tap(find.text('บันทึกข้อมูล'));
    await tester.pumpAndSettle();
    expect(find.text('ชื่อผู้ใช้ (Handle) นี้ถูกใช้แล้ว'), findsOneWidget);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(1), 'squid_player');
    await tester.tap(find.text('บันทึกข้อมูล'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ดูแบบสาธารณะ'));
    await tester.pumpAndSettle();
    for (final value in [
      'Squid Player',
      '@squid_player',
      'ชอบเล่น RoV',
      'RoV',
      'Mobile Legends',
    ]) {
      expect(find.text(value), findsOneWidget);
    }
    expect(find.text('private_login'), findsNothing);
    expect(find.text('ออเดอร์ล่าสุด'), findsNothing);
  });

  testWidgets('account recent orders opens the Buyer history', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const BuyerPreview());
    await tester.tap(find.text('เปิดบัญชีด้วยข้อมูลจำลอง'));
    await tester.pumpAndSettle();
    expect(find.text('ออเดอร์ล่าสุด'), findsOneWidget);
    await tester.tap(find.text('ดูทั้งหมด'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('SQ-DEMO-92044'), findsOneWidget);
    await tester.tap(find.byTooltip('ย้อนกลับ'));
    await tester.pumpAndSettle();
    expect(find.text('ออเดอร์ล่าสุด'), findsOneWidget);
  });

  testWidgets(
    'the public preview hides the private profile and order controls',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const BuyerPreview());
      await tester.tap(find.text('เปิดบัญชีด้วยข้อมูลจำลอง'));
      await tester.pumpAndSettle();
      expect(find.text('ออเดอร์ล่าสุด'), findsOneWidget);
      await tester.tap(find.text('ดูแบบสาธารณะ'));
      await tester.pumpAndSettle();
      expect(find.text('ตัวอย่างมุมมองสาธารณะ'), findsOneWidget);
      expect(find.text('ออเดอร์ล่าสุด'), findsNothing);
      expect(find.textContaining('SQ-DEMO'), findsNothing);
      expect(find.byTooltip('การตั้งค่า'), findsNothing);
      await tester.tap(find.text('กลับบัญชีของฉัน'));
      await tester.pumpAndSettle();
      expect(find.text('ออเดอร์ล่าสุด'), findsOneWidget);
    },
  );

  testWidgets(
    'settings opens the connected views and signs out to a private-data-free account',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var signedIn = true;
      var notified = false;
      var helped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: AccountOrdersPage(
            loadAccount: () async {
              if (!signedIn) throw const BuyerSignInRequired();
              return const BuyerAccountOrders(
                username: 'private-login-1',
                orders: [],
              );
            },
            openHistory: () async {},
            openNotifications: (_) => notified = true,
            openHelp: (_) => helped = true,
            signOut: () async => signedIn = false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('การตั้งค่า'));
      await tester.pumpAndSettle();
      expect(find.text('ตั้งค่า'), findsOneWidget);
      await tester.tap(find.text('การแจ้งเตือน'));
      expect(notified, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('การช่วยเหลือ'));
      expect(helped, isTrue);
      await tester.tap(find.text('ออกจากระบบ'));
      await tester.pumpAndSettle();
      expect(find.text('เข้าสู่ระบบเพื่อดูออเดอร์ของคุณ'), findsOneWidget);
      expect(find.text('private-login-1'), findsNothing);
    },
  );
}
