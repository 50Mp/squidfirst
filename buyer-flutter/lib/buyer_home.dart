import 'package:flutter/material.dart';

import 'buyer_checkout.dart';
import 'buyer_design.dart';
import 'buyer_orders_api.dart';

/// Buyer chat entry from BUY-01. Suggestions come from the live catalog.
class BuyerHomePage extends StatefulWidget {
  const BuyerHomePage({
    super.key,
    required this.api,
    required this.shop,
    required this.history,
    required this.select,
    this.account,
    this.feed,
    this.supportOrderId,
  });
  final BuyerOrdersApi api;
  final VoidCallback shop, history;
  final VoidCallback? account, feed;
  final String? supportOrderId;
  final Future<void> Function(BuyerProduct) select;

  @override
  State<BuyerHomePage> createState() => _BuyerHomePageState();
}

class _BuyerHomePageState extends State<BuyerHomePage> {
  final _text = TextEditingController();
  List<BuyerChatMessage> _messages = [];
  late final Future<List<BuyerProduct>> _catalog = widget.api.products();
  String? _error, _key;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.supportOrderId case final id?) {
      _text.text = 'ขอความช่วยเหลือเกี่ยวกับออเดอร์ $id';
    }
    _refresh();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final messages = await widget.api.chat();
      if (mounted) {
        setState(() {
          _messages = messages;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _messages = [];
          _error = 'เปิดแชทไม่สำเร็จ กรุณาเข้าสู่ระบบหรือลองใหม่';
        });
      }
    }
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (_busy || message.isEmpty) return;
    final key = _key ??= buyerRequestKey();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.sendChat(message, key);
      if (!mounted) return;
      _text.clear();
      _key = null;
      await _refresh();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'ส่งข้อความไม่สำเร็จ กรุณาลองอีกครั้ง');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BuyerDesign.inputSurface,
    bottomNavigationBar: BuyerOrderNavigation(
      activeTab: 'home',
      openStore: widget.shop,
      openOrders: widget.history,
      openAccount: widget.account,
      openFeed: widget.feed,
    ),
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: (ModalRoute.canPopOf(context) ?? false)
          ? const Center(child: BuyerBackButton())
          : null,
      backgroundColor: Colors.white,
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SQUID FIRST', style: BuyerDesign.title),
          Text('คู่หูเรื่องเกม', style: BuyerDesign.caption),
        ],
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text('SQUID', style: BuyerDesign.caption),
                  const Text('วันนี้ให้ช่วยอะไรดี?', style: BuyerDesign.title),
                  const SizedBox(height: 8),
                  FutureBuilder(
                    future: _catalog,
                    builder: (context, snapshot) => Column(
                      children: [
                        for (final item in (snapshot.data ?? []).take(3))
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: ListTile(
                              shape: const RoundedRectangleBorder(
                                borderRadius: BuyerDesign.cardRadius,
                              ),
                              tileColor: Colors.white,
                              leading: buyerGameIcon(item.game),
                              title: Text(item.name),
                              subtitle: Text('\$${item.price} USD'),
                              trailing: TextButton(
                                onPressed: () => widget.select(item),
                                child: const Text('ดูรายละเอียด'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: widget.shop,
                        style: BuyerDesign.secondary(),
                        child: const Text('เติมเกม'),
                      ),
                      TextButton(
                        onPressed: widget.history,
                        style: BuyerDesign.secondary(),
                        child: const Text('เช็กออเดอร์'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('แชทกับร้าน', style: BuyerDesign.body),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('โหลดข้อความล่าสุด'),
                  ),
                  for (final message in _messages)
                    Align(
                      alignment: message.fromBuyer
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: message.fromBuyer
                                ? BuyerDesign.tint
                                : Colors.white,
                            borderRadius: BuyerDesign.buttonRadius,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(message.text, style: BuyerDesign.body),
                          ),
                        ),
                      ),
                    ),
                  if (_error case final error?)
                    Text(error, style: BuyerDesign.caption),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        enabled: !_busy,
                        maxLength: 2000,
                        onChanged: (_) => _key = null,
                        decoration: const InputDecoration(
                          labelText: 'ข้อความถึงร้าน',
                          counterText: '',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BuyerDesign.buttonRadius,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _busy ? null : _send,
                      style: BuyerDesign.primaryAction(),
                      child: const Text('ส่ง'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
