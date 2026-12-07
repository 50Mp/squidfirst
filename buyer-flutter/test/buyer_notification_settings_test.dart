import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_notification_settings.dart';

void main() {
  testWidgets(
    'saves category channels, preserves edits on error and resets on an explicit save',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final defaults = BuyerNotificationPreferences({
        for (final category in BuyerNotificationCategory.values)
          category: const BuyerDeliveryPreference(false, {}),
      }, true);
      var stored = defaults;
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: BuyerNotificationSettingsPage(
            load: () async => BuyerNotificationSettingsData(stored, defaults),
            save: (value) async {
              if (++attempts == 1) throw StateError('fixture write failure');
              stored = value;
              return BuyerNotificationSettingsData(stored, defaults);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('จำเป็นต้องเปิด'), findsNWidgets(2));
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'ในแอป').first);
      await tester.pumpAndSettle();

      final save = find.widgetWithText(
        FilledButton,
        'บันทึกการตั้งค่าการแจ้งเตือน',
      );
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        find.text('บันทึกการตั้งค่าไม่สำเร็จ กรุณาลองอีกครั้ง'),
        findsOneWidget,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        stored.categories[BuyerNotificationCategory.recommendations]?.enabled,
        isTrue,
      );
      expect(
        stored.categories[BuyerNotificationCategory.recommendations]?.channels,
        {BuyerNotificationChannel.inApp},
      );
      expect(find.text('บันทึกการตั้งค่าเรียบร้อยแล้ว'), findsOneWidget);

      await tester.tap(find.text('คืนค่าตามมาตรฐานแนะนำ'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        stored.categories[BuyerNotificationCategory.recommendations]?.enabled,
        isFalse,
      );
      expect(stored.quietHours, isTrue);
    },
  );
}
