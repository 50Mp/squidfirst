import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_entry.dart';
import 'package:squidfirst_buyer/buyer_privacy.dart';

void main() {
  testWidgets(
    'only a save applies privacy settings and reset returns to private defaults',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const defaults = BuyerPrivacyPreferences(
        feedSharing: false,
        marketingAllowed: false,
      );
      var stored = defaults;
      await tester.pumpWidget(
        MaterialApp(
          home: BuyerPrivacyPage(
            load: () async => BuyerPrivacyData(stored, defaults),
            save: (value) async {
              stored = value;
              return BuyerPrivacyData(stored, defaults);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).first);
      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();
      expect(stored.feedSharing, isFalse);
      expect(stored.marketingAllowed, isFalse);
      final save = find.text('บันทึกการตั้งค่าความเป็นส่วนตัว');
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(stored.feedSharing, isTrue);
      expect(stored.marketingAllowed, isTrue);
      await tester.tap(find.text('รีเซ็ตสิทธิ์'));
      await tester.pumpAndSettle();
      expect(stored.marketingAllowed, isTrue);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(stored.toJson(), defaults.toJson());
    },
  );

  testWidgets(
    'a revoked or unavailable audience permission removes the selected friends audience',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var allowed = true;
      await tester.pumpWidget(
        MaterialApp(
          home: BuyerFeedPreview(
            allowFriends: () async {
              if (!allowed) throw StateError('permission unavailable');
              return true;
            },
          ),
        ),
      );
      await tester.tap(find.byTooltip('สร้างโพสต์ใหม่'));
      await tester.pumpAndSettle();
      final friends = find.widgetWithText(ChoiceChip, 'เพื่อน');
      await tester.tap(friends);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(friends).selected, isTrue);
      await tester.tap(find.byTooltip('ปิดหน้าเขียนโพสต์'));
      await tester.pumpAndSettle();
      allowed = false;
      await tester.tap(find.byTooltip('สร้างโพสต์ใหม่'));
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(friends).onSelected, isNull);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'เฉพาะฉัน'))
            .selected,
        isTrue,
      );
    },
  );
}
