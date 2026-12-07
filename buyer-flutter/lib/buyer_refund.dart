import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_orders_api.dart';

/// BUY-27 / P6-05. Shows the order's recorded refund and its support cases.
class BuyerRefundPage extends StatefulWidget {
  const BuyerRefundPage({
    super.key,
    required this.details,
    required this.loadCases,
    required this.openHelp,
    required this.gameIcon,
    this.navigation,
  });

  final BuyerOrderDetails details;
  final Future<List<BuyerSupportCase>> Function() loadCases;
  final VoidCallback openHelp;
  final Widget gameIcon;
  final Widget? navigation;

  @override
  State<BuyerRefundPage> createState() => _BuyerRefundPageState();
}

class _BuyerRefundPageState extends State<BuyerRefundPage> {
  static const _surface = Color(0xfff5f6fa);
  static const _paleBlue = Color(0xffedf2fc);
  static const _teal = Color(0xff00658a);
  late Future<List<BuyerSupportCase>> _cases = widget.loadCases();

  Future<void> _refreshCases() async {
    final work = widget.loadCases();
    setState(() {
      _cases = work;
    });
    try {
      await work;
    } catch (_) {
      // FutureBuilder shows a retry without hiding the recorded refund.
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.details.summary;
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        surfaceTintColor: Colors.transparent,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: const Text('สถานะเคสและการคืนเงิน', style: BuyerDesign.title),
      ),
      bottomNavigationBar: widget.navigation,
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: RefreshIndicator(
              onRefresh: _refreshCases,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  const Text('คืนเงินแล้ว', style: BuyerDesign.title),
                  const SizedBox(height: 6),
                  const Text(
                    'ร้านบันทึกสถานะคืนเงินสำหรับออเดอร์นี้แล้ว',
                    style: BuyerDesign.body,
                  ),
                  const SizedBox(height: 16),
                  _card([
                    const Text(
                      'คำสั่งซื้อที่อ้างอิง',
                      style: BuyerDesign.caption,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.id,
                      style: BuyerDesign.title.copyWith(color: _teal),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        widget.gameIcon,
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(order.name, style: BuyerDesign.body),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'ยอดคำสั่งซื้อ ${order.amount}',
                      style: BuyerDesign.caption,
                    ),
                  ]),
                  const SizedBox(height: 16),
                  _card([
                    Row(
                      children: [
                        buyerIcon('refund_verified_user', _teal, 22),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'ข้อมูลการคืนเงิน',
                            style: BuyerDesign.title,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'หากต้องการตรวจยอดที่ได้รับหรือช่องทางคืนเงิน ติดต่อฝ่ายช่วยเหลือพร้อมเลขออเดอร์นี้',
                      style: BuyerDesign.body,
                    ),
                  ], color: _paleBlue),
                  const SizedBox(height: 16),
                  _card([
                    const Text('เคสที่เกี่ยวข้อง', style: BuyerDesign.title),
                    const SizedBox(height: 8),
                    FutureBuilder<List<BuyerSupportCase>>(
                      future: _cases,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }
                        if (snapshot.hasError) {
                          return TextButton(
                            onPressed: _refreshCases,
                            child: const Text('โหลดเคสไม่สำเร็จ ลองใหม่'),
                          );
                        }
                        final items =
                            (snapshot.data ?? const <BuyerSupportCase>[])
                                .where((item) => item.orderId == order.id)
                                .toList();
                        if (items.isEmpty) {
                          return const Text(
                            'ยังไม่มีเคสสำหรับออเดอร์นี้',
                            style: BuyerDesign.body,
                          );
                        }
                        final localizations = MaterialLocalizations.of(context);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final item in items) ...[
                              const Divider(color: BuyerDesign.border),
                              Text(item.id, style: BuyerDesign.body),
                              Text(
                                item.statusLabel,
                                style: BuyerDesign.caption.copyWith(
                                  color: _teal,
                                ),
                              ),
                              if (item.createdAt case final date?)
                                Text(
                                  'วันที่ยื่นเรื่อง ${localizations.formatShortDate(date.toLocal())}',
                                  style: BuyerDesign.caption,
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ]),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: widget.openHelp,
                    style: BuyerDesign.secondary(),
                    icon: buyerIcon(
                      'refund_support_agent',
                      BuyerDesign.primary,
                      20,
                    ),
                    label: const Text('ติดต่อฝ่ายช่วยเหลือ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children, {Color color = Colors.white}) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BuyerDesign.cardRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}
