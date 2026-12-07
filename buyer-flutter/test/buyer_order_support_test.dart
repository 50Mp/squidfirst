import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_order_support.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/order_history.dart';
import 'package:squidfirst_buyer/slip_recovery.dart';

const _details = BuyerOrderDetails(
  summary: HistoryOrder(
    id: 'TEST-123',
    name: '310 Diamonds',
    amount: '100 THB',
    date: '',
    status: HistoryFilter.completed,
    statusLabel: 'ส่งมอบสำเร็จ',
    description: '',
  ),
  state: SlipOrderState.closed,
  maskedRecipient: 'UID: 12345•••',
  paymentVerified: true,
);

void main() {
  testWidgets('validates and retries the same support case request', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1791));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requestKeys = <String>[];
    var trackingOpened = false;
    const description = 'ถูกตัดยอดสองครั้งเวลา 12:40';
    final image = BuyerSupportEvidence(
      'receipt.png',
      Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BuyerOrderSupportPage(
          details: _details,
          openHelp: () => trackingOpened = true,
          pickEvidence: () async => image,
          submit: (issue, value, key, evidence) async {
            expect(issue, 'duplicate');
            expect(value, description);
            expect(evidence, same(image));
            requestKeys.add(key);
            if (requestKeys.length == 1) throw StateError('response lost');
            return const BuyerSupportCase('CASE-TEST', 'TEST-123', 'open');
          },
        ),
      ),
    );
    expect(find.text('TEST-123'), findsOneWidget);

    Future<void> tapReview() async {
      final button = find.text('ตรวจคำขอ');
      await tester.scrollUntilVisible(
        button,
        230,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tapReview();
    expect(find.textContaining('อย่างน้อย 10'), findsOneWidget);
    expect(find.text('ยืนยันข้อมูลคำขอ'), findsNothing);
    expect(requestKeys, isEmpty);

    final category = find.text('ยอดชำระซ้ำ / ตัดเงินซ้ำ');
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.enterText(find.byType(TextFormField), description);
    final choose = find.text('แตะเพื่อเลือกรูปภาพ');
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(find.text('receipt.png'), findsOneWidget);
    await tapReview();
    expect(find.text('ยืนยันข้อมูลคำขอ'), findsOneWidget);
    expect(find.text(description), findsWidgets);
    expect(find.text('receipt.png'), findsWidgets);
    await tester.tap(find.text('กลับไปแก้ไข'));
    await tester.pumpAndSettle();
    expect(requestKeys, isEmpty);
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).controller!.text,
      description,
    );

    await tapReview();
    await tester.tap(find.text('ยืนยันและส่งคำขอ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ยังยืนยันผลการส่งไม่ได้'), findsOneWidget);
    await tapReview();
    await tester.tap(find.text('ยืนยันและส่งคำขอ'));
    await tester.pumpAndSettle();
    expect(requestKeys, hasLength(2));
    expect(requestKeys[0], requestKeys[1]);
    expect(find.text('CASE-TEST'), findsOneWidget);
    await tester.tap(find.text('ติดตามที่ศูนย์ช่วยเหลือ'));
    await tester.pumpAndSettle();
    expect(trackingOpened, isTrue);
  });

  testWidgets(
    'phone viewport preserves evidence on cancel and allows removal',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final first = BuyerSupportEvidence('first.png', Uint8List.fromList([1]));
      final second = BuyerSupportEvidence(
        'second.webp',
        Uint8List.fromList([2]),
      );
      final invalid = BuyerSupportEvidence(
        'too-large.jpg',
        Uint8List(BuyerSupportEvidence.sizeLimit + 1),
      );
      final picks = <BuyerSupportEvidence?>[null, first, null, invalid, second];
      await tester.pumpWidget(
        MaterialApp(
          home: BuyerOrderSupportPage(
            details: _details,
            openHelp: () {},
            pickEvidence: () async => picks.removeAt(0),
            submit: (_, _, _, _) async =>
                throw StateError('Choosing evidence must not submit a case'),
          ),
        ),
      );
      final choose = find.text('แตะเพื่อเลือกรูปภาพ');
      final replace = find.text('เปลี่ยนรูปภาพ');
      await tester.scrollUntilVisible(
        choose,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );

      Future<void> press(Finder target) async {
        await Scrollable.ensureVisible(tester.element(target), alignment: 0.4);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await press(choose);
      expect(choose, findsOneWidget);
      expect(find.text('first.png'), findsNothing);
      await press(choose);
      expect(find.text('first.png'), findsOneWidget);
      await press(replace);
      expect(find.text('first.png'), findsOneWidget);
      await press(replace);
      expect(find.textContaining('ขนาดไม่เกิน 4 MB'), findsOneWidget);
      expect(find.text('first.png'), findsOneWidget);
      await press(replace);
      expect(find.text('first.png'), findsNothing);
      expect(find.text('second.webp'), findsOneWidget);
      await press(find.text('เอารูปออก'));
      expect(find.text('second.webp'), findsNothing);
      expect(choose, findsOneWidget);
    },
  );
}
