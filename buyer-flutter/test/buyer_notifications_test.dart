import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/account_orders.dart';
import 'package:squidfirst_buyer/buyer_notifications.dart';
import 'package:squidfirst_buyer/order_history.dart';

void main() {
  testWidgets('loads private orders after sign-in and opens the selected ID', (
    tester,
  ) async {
    var signedIn = false;
    String? opened;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: BuyerNotificationsPage(
          loadOrders: () async {
            if (!signedIn) throw const BuyerSignInRequired();
            return const [
              HistoryOrder(
                id: 'order-1',
                name: '310 Diamonds',
                amount: '\$1',
                date: '—',
                status: HistoryFilter.progress,
                statusLabel: 'รอตรวจหลักฐาน',
                description: '',
              ),
            ];
          },
          openOrder: (id) async => opened = id,
          signIn: () => navigator.currentState!.push<void>(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    signedIn = true;
                    navigator.currentState!.pop();
                  },
                  child: const Text('ยืนยันเข้าสู่ระบบ'),
                ),
              ),
            ),
          ),
          openAccount: () => navigator.currentState!.push<void>(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    signedIn = false;
                    navigator.currentState!.pop();
                  },
                  child: const Text('ออกจากระบบ'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('กรุณาเข้าสู่ระบบ'), findsOneWidget);
    expect(find.textContaining('order-1'), findsNothing);
    await tester.tap(find.text('เข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ยืนยันเข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(find.text('รอตรวจหลักฐาน'), findsOneWidget);
    await tester.tap(find.text('ฟีด'));
    await tester.pumpAndSettle();
    expect(find.text('ไม่มีการแจ้งเตือน'), findsOneWidget);
    expect(find.textContaining('order-1'), findsNothing);
    await tester.tap(find.text('คำสั่งซื้อ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('รอตรวจหลักฐาน'));
    await tester.pumpAndSettle();
    expect(opened, 'order-1');
    await tester.tap(find.byTooltip('โปรไฟล์'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ออกจากระบบ'));
    await tester.pumpAndSettle();
    expect(find.text('กรุณาเข้าสู่ระบบ'), findsOneWidget);
    expect(find.textContaining('order-1'), findsNothing);
  });
}
