import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_orders_api.dart';

class BuyerPriceReviewResult {
  const BuyerPriceReviewResult.accept(this.product) : goToStore = false;
  const BuyerPriceReviewResult.store() : product = null, goToStore = true;

  final BuyerProduct? product;
  final bool goToStore;
}

/// BUY-29 / P6-07. Reads a fresh quote before a buyer can confirm it.
class BuyerPriceReviewPage extends StatefulWidget {
  const BuyerPriceReviewPage({
    super.key,
    required this.product,
    required this.readQuote,
    required this.gameIcon,
    required this.recipient,
  });

  final BuyerProduct product;
  final Future<BuyerProduct> Function() readQuote;
  final Widget gameIcon;
  final String recipient;

  @override
  State<BuyerPriceReviewPage> createState() => _BuyerPriceReviewPageState();
}

class _BuyerPriceReviewPageState extends State<BuyerPriceReviewPage> {
  static const _surface = Color(0xfff5f6fa);
  static const _amber = Color(0xfffff8e7);
  static const _warning = Color(0xff9d2232);
  late Future<BuyerProduct> _quote = widget.readQuote();

  void _returnToStore() {
    Navigator.pop(context, const BuyerPriceReviewResult.store());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _surface,
    appBar: AppBar(
      backgroundColor: _surface,
      surfaceTintColor: Colors.transparent,
      leading: const Center(child: BuyerBackButton()),
      centerTitle: true,
      title: const Text('ตรวจสอบราคาและสินค้า', style: BuyerDesign.title),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'ขั้นตอนการยืนยันคำสั่งซื้อ',
                style: BuyerDesign.caption,
              ),
              const SizedBox(height: 12),
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BuyerDesign.cardRadius,
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        widget.gameIcon,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.product.name,
                            style: BuyerDesign.title,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'ผู้รับสินค้า: ${widget.recipient}',
                      style: BuyerDesign.body,
                    ),
                    const SizedBox(height: 16),
                    FutureBuilder<BuyerProduct>(
                      future: _quote,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }
                        final error = snapshot.error;
                        if (error is BuyerApiFailure &&
                            error.code == 'product_unavailable') {
                          return _unavailable('แพ็กเกจไม่พร้อมขายในขณะนี้');
                        }
                        if (snapshot.data case final current?) {
                          final previous = widget.product;
                          if (current.name != previous.name ||
                              current.game != previous.game ||
                              current.zone != previous.zone ||
                              !listEquals(current.fields, previous.fields)) {
                            return _unavailable(
                              'รายละเอียดแพ็กเกจหรือข้อมูลผู้รับเปลี่ยน กรุณาเลือกแพ็กใหม่',
                            );
                          }
                          return _prices(previous, current);
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'ยังตรวจสอบราคาและสินค้าไม่ได้ กรุณาลองอีกครั้ง',
                              style: BuyerDesign.body,
                            ),
                            const SizedBox(height: 8),
                            FilledButton(
                              onPressed: () =>
                                  setState(() => _quote = widget.readQuote()),
                              style: BuyerDesign.primaryAction(),
                              child: const Text('ลองตรวจสอบอีกครั้ง'),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _returnToStore,
                style: const ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll(BuyerDesign.primary),
                ),
                child: const Text('กลับหน้าร้านค้า'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _prices(BuyerProduct previous, BuyerProduct current) {
    final price = '\$${current.price} USD';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _amber,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (previous.price != current.price) ...[
                _priceLine(
                  'ราคาเดิม',
                  '\$${previous.price} USD',
                  BuyerDesign.caption.copyWith(
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              _priceLine(
                previous.price == current.price
                    ? 'ราคาล่าสุด'
                    : 'ราคาปรับปรุงใหม่',
                price,
                BuyerDesign.title.copyWith(color: BuyerDesign.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            buyerIcon('price_review_lock', BuyerDesign.primary, 16),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'กรุณาตรวจผู้รับและยอดชำระก่อนยืนยันอีกครั้ง',
                style: BuyerDesign.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, BuyerPriceReviewResult.accept(current)),
          style: BuyerDesign.primaryAction(),
          child: Text(
            previous.price == current.price
                ? 'ตรวจผู้รับและยอดล่าสุด'
                : 'ยอมรับราคาใหม่ $price',
          ),
        ),
      ],
    );
  }

  Widget _priceLine(String label, String amount, TextStyle amountStyle) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 4,
    children: [
      Text(label, style: BuyerDesign.body),
      Text(amount, style: amountStyle),
    ],
  );

  Widget _unavailable(String message) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xffffeff0),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buyerIcon('price_review_inventory_2', _warning, 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: BuyerDesign.body.copyWith(color: _warning),
          ),
        ),
      ],
    ),
  );
}
