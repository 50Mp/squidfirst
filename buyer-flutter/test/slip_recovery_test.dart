import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/slip_recovery.dart';

void main() {
  testWidgets('shows the latest rejection reason on the current order', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1450));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const order = SlipOrder(
      id: 'SQ-DEMO-92044',
      package: 'Free Fire diamonds',
      amount: r'$0.39 USD',
      recipient: 'UID: 12345•••',
      orderedAt: '7/12/2026',
      reason: 'แนบหลักฐานหลังชำระเงิน',
    );
    const latestReason = 'Admin แจ้งว่ายอดในสลิปไม่ตรง';
    await tester.pumpWidget(
      MaterialApp(
        home: SlipRecoveryPage(
          order: order,
          initialState: SlipOrderState.awaitingPayment,
          onBack: () {},
          pickSlip: () async => null,
          upload: (id, slip) async => expect(id, order.id),
          readState: (id) async {
            expect(id, order.id);
            return (state: SlipOrderState.rejected, reason: latestReason);
          },
        ),
      ),
    );

    expect(find.text(order.reason), findsOneWidget);
    await tester.tap(find.text('อัปเดตสถานะ'));
    await tester.pumpAndSettle();

    expect(find.text('สลิปถูกตีกลับ'), findsOneWidget);
    expect(find.text(latestReason), findsOneWidget);
    expect(find.text(order.reason), findsNothing);
    expect(find.text(order.id), findsOneWidget);
    expect(find.text('เลือกไฟล์'), findsOneWidget);
  });

  testWidgets('checks the same order after an uncertain upload result', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1450));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const order = SlipOrder(
      id: 'SQ-DEMO-92044',
      package: 'Mobile Legends: 2,400 Diamonds',
      amount: r'$29.99 USD',
      recipient: 'UID: 89420••• (2104)',
      orderedAt: '14 ต.ค. 2024 14:32',
      reason: 'ภาพสลิปไม่ชัด',
    );
    var uploads = 0;
    var checks = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SlipRecoveryPage(
          order: order,
          onBack: () {},
          pickSlip: () async =>
              SlipFile('replacement.png', Uint8List.fromList([1])),
          upload: (id, slip) async {
            expect(id, order.id);
            uploads++;
            throw const SlipUploadUncertain();
          },
          readState: (id) async {
            expect(id, order.id);
            if (++checks == 1) throw StateError('offline');
            return (state: SlipOrderState.inReview, reason: null);
          },
        ),
      ),
    );
    expect(find.text('สลิปถูกตีกลับ'), findsOneWidget);
    expect(find.text(order.id), findsOneWidget);
    final pick = find.widgetWithText(TextButton, 'เลือกไฟล์');
    final send = find.widgetWithText(FilledButton, 'ส่งหลักฐาน');
    final refresh = find.widgetWithText(TextButton, 'อัปเดตสถานะ');
    expect(tester.getSize(pick).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(send).height, greaterThanOrEqualTo(52));
    expect(tester.getSize(refresh).height, greaterThanOrEqualTo(48));
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    final shape = tester.widget<FilledButton>(send).style?.shape?.resolve({});
    expect(
      (shape as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(16),
    );
    await tester.tap(find.text('เลือกไฟล์'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ส่งหลักฐาน'));
    await tester.pumpAndSettle();
    expect(find.text('กรุณาอัปเดตสถานะก่อนส่งหลักฐานอีกครั้ง'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'ส่งหลักฐาน'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('อัปเดตสถานะ'));
    await tester.pumpAndSettle();
    expect(find.text('รอตรวจหลักฐาน'), findsWidgets);
    expect(find.text(order.id), findsOneWidget);
    expect(uploads, 1);
  });
}
