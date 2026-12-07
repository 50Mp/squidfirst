import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:squidfirst_buyer/buyer_checkout.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/buyer_recipient_review.dart';

void main() {
  testWidgets(
    'BUY-24 repairs a missing then a rejected Zone without changing UID',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1050));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final requests = <Map<String, dynamic>>[];
      final api = BuyerOrdersApi(
        MockClient((request) async {
          expect(request.url.path, '/orders');
          requests.add(jsonDecode(request.body) as Map<String, dynamic>);
          if (requests.length == 1) {
            return http.Response(
              '{"code":"recipient_invalid","fields":["Zone"]}',
              400,
            );
          }
          return http.Response('{"id":"corrected-order"}', 201);
        }),
        Uri.parse('https://buyer.example.test'),
      );
      String? orderId;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                orderId = await Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => BuyerCheckoutPage(
                      api: api,
                      product: const BuyerProduct(
                        'mlbb',
                        'Diamonds',
                        'mobile-legends-bang-bang',
                        'th',
                        '1.99',
                        ['UID', 'Zone'],
                      ),
                    ),
                  ),
                );
              },
              child: const Text('เปิด Checkout'),
            ),
          ),
        ),
      );

      Future<void> tapText(String text) async {
        final target = find.text(text);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final checkout = find.byType(BuyerCheckoutPage);
      final correction = find.byType(BuyerRecipientReviewPage);
      Finder field(Finder page, int index) => find
          .descendant(of: page, matching: find.byType(TextFormField))
          .at(index);
      await tapText('เปิด Checkout');
      await tester.enterText(field(checkout, 0), '12345678');
      await tapText('ฉันตรวจแล้วว่าไอดีเกมและยอดถูกต้อง');
      await tapText('ไปชำระเงิน · \$1.99 USD');
      expect(correction, findsOneWidget);
      expect(requests, isEmpty);
      expect(
        tester.widget<TextFormField>(field(correction, 0)).controller!.text,
        '12345678',
      );
      await tester.enterText(field(correction, 1), '9999');
      await tapText('ตรวจสอบข้อมูลอีกครั้ง');
      expect(requests, isEmpty);

      await tapText('ฉันตรวจแล้วว่าไอดีเกมและยอดถูกต้อง');
      await tapText('ไปชำระเงิน · \$1.99 USD');
      expect(correction, findsOneWidget);
      await tapText('ตรวจสอบข้อมูลอีกครั้ง');
      expect(
        find.text('กรุณาแก้ข้อมูลช่องนี้ก่อนดำเนินการต่อ'),
        findsOneWidget,
      );
      expect(requests, hasLength(1));
      await tester.enterText(field(correction, 1), '2104');
      await tapText('ตรวจสอบข้อมูลอีกครั้ง');
      expect(requests, hasLength(1));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );

      await tapText('ฉันตรวจแล้วว่าไอดีเกมและยอดถูกต้อง');
      await tapText('ไปชำระเงิน · \$1.99 USD');
      expect(orderId, 'corrected-order');
      expect(requests.last['player'], {'UID': '12345678', 'Zone': '2104'});
      expect(requests.last['expected_price_usd'], '1.99');
    },
  );
}
