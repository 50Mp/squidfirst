import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_orders_api.dart';
import 'order_history.dart';

enum _Topic {
  topUp('เติมเกม', 'diamond'),
  payment('ชำระเงิน', 'qr'),
  delivery('ไม่ได้รับสินค้า', 'delivery'),
  account('บัญชีเกม', 'game');

  const _Topic(this.label, this.icon);
  final String label, icon;
}

const _faqs = [
  (
    _Topic.delivery,
    'เงินตัดแล้วแต่เพชรยังไม่เข้า ทำอย่างไร?',
    'ตรวจสอบสถานะคำสั่งซื้อเดิมก่อน หากอยู่ระหว่างตรวจสอบอย่าชำระซ้ำ เก็บเลขคำสั่งซื้อและหลักฐานไว้สำหรับติดต่อร้าน',
  ),
  (
    _Topic.topUp,
    'วิธีดู User ID และ Server ID ของแต่ละเกม',
    'ตำแหน่งรหัสผู้เล่นและเซิร์ฟเวอร์แตกต่างกันตามเกม เปิดหน้าโปรไฟล์ในเกมแล้วตรวจเลขกับคำแนะนำของเกมนั้นก่อนยืนยันข้อมูล',
  ),
  (
    _Topic.payment,
    'สลิปการโอนเงินไม่ผ่าน หรือรอตรวจสอบนานผิดปกติ',
    'ตรวจว่าหลักฐานอ่านได้ชัดและตรงกับคำสั่งซื้อ หากออเดอร์ขอให้ส่งสลิปใหม่ ให้แนบจากออเดอร์เดิม หากยังติดขัดให้แจ้งเลขออเดอร์ในแชทกับร้าน',
  ),
  (
    _Topic.payment,
    'การยกเลิกคำสั่งซื้อและการขอคืนเงิน',
    'เปิดรายละเอียดออเดอร์เพื่อตรวจสถานะ แล้วติดต่อร้านผ่านแชทพร้อมเลขออเดอร์เพื่อให้ตรวจสอบรายการ',
  ),
  (
    _Topic.account,
    'วิธีผูกบัญชีเกมมากกว่าหนึ่งบัญชี',
    'การบันทึกหลายบัญชีเกมยังไม่เปิดให้ใช้งาน คุณสามารถกรอกไอดีผู้รับของบัญชีที่ต้องการเติมในแต่ละคำสั่งซื้อได้',
  ),
];

/// Buyer MASTER BUY-37, FINAL-13 Help Center.
class BuyerHelpPage extends StatefulWidget {
  const BuyerHelpPage({
    super.key,
    required this.openAccount,
    required this.openChat,
    this.order,
    this.openOrder,
    this.loadCases,
    this.openCaseOrder,
  });

  final VoidCallback openAccount, openChat;
  final HistoryOrder? order;
  final VoidCallback? openOrder;
  final Future<List<BuyerSupportCase>> Function()? loadCases;
  final Future<void> Function(String)? openCaseOrder;

  @override
  State<BuyerHelpPage> createState() => _BuyerHelpPageState();
}

class _BuyerHelpPageState extends State<BuyerHelpPage> {
  static const _surface = Color(0xfff5f6f8);
  static const _paleBlue = Color(0xffeff6ff);
  static const _divider = Color(0xfff1f5f9);
  static const _heading = TextStyle(
    color: BuyerDesign.ink,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
  );

  String _query = '';
  _Topic? _topic;
  final _expanded = <String>{};
  late Future<List<BuyerSupportCase>>? _cases = widget.loadCases?.call();

  Future<void> _reloadCases() async {
    final pending = widget.loadCases?.call();
    if (pending == null) return;
    setState(() {
      _cases = pending;
    });
    try {
      await pending;
    } catch (_) {
      // The FutureBuilder shows the retry action.
    }
  }

  BoxDecoration _card({bool selected = false}) => BoxDecoration(
    color: Colors.white,
    borderRadius: BuyerDesign.cardRadius,
    border: Border.all(color: selected ? BuyerDesign.primary : _divider),
    boxShadow: const [
      BoxShadow(color: Color(0x0b0f172a), blurRadius: 3, offset: Offset(0, 1)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final faqs = _faqs
        .where(
          (faq) =>
              (_topic == null || _topic == faq.$1) &&
              ('${faq.$2} ${faq.$3}'.toLowerCase().contains(_query)),
        )
        .toList();
    final order = widget.order;
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        surfaceTintColor: Colors.transparent,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: const Text('ศูนย์ช่วยเหลือ', style: _heading),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: IconButton(
              tooltip: 'โปรไฟล์',
              onPressed: widget.openAccount,
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: BuyerDesign.tint,
                child: buyerIcon('help_profile', BuyerDesign.primary, 20),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: RefreshIndicator(
              onRefresh: _reloadCases,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _paleBlue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        buyerIcon('help_info', const Color(0xff1e40af), 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ค้นหาคำตอบ หรือติดต่อร้านผ่านแชท',
                            style: BuyerDesign.caption.copyWith(
                              color: const Color(0xff1e40af),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Container(
                    decoration: _card(),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: BuyerDesign.inputSurface,
                          child: buyerIcon(
                            'help_search',
                            BuyerDesign.primary,
                            20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            style: BuyerDesign.body,
                            textInputAction: TextInputAction.search,
                            onChanged: (value) => setState(() {
                              _query = value.trim().toLowerCase();
                              _expanded.clear();
                            }),
                            decoration: const InputDecoration(
                              hintText: 'ค้นหาปัญหา หรือหัวข้อที่ต้องการความช่วยเหลือ...',
                              hintStyle: TextStyle(
                                color: BuyerDesign.muted,
                                fontSize: 14,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_query.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 4),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          faqs.isEmpty
                              ? 'ไม่พบคำถาม ลองค้นหาด้วยคำอื่น'
                              : 'พบ ${faqs.length} คำถาม',
                          style: BuyerDesign.caption,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FutureBuilder<List<BuyerSupportCase>>(
                    future: _cases,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return TextButton(
                          onPressed: _reloadCases,
                          child: const Text('โหลดสถานะเคสไม่สำเร็จ ลองใหม่'),
                        );
                      }
                      final cases = snapshot.data ?? const [];
                      if (cases.isEmpty && order != null) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _orderCard(order),
                        );
                      }
                      return Column(
                        children: [
                          for (final item in cases)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _caseCard(item),
                            ),
                        ],
                      );
                    },
                  ),
                  const Text('หมวดหมู่ช่วยเหลือด่วน', style: _heading),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = (constraints.maxWidth - 20) / 3;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final topic in _Topic.values)
                            SizedBox(width: width, child: _topicCard(topic)),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('คำถามที่พบบ่อย', style: _heading),
                      ),
                      Text('${faqs.length} คำถาม', style: BuyerDesign.caption),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (faqs.isNotEmpty)
                    Container(
                      decoration: _card(),
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          for (var index = 0; index < faqs.length; index++) ...[
                            if (index > 0)
                              const Divider(height: 1, color: _divider),
                            _accordion(faqs[index].$2, faqs[index].$3),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: widget.openChat,
                    style: BuyerDesign.primaryAction(height: 52),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        buyerIcon('help_chat', Colors.white, 20),
                        const SizedBox(width: 8),
                        const Flexible(child: Text('แชทกับฝ่ายช่วยเหลือ')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      buyerIcon('help_lock', BuyerDesign.muted, 14),
                      const SizedBox(width: 4),
                      const Flexible(
                        child: Text(
                          'ไม่ควรส่งรหัสผ่านหรือข้อมูลลับในแชท',
                          style: BuyerDesign.caption,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topicCard(_Topic topic) {
    final selected = _topic == topic;
    return Semantics(
      button: true,
      selected: selected,
      child: DecoratedBox(
        decoration: _card(selected: selected),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BuyerDesign.cardRadius,
            onTap: () => setState(() {
              _topic = selected ? null : topic;
              _expanded.clear();
            }),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 88),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _paleBlue,
                      child: buyerIcon(
                        'help_${topic.icon}',
                        BuyerDesign.primary,
                        20,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      topic.label,
                      textAlign: TextAlign.center,
                      style: BuyerDesign.caption.copyWith(
                        color: BuyerDesign.ink,
                        fontWeight: FontWeight.w500,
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
  }

  Widget _accordion(String question, String answer) {
    final expanded = _expanded.contains(question);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            expanded: expanded,
            child: TextButton(
              onPressed: () => setState(() {
                if (!_expanded.remove(question)) _expanded.add(question);
              }),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 8,
                ),
                minimumSize: const Size(0, 54),
                visualDensity: VisualDensity.standard,
                alignment: Alignment.centerLeft,
              ),
              child: Row(
                children: [
                  Expanded(child: Text(question, style: BuyerDesign.body)),
                  const SizedBox(width: 8),
                  RotatedBox(
                    quarterTurns: expanded ? 2 : 0,
                    child: buyerIcon('help_expand', BuyerDesign.muted, 20),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
            child: Text(answer, style: BuyerDesign.caption),
          ),
      ],
    );
  }

  Widget _orderCard(HistoryOrder order) => Container(
    decoration: _card(),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(
            color: _paleBlue,
            borderRadius: BuyerDesign.buttonRadius,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              order.statusLabel,
              style: BuyerDesign.caption.copyWith(color: BuyerDesign.primary),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(order.name, style: _heading),
        const SizedBox(height: 4),
        Text('คำสั่งซื้อ ${order.id}', style: BuyerDesign.caption),
        const SizedBox(height: 12),
        TextButton(
          onPressed: widget.openOrder,
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text('ดูรายละเอียดความคืบหน้า'),
        ),
      ],
    ),
  );

  Widget _caseCard(BuyerSupportCase supportCase) => Container(
    decoration: _card(),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            decoration: BoxDecoration(
              color: _paleBlue,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              supportCase.statusLabel,
              style: BuyerDesign.caption.copyWith(
                color: BuyerDesign.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(supportCase.id, style: BuyerDesign.body),
        Text('คำสั่งซื้อ ${supportCase.orderId}', style: BuyerDesign.caption),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () async {
            await widget.openCaseOrder?.call(supportCase.orderId);
            if (mounted) await _reloadCases();
          },
          style: TextButton.styleFrom(
            foregroundColor: BuyerDesign.primary,
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.zero,
          ),
          child: const Text('ดูรายละเอียดความคืบหน้า'),
        ),
      ],
    ),
  );
}
