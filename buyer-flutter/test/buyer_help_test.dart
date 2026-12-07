import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_help.dart';
import 'package:squidfirst_buyer/order_history.dart';

void main() {
  testWidgets(
    'FAQ search matches answers and combines with a clearable topic',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BuyerHelpPage(openAccount: () {}, openChat: () {}),
        ),
      );
      expect(find.text('5 คำถาม'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  เซิร์ฟเวอร์  ');
      await tester.pump();
      expect(find.text('พบ 1 คำถาม'), findsOneWidget);
      final question = find.text('วิธีดู User ID และ Server ID ของแต่ละเกม');
      await tester.ensureVisible(question);
      await tester.tap(question);
      await tester.pump();
      expect(find.textContaining('ตำแหน่งรหัสผู้เล่น'), findsOneWidget);
      await tester.tap(find.text('ชำระเงิน'));
      await tester.pump();
      expect(find.text('ไม่พบคำถาม ลองค้นหาด้วยคำอื่น'), findsOneWidget);
      await tester.tap(find.text('ชำระเงิน'));
      await tester.pump();
      expect(question, findsOneWidget);
      expect(find.textContaining('ตำแหน่งรหัสผู้เล่น'), findsNothing);
    },
  );

  testWidgets('contextual help shows and opens the same order', (tester) async {
    const order = HistoryOrder(
      id: 'test-order-12',
      name: 'Free Fire 310 Diamonds',
      amount: '100',
      date: '',
      status: HistoryFilter.progress,
      statusLabel: 'รอตรวจสอบสลิป',
      description: '',
    );
    var orderOpened = false;
    var chatOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: BuyerHelpPage(
          openAccount: () {},
          openChat: () => chatOpened = true,
          order: order,
          openOrder: () => orderOpened = true,
        ),
      ),
    );
    expect(find.text('คำสั่งซื้อ test-order-12'), findsOneWidget);
    await tester.tap(find.text('ดูรายละเอียดความคืบหน้า'));
    expect(orderOpened, isTrue);
    final chat = find.text('แชทกับฝ่ายช่วยเหลือ');
    await tester.scrollUntilVisible(
      chat,
      200,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.tap(chat);
    expect(chatOpened, isTrue);
  });
}
