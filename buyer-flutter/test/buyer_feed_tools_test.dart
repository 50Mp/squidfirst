import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_entry.dart';

void main() {
  testWidgets('searches the preview and opens a result from another feed tab', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: BuyerFeedPreview()));
    await tester.tap(find.text('กำลังติดตาม'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ค้นหา'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'no result 1234');
    await tester.pumpAndSettle();
    expect(find.text('ไม่พบโพสต์ในข้อมูลตัวอย่าง'), findsOneWidget);
    await tester.tap(find.text('#FreeFire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Free Fire · ProGamer••91'));
    await tester.pumpAndSettle();
    expect(find.text('ProGamer••91'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets(
    'previews a local draft and restores text and audience when reopened',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: BuyerFeedPreview()));
      await tester.tap(find.byTooltip('สร้างโพสต์ใหม่'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'ดูตัวอย่าง'))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'เทคนิคเล่นเกมในฉบับร่าง');
      await tester.pumpAndSettle();
      await tester.tap(find.text('เพื่อน'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ดูตัวอย่าง'));
      await tester.pumpAndSettle();
      expect(find.text('ตัวอย่างโพสต์'), findsOneWidget);
      expect(find.text('การมองเห็นโพสต์ · เพื่อน'), findsOneWidget);
      await tester.tap(find.text('กลับไปเขียน'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ปิดหน้าเขียนโพสต์'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('สร้างโพสต์ใหม่'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'เทคนิคเล่นเกมในฉบับร่าง',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'เพื่อน'))
            .selected,
        isTrue,
      );
    },
  );
}
