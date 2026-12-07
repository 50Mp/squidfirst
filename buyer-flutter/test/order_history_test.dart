import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/main.dart';

void main() {
  testWidgets(
    'opens the matching order and preserves history filters on return',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const BuyerPreview());
      await tester.tap(find.text('เปิดประวัติออเดอร์ด้วยข้อมูลจำลอง'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ต้องทำต่อ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '92044');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('SQ-DEMO-92044'), findsOneWidget);
      await tester.tap(find.text('ตรวจสอบรายการเดิม'));
      await tester.pumpAndSettle();
      expect(find.text('สลิปถูกตีกลับ'), findsOneWidget);
      expect(find.text('SQ-DEMO-92044'), findsOneWidget);
      await tester.tap(find.text('กลับไปประวัติคำสั่งซื้อ'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ChoiceChip, 'ต้องทำต่อ').evaluate().single.widget,
        isA<ChoiceChip>().having((chip) => chip.selected, 'selected', true),
      );
      expect(find.text('92044'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'not-found');
      await tester.pumpAndSettle();
      expect(find.text('ไม่พบคำสั่งซื้อที่ค้นหา'), findsOneWidget);
    },
  );
}
