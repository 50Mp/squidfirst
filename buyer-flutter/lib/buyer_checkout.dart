import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_orders_api.dart';
import 'buyer_price_review.dart';
import 'buyer_recipient_review.dart';

String buyerRequestKey() {
  final random = Random.secure();
  return base64UrlEncode(List<int>.generate(24, (_) => random.nextInt(256)));
}

String buyerGameName(String game) => switch (game) {
  'free-fire' => 'Free Fire',
  'mobile-legends-bang-bang' => 'Mobile Legends: Bang Bang',
  _ => game,
};

Widget buyerGameIcon(String game) {
  final asset = switch (game) {
    'free-fire' => 'free-fire.webp',
    'mobile-legends-bang-bang' => 'mlbb.webp',
    _ => null,
  };
  return asset == null
      ? buyerIcon('sports_esports', BuyerDesign.primary, 24)
      : ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/$asset',
            width: 36,
            height: 36,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        );
}

/// Store list from BUY-03. The catalog only includes items the API offers for sale.
class BuyerStorePage extends StatefulWidget {
  const BuyerStorePage({
    super.key,
    required this.api,
    required this.select,
    this.navigation,
    this.openAccount,
    this.openNotifications,
  });

  final BuyerOrdersApi api;
  final Future<void> Function(BuyerProduct) select;
  final Widget? navigation;
  final VoidCallback? openAccount;
  final VoidCallback? openNotifications;

  @override
  State<BuyerStorePage> createState() => _BuyerStorePageState();
}

class _BuyerStorePageState extends State<BuyerStorePage> {
  late Future<List<BuyerProduct>> _products = widget.api.products();
  String _search = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BuyerDesign.inputSurface,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: Colors.white,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: BuyerDesign.tint,
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            alignment: Alignment.center,
            child: buyerIcon('store_header', BuyerDesign.primary, 20),
          ),
          const SizedBox(width: BuyerDesign.space),
          Text('ร้านค้า', style: BuyerDesign.title.copyWith(fontSize: 18)),
        ],
      ),
      actions: [
        if (widget.openNotifications != null)
          IconButton(
            tooltip: 'การแจ้งเตือน',
            onPressed: widget.openNotifications,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            icon: buyerIcon('store_notifications', BuyerDesign.muted, 20),
          ),
        if (widget.openAccount != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'บัญชีผู้ใช้',
              onPressed: widget.openAccount,
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BuyerDesign.tint,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: BuyerDesign.primary.withValues(alpha: .2),
                  ),
                ),
                child: buyerIcon('store_profile', BuyerDesign.primary, 16),
              ),
            ),
          ),
      ],
    ),
    bottomNavigationBar: widget.navigation,
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: FutureBuilder(
          future: _products,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _products = widget.api.products();
                  }),
                  child: const Text('โหลดร้านค้าใหม่'),
                ),
              );
            }
            final visible = (snapshot.data ?? []).where(
              (p) => '${p.name} ${buyerGameName(p.game)}'
                  .toLowerCase()
                  .contains(_search),
            );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('เติมเกม', style: BuyerDesign.title),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) =>
                      setState(() => _search = value.trim().toLowerCase()),
                  decoration: _field('ค้นหาเกมหรือเติมเงิน...'),
                ),
                const SizedBox(height: 16),
                const Text('เกมยอดนิยมทั้งหมด', style: BuyerDesign.body),
                for (final product in visible)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BuyerDesign.cardRadius,
                      ),
                      child: ListTile(
                        onTap: () async {
                          await widget.select(product);
                          if (mounted) {
                            setState(() => _products = widget.api.products());
                          }
                        },
                        leading: buyerGameIcon(product.game),
                        title: Text(buyerGameName(product.game)),
                        subtitle: Text(product.name),
                        trailing: Text(
                          '\$${product.price} USD',
                          style: BuyerDesign.body,
                        ),
                      ),
                    ),
                  ),
                if (visible.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('ไม่พบเกมหรือแพ็กที่เปิดขาย'),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// Recipient confirmation from BUY-17. UID is checked for format, then confirmed by the buyer.
class BuyerCheckoutPage extends StatefulWidget {
  const BuyerCheckoutPage({
    super.key,
    required this.api,
    required this.product,
    this.onReturnToStore,
  });

  final BuyerOrdersApi api;
  final BuyerProduct product;
  final VoidCallback? onReturnToStore;

  @override
  State<BuyerCheckoutPage> createState() => _BuyerCheckoutPageState();
}

class _BuyerCheckoutPageState extends State<BuyerCheckoutPage> {
  late BuyerProduct _product = widget.product;
  late final _recipient = {
    for (final field in widget.product.fields) field: TextEditingController(),
  };
  final _rejectedFields = <String>{};
  Map<String, String> get _player =>
      _recipient.map((field, controller) => MapEntry(field, controller.text));
  String? _requestKey, _error;
  bool _confirmed = false, _busy = false, _requiresReview = false;

  @override
  void dispose() {
    for (final controller in _recipient.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _correctRecipient(Set<String> invalid) async {
    setState(() {
      _busy = true;
      _confirmed = false;
      _requestKey = null;
      _error = null;
    });
    final corrected = await Navigator.of(context).push<Map<String, String>>(
      MaterialPageRoute(
        builder: (_) => BuyerRecipientReviewPage(
          game: buyerGameName(_product.game),
          initialValues: _player,
          invalidFields: invalid,
        ),
      ),
    );
    if (!mounted) return;
    if (corrected != null) {
      for (final entry in corrected.entries) {
        _recipient[entry.key]?.text = entry.value;
      }
    }
    setState(() {
      _busy = false;
      _rejectedFields.clear();
      if (corrected == null) _rejectedFields.addAll(invalid);
    });
  }

  Future<void> _reviewQuote() async {
    setState(() {
      _busy = true;
      _requiresReview = true;
      _confirmed = false;
      _requestKey = null;
      _error = null;
    });
    final recipient = _product.fields
        .map((field) {
          final value = _player[field] ?? '';
          if (isBuyerZoneField(field)) {
            return 'Zone $value';
          }
          final visible = value.substring(0, max(0, min(5, value.length - 3)));
          return 'UID $visible•••';
        })
        .join(' · ');
    final result = await Navigator.of(context).push<BuyerPriceReviewResult>(
      MaterialPageRoute(
        builder: (_) => BuyerPriceReviewPage(
          product: _product,
          readQuote: () => widget.api
              .product(_product.id)
              .timeout(const Duration(seconds: 12)),
          gameIcon: buyerGameIcon(_product.game),
          recipient: recipient,
        ),
      ),
    );
    if (!mounted) return;
    if (result?.goToStore == true) {
      widget.onReturnToStore?.call();
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = false;
      if (result?.product case final product?) {
        _product = product;
        _requiresReview = false;
      }
    });
  }

  Future<void> _submit() async {
    if (_busy || !_confirmed || _requiresReview) return;
    final player = _player;
    final invalid = {
      ..._rejectedFields,
      for (final entry in player.entries)
        if (!isBuyerRecipientValue(entry.value)) entry.key,
    };
    if (invalid.isNotEmpty) {
      await _correctRecipient(invalid);
      return;
    }
    final key = _requestKey ??= buyerRequestKey();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await widget.api.createOrder(_product, player, key);
      if (!mounted) return;
      Navigator.of(context).pop(id);
    } on BuyerApiFailure catch (error) {
      final recipientSchemaChanged =
          error.code == 'recipient_invalid' &&
          error.fields.any((field) => !_recipient.containsKey(field));
      if (mounted &&
          (recipientSchemaChanged ||
              const {
                'selling_price_changed',
                'product_unavailable',
                'quote_unavailable',
                'recipient_schema_changed',
              }.contains(error.code))) {
        await _reviewQuote();
      } else if (mounted && error.code == 'recipient_invalid') {
        final fields = error.fields.where(_recipient.containsKey).toSet();
        await _correctRecipient(
          fields.isEmpty ? _recipient.keys.toSet() : fields,
        );
      } else if (mounted) {
        setState(
          () => _error = error.status == 401
              ? 'กรุณาเข้าสู่ระบบก่อนซื้อ'
              : 'สร้างออเดอร์ไม่สำเร็จ กรุณาลองอีกครั้ง',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'ยังไม่ทราบผล กรุณาลองอีกครั้งด้วยรายการเดิมหรือเปิดประวัติออเดอร์',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BuyerDesign.inputSurface,
    appBar: AppBar(
      backgroundColor: Colors.white,
      toolbarHeight: 64,
      leadingWidth: 56,
      leading: const Padding(
        padding: EdgeInsets.only(left: 12),
        child: Center(child: BuyerBackButton()),
      ),
      centerTitle: true,
      title: const Text(
        'ข้อมูลผู้รับ',
        style: BuyerDesign.title,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xff006591),
            child: buyerIcon('person', Colors.white, 18),
          ),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              '1 เลือกแพ็กเกจ  ›  2 ตรวจผู้รับและยอด  ›  3 ชำระเงิน',
              style: BuyerDesign.caption,
            ),
            const SizedBox(height: 8),
            const Text('ตรวจผู้รับและยอด', style: BuyerDesign.title),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BuyerDesign.cardRadius,
              ),
              child: ListTile(
                title: Text(_product.name),
                subtitle: Text(
                  '${buyerGameName(_product.game)} · ${_product.zone.toUpperCase()}',
                ),
                trailing: Text(
                  '\$${_product.price} USD',
                  style: BuyerDesign.body,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('กรอกไอดีใหม่', style: BuyerDesign.body),
            for (final field in _product.fields)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextFormField(
                  controller: _recipient[field],
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: buyerRecipientFormatters,
                  decoration: _field(buyerRecipientLabel(field)).copyWith(
                    errorText: _rejectedFields.contains(field)
                        ? 'กรุณาตรวจข้อมูลช่องนี้'
                        : null,
                  ),
                  onChanged: (_) => setState(() {
                    _rejectedFields.remove(field);
                    _confirmed = false;
                    _requestKey = null;
                  }),
                ),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmed,
              onChanged: _busy || _requiresReview
                  ? null
                  : (value) => setState(() => _confirmed = value ?? false),
              title: const Text('ฉันตรวจแล้วว่าไอดีเกมและยอดถูกต้อง'),
            ),
            if (_error case final message?)
              Text(message, style: BuyerDesign.body),
            FilledButton(
              onPressed: _busy
                  ? null
                  : _requiresReview
                  ? _reviewQuote
                  : _confirmed
                  ? _submit
                  : null,
              style: BuyerDesign.primaryAction(),
              child: Text(
                _busy
                    ? 'กำลังสร้างออเดอร์…'
                    : _requiresReview
                    ? 'ตรวจสอบราคาและสินค้า'
                    : 'ไปชำระเงิน · \$${_product.price} USD',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

InputDecoration _field(String label) => const InputDecoration(
  filled: true,
  fillColor: Colors.white,
  border: OutlineInputBorder(borderRadius: BuyerDesign.buttonRadius),
).copyWith(labelText: label);
