import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_delivery.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/order_history.dart';
import 'package:squidfirst_buyer/slip_recovery.dart';

void main() {
  testWidgets(
    'refresh keeps the last known delivery state and supports the same order',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const pending = BuyerOrderDetails(
        summary: HistoryOrder(
          id: 'ORDER-25',
          name: '310 Diamonds',
          amount: '0.39 USD',
          date: '',
          status: HistoryFilter.progress,
          statusLabel: 'กำลังเติม',
          description: '',
        ),
        state: SlipOrderState.closed,
        orderStatus: 'processing',
        paymentVerified: true,
      );
      const completed = BuyerOrderDetails(
        summary: HistoryOrder(
          id: 'ORDER-25',
          name: '310 Diamonds',
          amount: '0.39 USD',
          date: '',
          status: HistoryFilter.completed,
          statusLabel: 'ส่งมอบสำเร็จ',
          description: '',
        ),
        state: SlipOrderState.closed,
        orderStatus: 'completed',
        paymentVerified: true,
      );
      var attempts = 0;
      BuyerOrderDetails? supported;
      await tester.pumpWidget(
        MaterialApp(
          home: BuyerDeliveryPage(
            initialOrder: pending,
            readOrder: () async {
              if (++attempts == 1) throw const BuyerApiFailure(503);
              return completed;
            },
            openSupport: (order) => supported = order,
            gameIcon: const SizedBox.shrink(),
          ),
        ),
      );

      final refresh = find.text('ติดตามสถานะอีกครั้ง');
      expect(find.text('กำลังเติม'), findsOneWidget);
      expect(find.text('ยังไม่มีเวลายืนยัน'), findsOneWidget);
      await tester.ensureVisible(refresh);
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(find.text('กำลังเติม'), findsOneWidget);
      expect(find.textContaining('ข้อมูลที่ตรวจได้ก่อนหน้า'), findsOneWidget);
      await tester.ensureVisible(refresh);
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(find.text('ส่งมอบสำเร็จ'), findsWidgets);
      expect(find.text('ยังไม่มีเวลายืนยัน'), findsNothing);
      final help = find.text('เปิดเคสเจ้าหน้าที่');
      await tester.ensureVisible(help);
      await tester.tap(help);
      expect(supported, same(completed));
    },
  );
}
