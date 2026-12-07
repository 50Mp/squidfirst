import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_orders_api.dart';

/// BUY-26 / P6-04. The alert is based on the shop's duplicate-slip flag.
class BuyerDuplicatePaymentPage extends StatefulWidget {
  const BuyerDuplicatePaymentPage({
    super.key,
    required this.details,
    required this.gameIcon,
    required this.openSupportRequest,
    required this.openHelpCenter,
    this.navigation,
  });

  final BuyerOrderDetails details;
  final Widget gameIcon;
  final VoidCallback openSupportRequest, openHelpCenter;
  final Widget? navigation;

  @override
  State<BuyerDuplicatePaymentPage> createState() =>
      _BuyerDuplicatePaymentPageState();
}

class _BuyerDuplicatePaymentPageState extends State<BuyerDuplicatePaymentPage> {
  static const _surface = Color(0xfff5f6fa);
  static const _mint = Color(0xffe3f6ed);
  static const _green = Color(0xff086747);
  static const _blue = Color(0xff1d4ed8);
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final order = widget.details.summary;
    final publicMessage = widget.details.slipIssueMessage?.trim();
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        surfaceTintColor: Colors.transparent,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: const Text('ตรวจสอบการชำระเงิน', style: BuyerDesign.title),
      ),
      bottomNavigationBar: widget.navigation,
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('พบหลักฐานการชำระเงินซ้ำ', style: BuyerDesign.title),
                const SizedBox(height: 6),
                const Text(
                  'ร้านพบว่าสลิปอาจซ้ำ กรุณาอย่าชำระเงินอีกและส่งเรื่องให้ตรวจออเดอร์เดิม',
                  style: BuyerDesign.body,
                ),
                const SizedBox(height: 16),
                _card([
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: _mint,
                        child: buyerIcon(
                          'duplicate_payment_shield',
                          _green,
                          22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'รอตรวจสอบหลักฐาน',
                              style: BuyerDesign.title,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'สถานะสลิปซ้ำยังไม่ยืนยันว่ามียอดถูกหักมากกว่าหนึ่งครั้ง',
                              style: BuyerDesign.body,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ]),
                const SizedBox(height: 16),
                _card([
                  const Text(
                    'เลขอ้างอิงคำสั่งซื้อ',
                    style: BuyerDesign.caption,
                  ),
                  Text(
                    order.id,
                    style: BuyerDesign.title.copyWith(color: _blue),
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
                  if (widget.details.maskedRecipient case final recipient?) ...[
                    const SizedBox(height: 8),
                    Text('ผู้รับไอเทม $recipient', style: BuyerDesign.caption),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'ยอดคำสั่งซื้อ ${order.amount}',
                    style: BuyerDesign.body,
                  ),
                ]),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: widget.openSupportRequest,
                  style: BuyerDesign.primaryAction(height: 52).copyWith(
                    backgroundColor: const WidgetStatePropertyAll(_blue),
                  ),
                  child: const Text(
                    'ยื่นคำร้องขอตรวจสอบยอดชำระซ้ำ',
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 12),
                _card([
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 4),
                    title: const Text(
                      'ดูรายละเอียดการตรวจสอบ',
                      style: BuyerDesign.body,
                    ),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    trailing: RotatedBox(
                      quarterTurns: _expanded ? 2 : 0,
                      child: buyerIcon(
                        'duplicate_payment_expand',
                        BuyerDesign.muted,
                        20,
                      ),
                    ),
                    onExpansionChanged: (value) =>
                        setState(() => _expanded = value),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          publicMessage == null || publicMessage.isEmpty
                              ? 'ร้านระบุว่าสลิปซ้ำกับหลักฐานที่เคยส่ง'
                              : publicMessage,
                          style: BuyerDesign.body,
                        ),
                      ),
                    ],
                  ),
                ]),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: widget.openHelpCenter,
                  style: const ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(_blue),
                  ),
                  child: const Text('ติดต่อฝ่ายช่วยเหลือ'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BuyerDesign.cardRadius,
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
