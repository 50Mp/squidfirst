import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/buyer_refund.dart';
import 'package:squidfirst_buyer/order_history.dart';
import 'package:squidfirst_buyer/slip_recovery.dart';

void main() {
  testWidgets('refund remains visible while associated cases fail and retry', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var calls = 0;
    var openedHelp = false;
    await tester.pumpWidget(
      MaterialApp(
        home: BuyerRefundPage(
          details: const BuyerOrderDetails(
            summary: HistoryOrder(
              id: 'ORDER-27',
              name: 'Diamonds',
              amount: '1.99 USD',
              date: '',
              status: HistoryFilter.all,
              statusLabel: 'คืนเงินแล้ว',
              description: '',
            ),
            state: SlipOrderState.closed,
            orderStatus: 'refunded',
          ),
          gameIcon: const SizedBox.shrink(),
          loadCases: () async {
            if (++calls == 1) throw const BuyerApiFailure(503);
            return const [
              BuyerSupportCase('CASE-27', 'ORDER-27', 'reviewing'),
              BuyerSupportCase('CASE-OTHER', 'ORDER-OTHER', 'closed'),
            ];
          },
          openHelp: () => openedHelp = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('คืนเงินแล้ว'), findsOneWidget);
    expect(find.text('ORDER-27'), findsOneWidget);
    final retry = find.text('โหลดเคสไม่สำเร็จ ลองใหม่');
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('CASE-27'), findsOneWidget);
    expect(find.text('กำลังตรวจสอบ'), findsOneWidget);
    expect(find.text('CASE-OTHER'), findsNothing);
    final help = find.text('ติดต่อฝ่ายช่วยเหลือ');
    await tester.ensureVisible(help);
    await tester.tap(help);
    expect(openedHelp, isTrue);
  });
}
