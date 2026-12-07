import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_order_recovery.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/order_history.dart';
import 'package:squidfirst_buyer/slip_recovery.dart';

void main() {
  testWidgets('retries one read at a time and returns the recovered order', (
    tester,
  ) async {
    const details = BuyerOrderDetails(
      summary: HistoryOrder(
        id: 'ORDER-28',
        name: '310 Diamonds',
        amount: '',
        date: '',
        status: HistoryFilter.progress,
        statusLabel: 'รอตรวจหลักฐาน',
        description: '',
      ),
      state: SlipOrderState.inReview,
    );
    final first = Completer<BuyerOrderDetails>();
    var calls = 0;
    BuyerOrderDetails? recovered;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              recovered = await Navigator.of(context).push<BuyerOrderDetails>(
                MaterialPageRoute(
                  builder: (_) => BuyerOrderRecoveryPage(
                    orderId: details.summary.id,
                    readOrder: () async =>
                        ++calls == 1 ? first.future : details,
                    openHome: () {},
                    openHelp: () {},
                  ),
                ),
              );
            },
            child: const Text('เปิดหน้ากู้คืน'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('เปิดหน้ากู้คืน'));
    await tester.pumpAndSettle();

    expect(find.text('คำสั่งซื้อ ORDER-28'), findsOneWidget);
    final button = find.byType(FilledButton);
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(calls, 1);
    first.completeError(const BuyerApiFailure(503));
    await tester.pumpAndSettle();
    expect(
      find.text('ยังตรวจสถานะออเดอร์ไม่ได้ กรุณาลองอีกครั้ง'),
      findsOneWidget,
    );
    expect(recovered, isNull);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(recovered, same(details));
  });
}
