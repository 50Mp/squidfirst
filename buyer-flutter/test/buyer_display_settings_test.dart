import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/buyer_display_settings.dart';

void main() {
  test(
    'keeps system scaling and reduced motion when applying Buyer preferences',
    () {
      const device = MediaQueryData(
        textScaler: TextScaler.linear(1.2),
        disableAnimations: true,
      );
      final settings = const BuyerDisplayPreferences(
        150,
        false,
      ).applyTo(device);
      expect(settings.textScaler.scale(20), 36);
      expect(settings.disableAnimations, isTrue);
      expect(
        const BuyerDisplayPreferences(
          85,
          true,
        ).applyTo(const MediaQueryData()).disableAnimations,
        isTrue,
      );
      expect(const BuyerInstantTransitions().transitionDuration, Duration.zero);
    },
  );

  testWidgets(
    'previews the scale locally and applies it after saving at 320 px',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const defaults = BuyerDisplayPreferences.standard;
      var stored = defaults;
      var failOnce = true;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, updateApp) => MaterialApp(
            builder: (context, child) => MediaQuery(
              data: stored.applyTo(MediaQuery.of(context)),
              child: child!,
            ),
            home: BuyerDisplaySettingsPage(
              load: () async => BuyerDisplaySettingsData(stored, defaults),
              save: (value) async {
                if (failOnce) {
                  failOnce = false;
                  throw StateError('fixture error');
                }
                updateApp(() => stored = value);
                return BuyerDisplaySettingsData(stored, defaults);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final slider = tester.getRect(find.byType(Slider));
      await tester.tapAt(Offset(slider.right - 9, slider.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('ใหญ่พิเศษ (150%)'), findsOneWidget);
      final sample = tester.widget<Text>(
        find.text('ตัวอย่างเติม Mobile Legends สำเร็จ'),
      );
      expect(sample.textScaler!.scale(14), 21);
      expect(stored.textScale, 100);
      final save = find.text('บันทึกการตั้งค่าการแสดงผล');
      await tester.tap(find.byType(Switch));
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(stored.textScale, 100);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(stored.textScale, 150);
      expect(stored.reduceMotion, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
