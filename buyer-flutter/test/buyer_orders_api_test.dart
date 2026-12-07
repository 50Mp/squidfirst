import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:squidfirst_buyer/account_orders.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/order_history.dart';
import 'package:squidfirst_buyer/slip_recovery.dart';

void main() {
  final origin = Uri.parse('https://buyer.example.test/buyer-flutter/');

  test(
    'passes an expected price and one idempotency key when creating an order',
    () async {
      final api = BuyerOrdersApi(
        MockClient((request) async {
          expect(request.url.path, '/orders');
          expect(request.headers['idempotency-key'], 'fixture-request-key');
          expect(request.body, contains('"expected_price_usd":"1.99"'));
          return http.Response('{"id":"same-order"}', 201);
        }),
        origin,
      );
      final id = await api.createOrder(
        const BuyerProduct('product', 'Diamonds', 'free-fire', 'th', '1.99', [
          'UID',
        ]),
        {'UID': '123456789'},
        'fixture-request-key',
      );
      expect(id, 'same-order');
    },
  );

  test('uses a native session for authenticated requests and clears it on sign-out', () async {
    final auth = <String?>[];
    final api = BuyerOrdersApi(
      MockClient((request) async {
        auth.add(request.headers['authorization']);
        if (request.url.path == '/auth/login') {
          return http.Response(
            '{}',
            200,
            headers: {
              'set-cookie':
                  'squid_session=fixture-only; HttpOnly; Secure; Path=/',
            },
          );
        }
        if (request.url.path == '/auth/logout') return http.Response('{}', 200);
        return http.Response('{"data":[]}', 200);
      }),
      origin,
    );
    await api.signIn('buyer', 'fixture-password', native: true);
    await api.orders();
    await api.signOut();
    await api.orders();
    expect(auth, [null, 'Bearer fixture-only', 'Bearer fixture-only', null]);
  });

  test('reads the active account and its history through same-origin routes', () async {
    final paths = <String>[];
    final api = BuyerOrdersApi(
      MockClient((request) async {
        expect(request.url.origin, origin.origin);
        expect(request.url.query, isEmpty);
        paths.add(request.url.path);
        if (request.url.path == '/auth/me') {
          return http.Response('{"user":{"username":"player3"}}', 200);
        }
        return http.Response(
          '''{"data":[{"id":"order-3","status":"issue","payment_verified":false,
        "name":"310 Diamonds","price_usd":"1.00","created_at":"2026-12-05T01:00:00Z"}]}''',
          200,
        );
      }),
      origin,
    );
    final account = await api.account();
    expect(paths, ['/auth/me', '/orders']);
    expect(account.username, 'player3');
    expect(account.orders.single.id, 'order-3');
    expect(account.orders.single.status, HistoryFilter.action);
  });

  test(
    'does not request account history when the session is missing',
    () async {
      final api = BuyerOrdersApi(
        MockClient((request) async {
          expect(request.url.path, '/auth/me');
          return http.Response('{}', 401);
        }),
        origin,
      );
      await expectLater(api.account(), throwsA(isA<BuyerSignInRequired>()));
    },
  );

  test('loads a rejected receipt and posts only to that order', () async {
    final api = BuyerOrdersApi(
      MockClient((request) async {
        if (request.method == 'POST') {
          expect(request.url.path, '/orders/order-3/receipts');
          expect(request.headers['content-type'], 'image/png');
          expect(request.bodyBytes, [1, 2]);
          return http.Response('{"accepted":true}', 201);
        }
        expect(request.url.path, '/orders/order-3');
        return http.Response(
          '''{"id":"order-3","status":"issue","payment_verified":false,
        "details":{"name":"310 Diamonds","price_usd":"1.00","player":{"UID":"123456789"}},
        "slip_issue":{"customer_message":"Attach a clearer slip"}}''',
          200,
        );
      }),
      origin,
    );
    final details = await api.detail('order-3');
    expect(details.slip?.reason, 'Attach a clearer slip');
    expect(details.hasDuplicateSlip, isFalse);
    expect(details.slip?.recipient, 'UID: 12345•••');
    await api.uploadSlip(
      details.summary.id,
      SlipFile('slip.png', Uint8List.fromList([1, 2])),
    );
  });

  test('recognizes only an active duplicate-slip review', () async {
    var status = 'issue';
    var verified = false;
    final api = BuyerOrdersApi(
      MockClient(
        (request) async => http.Response(
          '{"id":"order-26","status":"$status","payment_verified":$verified,'
          '"details":{"name":"310 Diamonds","price_usd":"1.00"},'
          '"slip_issue":{"reason":"duplicate_slip","customer_message":"Review the original slip"}}',
          200,
        ),
      ),
      origin,
    );
    final duplicate = await api.detail('order-26');
    expect(duplicate.hasDuplicateSlip, isTrue);
    expect(duplicate.slipIssueMessage, 'Review the original slip');
    status = 'payment_review';
    expect((await api.detail('order-26')).hasDuplicateSlip, isFalse);
    status = 'issue';
    verified = true;
    expect((await api.detail('order-26')).hasDuplicateSlip, isFalse);
  });
}
