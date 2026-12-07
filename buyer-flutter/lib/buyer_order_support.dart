import 'package:flutter/material.dart';

import 'buyer_checkout.dart';
import 'buyer_design.dart';
import 'buyer_orders_api.dart';

enum _Issue {
  delay('ส่งมอบล่าช้ากว่ากำหนด', 'ตรวจสถานะการส่งมอบของรายการเดิม', 'schedule'),
  duplicate(
    'ยอดชำระซ้ำ / ตัดเงินซ้ำ',
    'เงินในบัญชีถูกตัดมากกว่าหนึ่งครั้ง',
    'payments',
  ),
  recipient(
    'ข้อมูลผู้รับไม่ถูกต้อง',
    'มีปัญหาเกี่ยวกับ UID หรือเซิร์ฟเวอร์',
    'badge',
  ),
  other('ปัญหาอื่นๆ', 'ข้อผิดพลาดของรหัส หรือคำแนะนำทั่วไป', 'more_horiz');

  const _Issue(this.label, this.description, this.icon);
  final String label, description, icon;
}

/// F06, BUY-30 / P6-08 Order Support Request.
class BuyerOrderSupportPage extends StatefulWidget {
  const BuyerOrderSupportPage({
    super.key,
    required this.details,
    required this.openHelp,
    required this.submit,
    required this.pickEvidence,
    this.navigation,
  });

  final BuyerOrderDetails details;
  final VoidCallback openHelp;
  final Future<BuyerSupportCase> Function(
    String issue,
    String description,
    String key,
    BuyerSupportEvidence? evidence,
  )
  submit;
  final Future<BuyerSupportEvidence?> Function() pickEvidence;
  final Widget? navigation;

  @override
  State<BuyerOrderSupportPage> createState() => _BuyerOrderSupportPageState();
}

class _BuyerOrderSupportPageState extends State<BuyerOrderSupportPage> {
  static const _surface = Color(0xfff5f7fc);
  static const _tint = Color(0xffedf2fc);
  static const _blue = Color(0xff1d4ed8);
  static const _teal = Color(0xff00658a);
  static const _mint = Color(0xffc6ebdf);
  static const _minimum = 10;
  static const _maximum = 500;

  final _form = GlobalKey<FormState>();
  final _descriptionField = GlobalKey<FormFieldState<String>>();
  final _description = TextEditingController();
  late _Issue _issue = widget.details.hasDuplicateSlip
      ? _Issue.duplicate
      : _Issue.delay;
  final _requests = <(_Issue, String, BuyerSupportEvidence?), String>{};
  BuyerSupportEvidence? _evidence;
  String? _evidenceError;
  bool _pickingEvidence = false;
  bool _submitting = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Widget _icon(String name, Color color, [double size = 20]) =>
      buyerIcon('order_support_$name', color, size);

  ButtonStyle get _action => BuyerDesign.primaryAction().copyWith(
    backgroundColor: const WidgetStatePropertyAll(_blue),
    shape: const WidgetStatePropertyAll(StadiumBorder()),
  );

  Future<void> _selectEvidence() async {
    setState(() {
      _pickingEvidence = true;
      _evidenceError = null;
    });
    try {
      final file = await widget.pickEvidence();
      if (!mounted || file == null) return;
      setState(() {
        if (file.isValid) {
          _evidence = file;
        } else {
          _evidenceError = 'เลือกรูป PNG, JPG หรือ WebP ขนาดไม่เกิน 4 MB';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _evidenceError = 'เปิดไฟล์ไม่สำเร็จ กรุณาลองใหม่');
      }
    } finally {
      if (mounted) setState(() => _pickingEvidence = false);
    }
  }

  Future<void> _review() async {
    if (_submitting || _pickingEvidence) return;
    if (!_form.currentState!.validate()) {
      if (_descriptionField.currentContext case final field?) {
        await Scrollable.ensureVisible(field, alignment: 0.1);
      }
      return;
    }
    FocusScope.of(context).unfocus();
    final id = widget.details.summary.id;
    final description = _description.text.trim();
    final issue = _issue;
    final evidence = _evidence;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        icon: _icon('assignment_turned_in', _teal, 28),
        title: const Text('ยืนยันข้อมูลคำขอ', style: BuyerDesign.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field('คำสั่งซื้ออ้างอิง', id),
              const SizedBox(height: 12),
              _field('ประเภทปัญหาที่เลือก', issue.label),
              const SizedBox(height: 12),
              _field('รายละเอียดเพิ่มเติม', description),
              const SizedBox(height: 12),
              _field('หลักฐานแนบ', evidence?.name ?? 'ไม่มีไฟล์แนบ'),
              const SizedBox(height: 12),
              const Text(
                'ตรวจข้อมูลก่อนส่ง ติดตามผลได้จากศูนย์ช่วยเหลือ',
                style: BuyerDesign.caption,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _blue),
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('กลับไปแก้ไข'),
          ),
          FilledButton(
            style: _action,
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('ยืนยันและส่งคำขอ'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final request = (issue, description, evidence);
    final key = _requests.putIfAbsent(request, buyerRequestKey);
    setState(() => _submitting = true);
    final BuyerSupportCase supportCase;
    try {
      supportCase = await widget.submit(issue.name, description, key, evidence);
    } on BuyerApiFailure catch (error) {
      if (!mounted) return;
      if ((error.status == 400 || error.status == 413) && evidence != null) {
        setState(
          () =>
              _evidenceError = 'ส่งรูปนี้ไม่ได้ กรุณาตรวจรูปหรือเลือกไฟล์ใหม่',
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ส่งคำขอไม่สำเร็จ กรุณาตรวจข้อมูลแล้วลองอีกครั้ง'),
        ),
      );
      return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ยังยืนยันผลการส่งไม่ได้ กรุณาตรวจคำขอแล้วลองอีกครั้ง',
            ),
          ),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted) return;
    _requests.remove(request);
    setState(() {
      _evidence = null;
      _evidenceError = null;
    });
    _description.clear();
    final track = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        icon: _icon('check_circle', _teal, 28),
        title: const Text('รับคำขอแล้ว', style: BuyerDesign.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field('หมายเลขเคส', supportCase.id),
              const SizedBox(height: 8),
              _field('เลขอ้างอิงคำสั่งซื้อ', supportCase.orderId),
              const SizedBox(height: 8),
              _field('สถานะ', supportCase.statusLabel),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _blue),
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('กลับไปที่ออเดอร์'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: _action,
            child: const Text('ติดตามที่ศูนย์ช่วยเหลือ'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (track == true) {
      widget.openHelp();
    } else if (track == false) {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        surfaceTintColor: Colors.transparent,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: Column(
          children: [
            Text(
              'ORDER SUPPORT',
              style: BuyerDesign.caption.copyWith(color: _teal),
            ),
            const Text('ขอความช่วยเหลือ', style: BuyerDesign.title),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ศูนย์ช่วยเหลือ',
            onPressed: widget.openHelp,
            icon: _icon('help_center', BuyerDesign.ink),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: widget.navigation,
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                children: [
                  _notice(
                    'science',
                    'ติดต่อร้านเรื่องออเดอร์',
                    'เลือกประเภทปัญหาและตรวจรายละเอียดก่อนส่งคำขอ',
                    color: const Color(0xffdbe8fc),
                  ),
                  const SizedBox(height: 16),
                  _orderCard(),
                  const SizedBox(height: 16),
                  _card([
                    const Text('เลือกประเภทปัญหาที่พบ *', style: _label),
                    const SizedBox(height: 4),
                    const Text(
                      'เลือกหัวข้อที่ตรงกับปัญหาของคำสั่งซื้อนี้',
                      style: BuyerDesign.caption,
                    ),
                    const SizedBox(height: 10),
                    RadioGroup<_Issue>(
                      groupValue: _issue,
                      onChanged: (value) {
                        if (value != null && !_submitting) {
                          setState(() => _issue = value);
                        }
                      },
                      child: Column(
                        children: [
                          for (final issue in _Issue.values)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: RadioListTile<_Issue>(
                                value: issue,
                                activeColor: _blue,
                                tileColor: _surface,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                title: Text(issue.label, style: _label),
                                subtitle: Text(
                                  issue.description,
                                  style: BuyerDesign.caption,
                                ),
                                secondary: _icon(
                                  issue.icon,
                                  BuyerDesign.muted,
                                  18,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('รายละเอียดปัญหา *', style: _label),
                    const SizedBox(height: 4),
                    TextFormField(
                      key: _descriptionField,
                      readOnly: _submitting,
                      controller: _description,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: _maximum,
                      style: BuyerDesign.body,
                      decoration: const InputDecoration(
                        hintText: 'โปรดระบุรายละเอียดปัญหาที่พบ เช่น เวลาที่ทำรายการ...',
                        filled: true,
                        fillColor: _surface,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: BuyerDesign.border),
                        ),
                      ),
                      validator: (value) =>
                          (value ?? '').trim().characters.length < _minimum
                          ? 'กรุณาระบุรายละเอียดปัญหาอย่างน้อย $_minimum ตัวอักษร'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    const Text('แนบภาพสลิปหรือหลักฐาน (ถ้ามี)', style: _label),
                    const SizedBox(height: 4),
                    _attachmentPicker(),
                  ]),
                  const SizedBox(height: 16),
                  _notice(
                    'info',
                    'ข้อมูลสำหรับตรวจสอบ',
                    'แจ้งเฉพาะข้อมูลของรายการนี้ และเก็บหลักฐานไว้หากเจ้าหน้าที่ขอเพิ่มเติม',
                    color: _tint,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _submitting || _pickingEvidence ? null : _review,
                    style: _action,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            _submitting ? 'กำลังส่งคำขอ…' : 'ตรวจคำขอ',
                          ),
                        ),
                        const SizedBox(width: 6),
                        _icon('arrow_forward', Colors.white, 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  static const _label = TextStyle(
    color: BuyerDesign.ink,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
  );

  Widget _attachmentPicker() {
    final evidence = _evidence;
    final disabled = _submitting || _pickingEvidence;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: disabled ? null : _selectEvidence,
          style: TextButton.styleFrom(
            backgroundColor: _surface,
            foregroundColor: _teal,
            padding: const EdgeInsets.all(16),
            shape: const RoundedRectangleBorder(),
          ),
          child: Column(
            children: [
              CircleAvatar(
                backgroundColor: _tint,
                child: _icon('add_photo_alternate', _teal),
              ),
              const SizedBox(height: 8),
              Text(
                _pickingEvidence
                    ? 'กำลังเปิดไฟล์…'
                    : evidence == null
                    ? 'แตะเพื่อเลือกรูปภาพ'
                    : 'เปลี่ยนรูปภาพ',
                style: _label,
              ),
              Text(
                evidence?.name ?? 'PNG, JPG หรือ WebP ไม่เกิน 4 MB',
                textAlign: TextAlign.center,
                style: BuyerDesign.caption,
              ),
            ],
          ),
        ),
        if (evidence != null)
          TextButton(
            onPressed: disabled
                ? null
                : () => setState(() {
                    _evidence = null;
                    _evidenceError = null;
                  }),
            child: const Text('เอารูปออก'),
          ),
        if (_evidenceError case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: BuyerDesign.caption.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.all(24),
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.all(Radius.circular(32)),
      boxShadow: [
        BoxShadow(
          color: Color(0x0c0f172a),
          offset: Offset(0, 1),
          blurRadius: 3,
        ),
      ],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _field(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: BuyerDesign.caption),
      Text(value, style: _label),
    ],
  );

  Widget _notice(
    String icon,
    String title,
    String description, {
    required Color color,
  }) => Container(
    color: color,
    padding: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _icon(icon, _teal),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _label.copyWith(color: _teal)),
              Text(description, style: BuyerDesign.caption),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _orderCard() {
    final details = widget.details;
    final order = details.summary;
    final completed = order.statusLabel == 'ส่งมอบสำเร็จ';
    final payment = switch (details.paymentVerified) {
      true => 'รับชำระแล้ว',
      false => 'ยังไม่ยืนยันการชำระเงิน',
      null => 'ไม่มีข้อมูลการชำระเงิน',
    };
    return _card([
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        runSpacing: 4,
        children: [
          const Text('หมายเลขคำสั่งซื้อ', style: _label),
          Text(order.id, style: _label.copyWith(color: _teal)),
        ],
      ),
      const SizedBox(height: 16),
      Container(
        color: _tint,
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            if (details.gameId case final game?) ...[
              buyerGameIcon(game),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (details.gameId case final game?)
                    Text(buyerGameName(game), style: _label),
                  Text(order.name, style: BuyerDesign.body),
                  Text(order.amount, style: _label),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              color: _surface,
              padding: const EdgeInsets.all(8),
              child: _field('บัญชีผู้รับไอเทม', details.maskedRecipient ?? '—'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              color: _surface,
              padding: const EdgeInsets.all(8),
              child: _field('การชำระเงิน', payment),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      DecoratedBox(
        decoration: BoxDecoration(
          color: completed ? _mint : _tint,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          child: Row(
            children: [
              _icon(
                completed ? 'check_circle' : 'info',
                completed ? const Color(0xff006b55) : _teal,
                18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'สถานะคำสั่งซื้อ · ${order.statusLabel}',
                  style: _label,
                ),
              ),
            ],
          ),
        ),
      ),
    ]);
  }
}
