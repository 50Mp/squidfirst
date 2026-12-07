import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidfirst_buyer/main.dart';

void main() {
  testWidgets('captures the F05 preview on the reference phone width', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1140));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await (FontLoader(
        'Buyer Noto Sans Thai',
      )..addFont(rootBundle.load('assets/NotoSansThai.ttf'))).load();
    });
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: boundary, child: const BuyerPreview()),
    );
    await tester.tap(find.text('เปิด F05 ด้วยข้อมูลจำลอง'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/slip-mascot.jpg'),
        tester.element(find.byType(Image).first),
      );
    });
    await tester.pumpAndSettle();
    expect(find.text('สลิปถูกตีกลับ'), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (!const bool.fromEnvironment('CAPTURE_F05')) return;
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('../artifacts/buyer-flutter-f05.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  });
}
