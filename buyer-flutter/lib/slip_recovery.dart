import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'buyer_design.dart';

// Buyer Stitch F05: 01e445edd6944788ad2d1bad4720ef61.
const _surface = Color(0xfff8f9ff);
const _muted = Color(0xff3e4850);
const _outline = Color(0xff64748b);
const _blue = Color(0xff1d4ed8);
const _pale = Color(0xffeff4ff);

enum SlipOrderState { awaitingPayment, rejected, inReview, closed }

class SlipUploadUncertain implements Exception {
  const SlipUploadUncertain();
}

class SlipFile {
  const SlipFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;

  String? get mimeType => switch (name.split('.').last.toLowerCase()) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'pdf' => 'application/pdf',
    _ => null,
  };

  bool get isValid =>
      mimeType != null && bytes.isNotEmpty && bytes.length <= 5 * 1024 * 1024;
}

class SlipOrder {
  const SlipOrder({
    required this.id,
    required this.package,
    required this.amount,
    required this.recipient,
    required this.orderedAt,
    required this.reason,
  });

  final String id, package, amount, recipient, orderedAt, reason;
}

class SlipRecoveryPage extends StatefulWidget {
  const SlipRecoveryPage({
    super.key,
    required this.order,
    required this.onBack,
    required this.pickSlip,
    required this.upload,
    required this.readState,
    this.initialState = SlipOrderState.rejected,
    this.onHelp,
  });

  final SlipOrder order;
  final VoidCallback onBack;
  final VoidCallback? onHelp;
  final Future<SlipFile?> Function() pickSlip;
  final Future<void> Function(String orderId, SlipFile file) upload;
  final Future<({SlipOrderState state, String? reason})> Function(
    String orderId,
  )
  readState;
  final SlipOrderState initialState;

  @override
  State<SlipRecoveryPage> createState() => _SlipRecoveryPageState();
}

class _SlipRecoveryPageState extends State<SlipRecoveryPage> {
  SlipFile? _file;
  String? _notice;
  bool _busy = false;
  bool _mustCheck = false;
  bool _copied = false;
  late SlipOrderState _state = widget.initialState;
  late String _reason = widget.order.reason;

  Future<void> _choose() async {
    setState(() => _busy = true);
    try {
      final file = await widget.pickSlip();
      if (!mounted || file == null) return;
      setState(() {
        _file = file.isValid ? file : null;
        _notice = file.isValid
            ? null
            : 'เลือก PNG, JPEG หรือ PDF ขนาดไม่เกิน 5 MB';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'เปิดตัวเลือกไฟล์ไม่สำเร็จ กรุณาลองอีกครั้ง');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final file = _file;
    if (_busy || _mustCheck || file == null) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await widget.upload(widget.order.id, file);
      if (mounted) {
        setState(() {
          _state = SlipOrderState.inReview;
          _file = null;
        });
      }
    } on SlipUploadUncertain {
      if (mounted) await _read(uncertainUpload: true);
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'ส่งหลักฐานไม่สำเร็จ กรุณาลองอีกครั้ง');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read({bool uncertainUpload = false}) async {
    setState(() => _busy = true);
    try {
      final update = await widget.readState(widget.order.id);
      final state = update.state;
      if (!mounted) return;
      setState(() {
        _state = state;
        _reason = update.reason ?? _reason;
        if (state == SlipOrderState.inReview ||
            state == SlipOrderState.closed) {
          _file = null;
        }
        _mustCheck = false;
        _notice =
            state == SlipOrderState.rejected ||
                state == SlipOrderState.awaitingPayment
            ? 'ยังไม่ยืนยันการชำระเงิน'
            : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mustCheck = _mustCheck || uncertainUpload;
        _notice = _mustCheck
            ? 'กรุณาอัปเดตสถานะก่อนส่งหลักฐานอีกครั้ง'
            : 'อัปเดตสถานะไม่สำเร็จ';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.order.id));
      if (mounted) setState(() => _copied = true);
    } catch (_) {
      if (mounted) setState(() => _notice = 'คัดลอกไม่สำเร็จ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final rejected = _state == SlipOrderState.rejected;
    final canUpload = rejected || _state == SlipOrderState.awaitingPayment;
    final title = switch (_state) {
      SlipOrderState.awaitingPayment => 'ชำระเงิน',
      SlipOrderState.rejected => 'สลิปถูกตีกลับ',
      SlipOrderState.inReview => 'รอตรวจหลักฐาน',
      SlipOrderState.closed => 'สถานะออเดอร์เปลี่ยนแล้ว',
    };

    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SQUID FIRST',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text('ออเดอร์', style: TextStyle(fontSize: 11, color: _outline)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: _icon('notifications', _muted, 22),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xff006591),
              child: _icon('person', Colors.white, 18),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: widget.onBack,
                  icon: buyerBackIcon(color: _muted, size: 18),
                  label: const Text('กลับไปประวัติคำสั่งซื้อ'),
                  style: TextButton.styleFrom(
                    foregroundColor: _muted,
                    padding: EdgeInsets.zero,
                    textStyle: const TextStyle(
                      fontFamily: 'Buyer Noto Sans Thai',
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              if (rejected)
                Center(
                  child: SizedBox(
                    width: 112,
                    height: 112,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Image.asset(
                          'assets/slip-mascot.jpg',
                          width: 96,
                          height: 96,
                          fit: BoxFit.contain,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: const Color(0xfffef3c7),
                            child: _icon(
                              'warning',
                              const Color(0xff92400e),
                              18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: BuyerDesign.title,
              ),
              Text(
                canUpload ? _reason : 'ตรวจสอบผลจากออเดอร์เดิมได้ที่ประวัติ',
                textAlign: TextAlign.center,
                style: BuyerDesign.body,
              ),
              const SizedBox(height: 20),
              _card(
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'รหัสคำสั่งซื้อ',
                                style: TextStyle(fontSize: 11, color: _outline),
                              ),
                              Text(
                                order.id,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _copy,
                          icon: _icon('content_copy', _blue, 16),
                          label: Text(_copied ? 'คัดลอกแล้ว' : 'คัดลอก'),
                          style: TextButton.styleFrom(
                            backgroundColor: _pale,
                            foregroundColor: _blue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _row(
                      'sports_esports',
                      order.package,
                      order.amount,
                      bold: true,
                    ),
                    _row('account_circle', 'บัญชีผู้รับ', order.recipient),
                    _row(
                      'payments',
                      'สถานะการชำระเงิน',
                      canUpload ? 'ยังไม่ยืนยัน' : title,
                    ),
                    if (_state != SlipOrderState.closed)
                      _row('inventory_2', 'สถานะการจัดส่ง', 'ยังไม่ส่งมอบ'),
                    _row('schedule', 'วันเวลาที่ทำรายการ', order.orderedAt),
                  ],
                ),
              ),
              if (canUpload) ...[
                const SizedBox(height: 16),
                _card(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'หลักฐานการชำระเงิน',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const Text(
                        'รองรับไฟล์ PNG, JPEG, PDF ขนาดไม่เกิน 5 MB',
                        style: BuyerDesign.caption,
                      ),
                      const SizedBox(height: BuyerDesign.space),
                      Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: BuyerDesign.space,
                        ),
                        decoration: BoxDecoration(
                          color: BuyerDesign.inputSurface,
                          border: Border.all(color: BuyerDesign.border),
                          borderRadius: BuyerDesign.buttonRadius,
                        ),
                        child: Row(
                          children: [
                            TextButton(
                              onPressed: _busy ? null : _choose,
                              style: BuyerDesign.secondary(height: 44),
                              child: const Text('เลือกไฟล์'),
                            ),
                            const SizedBox(width: BuyerDesign.space),
                            Expanded(
                              child: Text(
                                _file?.name ?? 'ยังไม่ได้เลือกไฟล์',
                                style: BuyerDesign.caption,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy || _file == null || _mustCheck
                      ? null
                      : _send,
                  style: BuyerDesign.primaryAction(height: 52),
                  icon: _icon(
                    'upload_file',
                    _busy || _file == null || _mustCheck
                        ? BuyerDesign.muted
                        : Colors.white,
                    20,
                  ),
                  label: const Text('ส่งหลักฐาน'),
                ),
              ],
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _busy ? null : () => _read(),
                icon: _icon('sync', BuyerDesign.primary, 20),
                label: const Text('อัปเดตสถานะ'),
                style: BuyerDesign.secondary(),
              ),
              if (_notice case final notice?)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(notice, style: const TextStyle(color: _muted)),
                  ),
                ),
              if (widget.onHelp != null) ...[
                const SizedBox(height: 20),
                _card(
                  Row(
                    children: [
                      _icon('support_agent', const Color(0xff006591), 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'ต้องการความช่วยเหลือ?',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.onHelp,
                        child: const Text('ติดต่อฝ่ายบริการ'),
                      ),
                    ],
                  ),
                  background: _pale,
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: BuyerOrderNavigation(openOrders: widget.onBack),
    );
  }
}

Widget _icon(String name, Color color, double size) =>
    buyerIcon(name, color, size);

Widget _card(Widget child, {Color background = Colors.white}) => DecoratedBox(
  decoration: BoxDecoration(
    color: background,
    borderRadius: BuyerDesign.cardRadius,
    boxShadow: const [
      BoxShadow(
        color: Color(0x080f172a),
        blurRadius: 20,
        spreadRadius: -2,
        offset: Offset(0, 4),
      ),
    ],
  ),
  child: Padding(padding: const EdgeInsets.all(16), child: child),
);

Widget _row(String icon, String label, String value, {bool bold = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _icon(icon, _outline, 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: const TextStyle(color: _muted)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: bold ? 14 : 12,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ],
      ),
    );
