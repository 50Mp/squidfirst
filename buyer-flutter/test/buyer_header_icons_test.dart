import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:squidfirst_buyer/account_orders.dart';
import 'package:squidfirst_buyer/buyer_checkout.dart';
import 'package:squidfirst_buyer/buyer_entry.dart';
import 'package:squidfirst_buyer/buyer_orders_api.dart';
import 'package:squidfirst_buyer/order_history.dart';

void main() {
  final api = BuyerOrdersApi(
    MockClient((_) async => http.Response('{"data":[]}', 200)),
    Uri.parse('https://buyer.example.test'),
  );

  Future<void> open(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context)
                    .push<void>(MaterialPageRoute<void>(builder: (_) => page)),
                child: const Text('เปิดหน้า'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('เปิดหน้า'));
    await tester.pumpAndSettle();
  }

  Finder headerIcon(String asset) => find.descendant(
    of: find.byType(AppBar),
    matching: find.byWidgetPredicate((widget) {
      if (widget is! SvgPicture) return false;
      final loader = widget.bytesLoader;
      return loader is SvgAssetLoader &&
          loader.assetName == 'assets/$asset.svg';
    }),
  );

  testWidgets('BUY-03 shows the Stitch header bag on a pushed route', (
    tester,
  ) async {
    var opened = false;
    await open(
      tester,
      BuyerStorePage(
        api: api,
        select: (_) async {},
        openAccount: () => opened = true,
      ),
    );
    expect(headerIcon('store_header'), findsOneWidget);
    expect(headerIcon('store_profile'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    await tester.tap(find.byTooltip('บัญชีผู้ใช้'));
    expect(opened, isTrue);
  });

  testWidgets('BUY-17 has the Stitch back arrow and returns to its caller', (
    tester,
  ) async {
    await open(
      tester,
      BuyerCheckoutPage(
        api: api,
        product: const BuyerProduct(
          'ff',
          'Diamonds',
          'free-fire',
          'th',
          '1.99',
          ['UID'],
        ),
      ),
    );
    expect(headerIcon('history_back'), findsOneWidget);
    expect(headerIcon('person'), findsOneWidget);
    expect(tester.widget<AppBar>(find.byType(AppBar)).centerTitle, isTrue);
    await tester.tap(find.byTooltip('ย้อนกลับ'));
    await tester.pumpAndSettle();
    expect(find.text('เปิดหน้า'), findsOneWidget);
  });

  testWidgets('BUY-02 does not get a Material back arrow when pushed', (
    tester,
  ) async {
    await open(tester, const BuyerFeedPreview());
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('สำหรับคุณ'), findsOneWidget);
    final forYou = find.ancestor(
      of: find.text('สำหรับคุณ'),
      matching: find.byType(Semantics),
    );
    expect(
      forYou.evaluate().any(
        (node) => (node.widget as Semantics).properties.selected == true,
      ),
      isTrue,
    );
    await tester.tap(find.text('กำลังติดตาม'));
    await tester.pumpAndSettle();
    expect(find.text('Gamer••19'), findsOneWidget);
  });

  testWidgets('the sign-in back button uses the same chevron', (tester) async {
    await open(tester, BuyerSignInPage(api: api, native: false));
    expect(headerIcon('history_back'), findsOneWidget);
    await tester.tap(find.byTooltip('ย้อนกลับ'));
    await tester.pumpAndSettle();
    expect(find.text('เปิดหน้า'), findsOneWidget);
  });

  testWidgets('BUY-05 does not get a Material back arrow when pushed', (
    tester,
  ) async {
    await open(
      tester,
      AccountOrdersPage(
        loadAccount: () async =>
            const BuyerAccountOrders(username: 'Squid', orders: []),
        openHistory: () async {},
      ),
    );
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('ออเดอร์ล่าสุด'), findsOneWidget);
    expect(tester.widget<AppBar>(find.byType(AppBar)).toolbarHeight, 56);
  });

  testWidgets(
    'BUY-04 retains its Stitch back and filter icons and opens the account',
    (tester) async {
      var opened = false;
      await open(
        tester,
        OrderHistoryPage(
          loadOrders: () async => [],
          openOrder: (_) async {},
          navigation: TextButton(
            onPressed: () => opened = true,
            child: const Text('ไปบัญชี'),
          ),
          openAccount: () => opened = true,
        ),
      );
      expect(headerIcon('history_back'), findsOneWidget);
      expect(headerIcon('history_filter'), findsOneWidget);
      expect(headerIcon('history_profile'), findsOneWidget);
      expect(
        tester.getSize(find.byTooltip('โปรไฟล์ส่วนตัว')),
        const Size(44, 44),
      );
      await tester.tap(find.byTooltip('โปรไฟล์ส่วนตัว'));
      expect(opened, isTrue);
      opened = false;
      await tester.tap(find.text('ไปบัญชี'));
      expect(opened, isTrue);
    },
  );
}
