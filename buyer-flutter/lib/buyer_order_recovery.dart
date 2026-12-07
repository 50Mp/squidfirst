import 'package:flutter/material.dart';

import 'account_orders.dart';
import 'buyer_design.dart';
import 'buyer_orders_api.dart';

/// BUY-28 / P6-06. Retries a read for the selected order only.
class BuyerOrderRecoveryPage extends StatefulWidget {
  const BuyerOrderRecoveryPage({
    super.key,
    required this.orderId,
    required this.readOrder,
    required this.openHome,
    required this.openHelp,
    this.navigation,
  });

  final String orderId;
  final Future<BuyerOrderDetails> Function() readOrder;
  final VoidCallback openHome, openHelp;
  final Widget? navigation;

  @override
  State<BuyerOrderRecoveryPage> createState() => _BuyerOrderRecoveryPageState();
}

class _BuyerOrderRecoveryPageState extends State<BuyerOrderRecoveryPage> {
  static const _surface = Color(0xfff5f6f8);
  static const _blue = Color(0xff1d4ed8);
  static const _teal = Color(0xff00658a);
  bool _checking = false;
  String? _retryMessage;

  Future<void> _retry() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _retryMessage = null;
    });
    try {
      final details = await widget.readOrder();
      if (mounted) Navigator.pop(context, details);
    } on BuyerSignInRequired {
      _failed('เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง');
    } on BuyerApiFailure catch (error) {
      _failed(
        error.status == 404
            ? 'ไม่พบออเดอร์นี้ กรุณากลับไปตรวจรายการออเดอร์'
            : 'ยังตรวจสถานะออเดอร์ไม่ได้ กรุณาลองอีกครั้ง',
      );
    } catch (_) {
      _failed('ยังตรวจสถานะออเดอร์ไม่ได้ กรุณาลองอีกครั้ง');
    }
  }

  void _failed(String message) {
    if (!mounted) return;
    setState(() {
      _checking = false;
      _retryMessage = message;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _surface,
    appBar: AppBar(
      backgroundColor: _surface,
      surfaceTintColor: Colors.transparent,
      leading: const Center(child: BuyerBackButton()),
      centerTitle: true,
      title: const Text('การเชื่อมต่อขัดข้อง', style: BuyerDesign.title),
    ),
    bottomNavigationBar: widget.navigation,
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 40,
                  backgroundColor: const Color(0xffd3eafa),
                  child: buyerIcon('order_recovery_offline', _teal, 44),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xffdce9ff),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 12,
                    ),
                    child: Text(
                      _checking ? 'กำลังตรวจสถานะล่าสุด' : 'ยังตรวจสถานะไม่ได้',
                      style: BuyerDesign.caption,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'การเชื่อมต่อขัดข้องชั่วคราว',
                textAlign: TextAlign.center,
                style: BuyerDesign.title,
              ),
              const SizedBox(height: 6),
              const Text(
                'ยังอ่านรายละเอียดออเดอร์ไม่ได้ กรุณาลองเชื่อมต่ออีกครั้งเมื่อพร้อม',
                textAlign: TextAlign.center,
                style: BuyerDesign.body,
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xffd4f6ea),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'คำสั่งซื้อ ${widget.orderId}',
                      style: BuyerDesign.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'สถานะการชำระเงินยังยืนยันไม่ได้ โปรดตรวจคำสั่งซื้อเดิมก่อนทำรายการใหม่',
                      style: BuyerDesign.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_retryMessage case final message?) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: BuyerDesign.body,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _checking ? null : _retry,
                style: BuyerDesign.primaryAction(height: 52).copyWith(
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.disabled)
                        ? BuyerDesign.border
                        : _blue,
                  ),
                  shape: const WidgetStatePropertyAll(StadiumBorder()),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_checking)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      buyerIcon('order_recovery_retry', Colors.white, 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _checking ? 'กำลังตรวจสอบ…' : 'ลองเชื่อมต่ออีกครั้ง',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: widget.openHome,
                style: const ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll(BuyerDesign.muted),
                ),
                child: const Text('กลับสู่หน้าหลัก'),
              ),
              TextButton(
                onPressed: widget.openHelp,
                style: const ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll(BuyerDesign.primary),
                ),
                child: const Text('ติดต่อฝ่ายบริการลูกค้า'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
