import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'account_orders.dart';
import 'buyer_design.dart';
import 'buyer_display_settings.dart';
import 'buyer_delivery.dart';
import 'buyer_duplicate_payment.dart';
import 'buyer_checkout.dart';
import 'buyer_entry.dart';
import 'buyer_home.dart';
import 'buyer_help.dart';
import 'buyer_order_support.dart';
import 'buyer_order_recovery.dart';
import 'buyer_notifications.dart';
import 'buyer_notification_settings.dart';
import 'buyer_orders_api.dart';
import 'buyer_post_draft.dart';
import 'buyer_privacy.dart';
import 'buyer_refund.dart';
import 'order_history.dart';
import 'slip_recovery.dart';

void main() {
  final nativeOrigin = Uri.tryParse(
    const String.fromEnvironment('BUYER_API_ORIGIN'),
  );
  final windowsFixture =
      kDebugMode &&
      defaultTargetPlatform == TargetPlatform.windows &&
      const bool.fromEnvironment('BUYER_WINDOWS_LOOPBACK') &&
      nativeOrigin?.scheme == 'http' &&
      nativeOrigin?.host == '127.0.0.1';
  final validNativeOrigin =
      !kIsWeb &&
      nativeOrigin != null &&
      (nativeOrigin.scheme == 'https' || windowsFixture) &&
      nativeOrigin.host.isNotEmpty &&
      nativeOrigin.userInfo.isEmpty;
  if (kIsWeb && const bool.fromEnvironment('BUYER_WEB_SESSION')) {
    final initialUri = Uri.base;
    runApp(
      _LiveBuyer(
        origin: initialUri,
        native: false,
        initialAccount: initialUri.fragment == 'account',
      ),
    );
  } else if (validNativeOrigin) {
    runApp(_LiveBuyer(origin: nativeOrigin, native: true));
  } else {
    runApp(const BuyerPreview());
  }
}

class BuyerPreview extends StatelessWidget {
  const BuyerPreview({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SQUID FIRST Buyer',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Buyer Noto Sans Thai'),
    home: const _PreviewMenu(),
  );
}

class _LiveBuyer extends StatefulWidget {
  const _LiveBuyer({
    required this.origin,
    required this.native,
    this.initialAccount = false,
  });
  final Uri origin;
  final bool native, initialAccount;

  @override
  State<_LiveBuyer> createState() => _LiveBuyerState();
}

class _LiveBuyerState extends State<_LiveBuyer> {
  final _client = http.Client();
  final _postDraft = BuyerPostDraft();
  late final _api = BuyerOrdersApi(_client, widget.origin);
  BuyerDisplayPreferences _display = BuyerDisplayPreferences.standard;
  int _displayRequest = 0;

  @override
  void initState() {
    super.initState();
    _reloadDisplay();
  }

  void _applyDisplay(BuyerDisplayPreferences value) {
    _displayRequest++;
    if (mounted) setState(() => _display = value);
  }

  Future<void> _reloadDisplay() async {
    final request = ++_displayRequest;
    try {
      final result = await _api.displaySettings();
      if (mounted && request == _displayRequest) {
        _applyDisplay(result.preferences);
      }
    } catch (_) {
      // Signed-out or offline sessions keep their current font and motion settings.
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SQUID FIRST Buyer',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'Buyer Noto Sans Thai',
      pageTransitionsTheme:
          _display.reduceMotion ||
              (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
          ? PageTransitionsTheme(
              builders: {
                for (final platform in TargetPlatform.values)
                  platform: const BuyerInstantTransitions(),
              },
            )
          : const PageTransitionsTheme(),
    ),
    builder: (context, child) => MediaQuery(
      data: _display.applyTo(MediaQuery.of(context)),
      child: child!,
    ),
    themeAnimationDuration: _display.reduceMotion
        ? Duration.zero
        : kThemeAnimationDuration,
    initialRoute: '/',
    home: Builder(
      builder: (page) =>
          widget.initialAccount ? _accountPage(page) : _homePage(page),
    ),
  );

  Widget _accountPage(BuildContext page) => AccountOrdersPage(
    loadAccount: _api.account,
    loadProfile: _api.profile,
    saveProfile: _api.saveProfile,
    openStore: () => _store(page),
    openHome: () => _home(page),
    openFeed: () => _feed(page),
    openHistory: () => _history(page),
    openNotifications: _notificationSettings,
    openPrivacy: _privacy,
    openDisplaySettings: _displaySettings,
    openHelp: _support,
    signIn: () => _signIn(page),
    signOut: () async {
      await _api.signOut();
      _postDraft.clear();
      _applyDisplay(BuyerDisplayPreferences.standard);
    },
  );

  Future<void> _signIn(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => BuyerSignInPage(
            api: _api,
            native: widget.native,
            onSignedIn: () {
              _postDraft.clear();
              _reloadDisplay();
            },
          ),
        ),
      );

  Widget _homePage(BuildContext home, {String? supportOrderId}) =>
      BuyerHomePage(
        api: _api,
        shop: () => _store(home),
        history: () => _history(home),
        select: (p) => _checkout(home, p),
        account: () => _account(home),
        feed: () => _feed(home),
        supportOrderId: supportOrderId,
      );

  Future<void> _orderSupport(BuildContext context, BuyerOrderDetails details) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (page) => BuyerOrderSupportPage(
            details: details,
            openHelp: () => _support(page, order: details.summary),
            pickEvidence: _pickSupportEvidence,
            submit: (issue, description, key, evidence) => _api.openSupportCase(
              details.summary.id,
              issue,
              description,
              key,
              evidence: evidence,
            ),
            navigation: BuyerOrderNavigation(
              openHome: () => _home(page),
              openStore: () => _store(page),
              openFeed: () => _feed(page),
              openAccount: () => _account(page),
            ),
          ),
        ),
      );

  Future<void> _support(BuildContext context, {HistoryOrder? order}) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (page) => BuyerHelpPage(
            order: order,
            loadCases: () => _api.supportCases(orderId: order?.id),
            openAccount: () => _account(page),
            openCaseOrder: (id) => _history(page, initialOrderId: id),
            openOrder: order == null
                ? null
                : () => _history(page, initialOrderId: order.id),
            openChat: () => Navigator.of(page).push<void>(
              MaterialPageRoute<void>(
                builder: (chat) => _homePage(chat, supportOrderId: order?.id),
              ),
            ),
          ),
        ),
      );

  Future<void> _account(BuildContext context) =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: _accountPage));

  Future<void> _feed(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (page) => BuyerFeedPreview(
        draft: _postDraft,
        allowFriends: () async =>
            (await _api.privacySettings()).preferences.feedSharing,
        navigation: BuyerOrderNavigation(
          activeTab: 'feed',
          dark: true,
          openHome: () => _home(page),
          openStore: () => _store(page),
          openOrders: () => _history(page),
          openAccount: () => _account(page),
        ),
      ),
    ),
  );

  Future<void> _history(BuildContext context, {String? initialOrderId}) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (history) => OrderHistoryPage(
            loadOrders: _api.orders,
            openOrder: (order) => _openOrder(history, order.id),
            initialOrderId: initialOrderId,
            openAccount: () => _account(history),
            navigation: BuyerOrderNavigation(
              openHome: () => _home(history),
              openFeed: () => _feed(history),
              openStore: () => _store(history),
              openAccount: () => _account(history),
            ),
          ),
        ),
      );

  Future<void> _home(BuildContext context) =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: _homePage));

  Future<void> _store(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (store) => BuyerStorePage(
        api: _api,
        select: (product) => _checkout(store, product, fromStore: true),
        openAccount: () => _account(store),
        openNotifications: () => _notifications(store),
        navigation: BuyerOrderNavigation(
          activeTab: 'store',
          openHome: () => _home(store),
          openFeed: () => _feed(store),
          openOrders: () => _history(store),
          openAccount: () => _account(store),
        ),
      ),
    ),
  );

  Future<void> _notifications(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (page) => BuyerNotificationsPage(
            loadOrders: _api.orders,
            signIn: () => _signIn(page),
            openOrder: (id) => _history(page, initialOrderId: id),
            openAccount: () => _account(page),
            openSettings: () => _notificationSettings(page),
            navigation: BuyerOrderNavigation(
              activeTab: '',
              openHome: () => _home(page),
              openStore: () => _store(page),
              openFeed: () => _feed(page),
              openOrders: () => _history(page),
              openAccount: () => _account(page),
            ),
          ),
        ),
      );

  Future<void> _notificationSettings(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => BuyerNotificationSettingsPage(
            load: _api.notificationSettings,
            save: _api.saveNotificationSettings,
          ),
        ),
      );

  Future<void> _privacy(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => BuyerPrivacyPage(
            load: _api.privacySettings,
            save: _api.savePrivacySettings,
          ),
        ),
      );

  Future<void> _displaySettings(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => BuyerDisplaySettingsPage(
            load: _api.displaySettings,
            save: (preferences) async {
              final saved = await _api.saveDisplaySettings(preferences);
              _applyDisplay(saved.preferences);
              return saved;
            },
          ),
        ),
      );

  Future<void> _checkout(
    BuildContext context,
    BuyerProduct product, {
    bool fromStore = false,
  }) async {
    var returnToStore = false;
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => BuyerCheckoutPage(
          api: _api,
          product: product,
          onReturnToStore: () => returnToStore = true,
        ),
      ),
    );
    if (!context.mounted) return;
    if (id != null) {
      await _history(context, initialOrderId: id);
    } else if (returnToStore && !fromStore) {
      await _store(context);
    }
  }

  Future<void> _openOrder(BuildContext context, String id) async {
    Future<BuyerOrderDetails> read() =>
        _api.detail(id).timeout(const Duration(seconds: 12));
    BuyerOrderDetails? result;
    try {
      result = await read();
    } catch (error) {
      if (!context.mounted) return;
      final recoverable = switch (error) {
        TimeoutException() || http.ClientException() => true,
        BuyerApiFailure(:final status) =>
          status == 408 || status == 429 || status >= 500,
        _ => false,
      };
      if (!recoverable) {
        final message = switch (error) {
          BuyerSignInRequired() => 'เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง',
          BuyerApiFailure(status: 404) =>
            'ไม่พบออเดอร์นี้ กรุณากลับไปตรวจรายการออเดอร์',
          _ => 'เปิดออเดอร์ไม่สำเร็จ กรุณาลองใหม่',
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
        return;
      }
      result = await Navigator.of(context).push<BuyerOrderDetails>(
        MaterialPageRoute<BuyerOrderDetails>(
          builder: (page) => BuyerOrderRecoveryPage(
            orderId: id,
            readOrder: read,
            openHome: () => _home(page),
            openHelp: () => _support(page),
            navigation: BuyerOrderNavigation(
              openHome: () => _home(page),
              openFeed: () => _feed(page),
              openStore: () => _store(page),
              openAccount: () => _account(page),
            ),
          ),
        ),
      );
    }
    final details = result;
    if (!context.mounted || details == null) return;
    if (details.orderStatus == 'refunded') {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (page) => BuyerRefundPage(
            details: details,
            loadCases: () => _api.supportCases(orderId: id),
            gameIcon: buyerGameIcon(details.gameId ?? ''),
            openHelp: () => _support(page, order: details.summary),
            navigation: BuyerOrderNavigation(
              openHome: () => _home(page),
              openFeed: () => _feed(page),
              openStore: () => _store(page),
              openAccount: () => _account(page),
            ),
          ),
        ),
      );
      return;
    }
    if (details.hasDuplicateSlip) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (page) => BuyerDuplicatePaymentPage(
            details: details,
            gameIcon: buyerGameIcon(details.gameId ?? ''),
            openSupportRequest: () => _orderSupport(page, details),
            openHelpCenter: () => _support(page, order: details.summary),
            navigation: BuyerOrderNavigation(
              openHome: () => _home(page),
              openFeed: () => _feed(page),
              openStore: () => _store(page),
              openAccount: () => _account(page),
            ),
          ),
        ),
      );
      return;
    }
    final slip = details.slip;
    if (slip == null) {
      await _showOrderSummary(
        context,
        details.summary,
        openHelp: (sheet) => _orderSupport(sheet, details),
        openDelivery: details.canTrackDelivery
            ? (sheet) => Navigator.of(sheet).push<void>(
                MaterialPageRoute<void>(
                  builder: (page) => BuyerDeliveryPage(
                    initialOrder: details,
                    readOrder: read,
                    openSupport: (latest) => _orderSupport(page, latest),
                    gameIcon: buyerGameIcon(details.gameId ?? ''),
                    navigation: BuyerOrderNavigation(
                      openHome: () => _home(page),
                      openFeed: () => _feed(page),
                      openStore: () => _store(page),
                      openAccount: () => _account(page),
                    ),
                  ),
                ),
              )
            : null,
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (page) => SlipRecoveryPage(
          order: slip,
          initialState: details.state,
          onBack: () => Navigator.pop(page),
          onHelp: () => _orderSupport(page, details),
          pickSlip: _pickSlip,
          upload: _api.uploadSlip,
          readState: (id) async {
            final latest = await _api.detail(id);
            return (state: latest.state, reason: latest.slip?.reason);
          },
        ),
      ),
    );
  }
}

class _PreviewMenu extends StatefulWidget {
  const _PreviewMenu();

  @override
  State<_PreviewMenu> createState() => _PreviewMenuState();
}

class _PreviewMenuState extends State<_PreviewMenu> {
  static const _slipOrder = SlipOrder(
    id: 'SQ-DEMO-92044',
    package: 'Mobile Legends: 2,400 Diamonds',
    amount: r'$29.99 USD',
    recipient: 'UID: 89420••• (2104)',
    orderedAt: '14 ต.ค. 2024 14:32',
    reason: 'ภาพสลิปไม่ชัด กรุณาแนบสลิปที่เห็นเวลาชำระชัดเจน',
  );
  SlipOrderState _slipState = SlipOrderState.rejected;

  Future<List<HistoryOrder>> _orders() async => [
    HistoryOrder(
      id: _slipOrder.id,
      name: _slipOrder.package,
      amount: _slipOrder.amount,
      date: _slipOrder.orderedAt,
      status: _slipState == SlipOrderState.rejected
          ? HistoryFilter.action
          : HistoryFilter.progress,
      statusLabel: _slipState == SlipOrderState.rejected
          ? 'สลิปถูกตีกลับ'
          : 'รอตรวจหลักฐาน',
      description: _slipState == SlipOrderState.rejected
          ? _slipOrder.reason
          : 'ร้านได้รับหลักฐานแล้ว',
    ),
    const HistoryOrder(
      id: 'SQ-GEAR-001',
      name: 'ถุงมือนิ้วเล่นเกม SQUID Finger Sleeves',
      amount: '฿189.00',
      date: 'วันนี้ • 10:15 น.',
      status: HistoryFilter.progress,
      statusLabel: 'กำลังเตรียมจัดส่ง',
      description: 'ชำระเงินสำเร็จ',
      gear: true,
    ),
    const HistoryOrder(
      id: 'SQ-92044-TH',
      name: 'Mobile Legends: Bang Bang 2,400 Diamonds',
      amount: '฿1,090.00',
      date: '14 ต.ค. 2024 14:40 น.',
      status: HistoryFilter.completed,
      statusLabel: 'ส่งมอบสำเร็จ',
      description: 'ชำระเงินสำเร็จ',
    ),
  ];

  Future<void> _openOrder(HistoryOrder selected) async {
    if (selected.id == _slipOrder.id && _slipState == SlipOrderState.rejected) {
      await _openSlip();
      return;
    }
    if (mounted) await _showOrderSummary(context, selected);
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => OrderHistoryPage(
          loadOrders: _orders,
          openOrder: _openOrder,
          preview: true,
        ),
      ),
    );
  }

  Future<void> _openAccount() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AccountOrdersPage(
          loadAccount: () async => BuyerAccountOrders(
            username: 'Player••57',
            orders: await _orders(),
          ),
          openHistory: _openHistory,
          preview: true,
        ),
      ),
    );
  }

  Future<void> _openSlip() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (page) => SlipRecoveryPage(
          order: _slipOrder,
          onBack: () => Navigator.pop(page),
          pickSlip: _pickSlip,
          upload: (_, _) async {
            _slipState = SlipOrderState.inReview;
          },
          readState: (_) async =>
              (state: _slipState, reason: _slipOrder.reason),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SQUID FIRST Buyer · พรีวิว')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: _openAccount,
            child: const Text('เปิดบัญชีด้วยข้อมูลจำลอง'),
          ),
          const SizedBox(height: BuyerDesign.space),
          FilledButton(
            onPressed: _openHistory,
            child: const Text('เปิดประวัติออเดอร์ด้วยข้อมูลจำลอง'),
          ),
          const SizedBox(height: BuyerDesign.space),
          FilledButton(
            onPressed: () async => _openOrder((await _orders()).first),
            child: const Text('เปิด F05 ด้วยข้อมูลจำลอง'),
          ),
        ],
      ),
    ),
  );
}

Future<SlipFile?> _pickSlip() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['png', 'jpg', 'jpeg', 'pdf'],
  );
  if (files.isEmpty) return null;
  final file = files.single;
  return SlipFile(
    file.name,
    await file.xFile.length() > 5 * 1024 * 1024
        ? Uint8List(0)
        : await file.readAsBytes(),
  );
}

Future<BuyerSupportEvidence?> _pickSupportEvidence() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
  );
  if (files.isEmpty) return null;
  final file = files.single;
  return BuyerSupportEvidence(
    file.name,
    await file.xFile.length() > BuyerSupportEvidence.sizeLimit
        ? Uint8List(0)
        : await file.readAsBytes(),
  );
}

Future<void> _showOrderSummary(
  BuildContext context,
  HistoryOrder selected, {
  void Function(BuildContext)? openHelp,
  void Function(BuildContext)? openDelivery,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheet) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('สถานะคำสั่งซื้อ', style: BuyerDesign.title),
            const SizedBox(height: 16),
            if (openDelivery != null) ...[
              TextButton(
                onPressed: () => openDelivery(sheet),
                style: BuyerDesign.secondary(),
                child: const Text('ติดตามการส่งมอบ'),
              ),
              const SizedBox(height: 8),
            ],
            Text('รหัสคำสั่งซื้อ: ${selected.id}', style: BuyerDesign.body),
            Text(selected.name, style: BuyerDesign.body),
            Text(selected.amount, style: BuyerDesign.title),
            Text(selected.statusLabel, style: BuyerDesign.caption),
            const SizedBox(height: 16),
            if (openHelp != null) ...[
              FilledButton(
                onPressed: () => openHelp(sheet),
                style: BuyerDesign.primaryAction(),
                child: const Text('ขอความช่วยเหลือ'),
              ),
              const SizedBox(height: 8),
            ],
            TextButton(
              onPressed: () => Navigator.pop(sheet),
              style: BuyerDesign.secondary(),
              child: const Text('ปิดหน้าต่าง'),
            ),
          ],
        ),
      ),
    ),
  );
}
