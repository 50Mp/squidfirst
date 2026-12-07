import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_orders_api.dart';

/// BUY-25 / P6-03. Reads delivery status for an existing paid order.
class BuyerDeliveryPage extends StatefulWidget {
  const BuyerDeliveryPage({
    super.key,
    required this.initialOrder,
    required this.readOrder,
    required this.openSupport,
    required this.gameIcon,
    this.navigation,
  });

  final BuyerOrderDetails initialOrder;
  final Future<BuyerOrderDetails> Function() readOrder;
  final void Function(BuyerOrderDetails) openSupport;
  final Widget gameIcon;
  final Widget? navigation;

  @override
  State<BuyerDeliveryPage> createState() => _BuyerDeliveryPageState();
}

class _BuyerDeliveryPageState extends State<BuyerDeliveryPage> {
  static const _surface = Color(0xfff5f6fa);
  static const _amber = Color(0xfffff6df);
  static const _green = Color(0xffe3f6ed);
  static const _inkGreen = Color(0xff086747);
  static const _blue = Color(0xff1d4ed8);
  late var _order = widget.initialOrder;
  var _loading = false;
  String? _notice;

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _notice = null;
    });
    try {
      final latest = await widget.readOrder();
      if (latest.summary.id != widget.initialOrder.summary.id) {
        throw StateError('Order ID changed');
      }
      if (!mounted) return;
      setState(() {
        _order = latest;
        _notice = 'ตรวจสถานะล่าสุดแล้ว';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'ยังอ่านสถานะล่าสุดไม่ได้ กำลังแสดงข้อมูลที่ตรวจได้ก่อนหน้า',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _order.summary;
    final pending = _order.awaitingDelivery;
    final delivery = _order.orderStatus == 'paid'
        ? 'รอร้านรับรายการ'
        : selected.statusLabel;
    final payment = switch (_order.orderStatus) {
      'refunded' => 'คืนเงินแล้ว',
      _ when _order.paymentVerified == true => 'ชำระเงินสำเร็จแล้ว',
      _ => 'ยังไม่ยืนยันการชำระเงิน',
    };
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        surfaceTintColor: Colors.transparent,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: const Text('ติดตามการส่งมอบ', style: BuyerDesign.title),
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
                Text(
                  pending ? 'กำลังตรวจสอบการส่งมอบ' : selected.statusLabel,
                  style: BuyerDesign.title,
                ),
                const SizedBox(height: 6),
                Text(
                  pending
                      ? 'ติดตามสถานะของคำสั่งซื้อเดิมได้จากหน้านี้'
                      : 'สถานะล่าสุดของคำสั่งซื้อเดิม',
                  style: BuyerDesign.body,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: pending
                        ? _amber
                        : _order.orderStatus == 'completed'
                        ? _green
                        : BuyerDesign.tint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      buyerIcon('delivery_paid', _inkGreen, 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              payment,
                              style: BuyerDesign.body.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (pending)
                              const Text(
                                'โปรดตรวจออเดอร์เดิมก่อนทำรายการใหม่ และอย่าชำระเงินซ้ำ',
                                style: BuyerDesign.caption,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _card([
                  _row('เลขอ้างอิงคำสั่งซื้อ', selected.id),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      widget.gameIcon,
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          selected.name,
                          style: BuyerDesign.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_order.maskedRecipient case final recipient?) ...[
                    const SizedBox(height: 12),
                    _row('ผู้รับไอเทม', recipient),
                  ],
                  const SizedBox(height: 8),
                  _row('ยอดคำสั่งซื้อ', selected.amount),
                ]),
                const SizedBox(height: 16),
                _card([
                  const Text('ลำดับการดำเนินการ', style: BuyerDesign.title),
                  const SizedBox(height: 12),
                  _row('การชำระเงิน', payment),
                  const SizedBox(height: 8),
                  _row('การส่งมอบ', delivery),
                  if (pending) ...[
                    const SizedBox(height: 8),
                    _row('เวลาคาดการณ์ส่งมอบ', 'ยังไม่มีเวลายืนยัน'),
                  ],
                ]),
                const SizedBox(height: 16),
                if (_notice case final message?) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(message, style: BuyerDesign.caption),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  onPressed: _loading ? null : _refresh,
                  style: BuyerDesign.primaryAction(height: 52).copyWith(
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.disabled)
                          ? BuyerDesign.border
                          : _blue,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_loading)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        buyerIcon('delivery_refresh', Colors.white, 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _loading ? 'กำลังอ่านสถานะ…' : 'ติดตามสถานะอีกครั้ง',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => widget.openSupport(_order),
                  style: BuyerDesign.secondary(),
                  icon: buyerIcon('delivery_help', BuyerDesign.primary, 18),
                  label: const Text('เปิดเคสเจ้าหน้าที่'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.all(16),
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BuyerDesign.cardRadius,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _row(String label, String value) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 12,
    runSpacing: 4,
    children: [
      Text(label, style: BuyerDesign.caption),
      Text(value, style: BuyerDesign.body),
    ],
  );
}
