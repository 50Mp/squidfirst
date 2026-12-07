import 'package:flutter/material.dart';

import 'buyer_design.dart';

enum HistoryFilter {
  all('ทั้งหมด'),
  action('ต้องทำต่อ'),
  progress('กำลังดำเนินการ'),
  completed('สำเร็จ'),
  topUp('เติมเกม'),
  gear('อุปกรณ์');

  const HistoryFilter(this.label);
  final String label;
}

class HistoryOrder {
  const HistoryOrder({
    required this.id,
    required this.name,
    required this.amount,
    required this.date,
    required this.status,
    required this.statusLabel,
    required this.description,
    this.gear = false,
  });

  final String id, name, amount, date, statusLabel, description;
  final HistoryFilter status;
  final bool gear;
}

/// Buyer MASTER R02, Stitch frame 050d953a3437460c81842d9a42ca9dfd.
class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({
    super.key,
    required this.loadOrders,
    required this.openOrder,
    this.preview = false,
    this.initialOrderId,
    this.navigation,
    this.openAccount,
  });

  final Future<List<HistoryOrder>> Function() loadOrders;
  final Future<void> Function(HistoryOrder) openOrder;
  final bool preview;
  final String? initialOrderId;
  final Widget? navigation;
  final VoidCallback? openAccount;

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  final _search = TextEditingController();
  final _filters = GlobalKey();
  HistoryFilter _filter = HistoryFilter.all;
  List<HistoryOrder> _orders = const [];
  bool _loading = false;
  bool _failed = false;
  DateTime? _lastUpdated;
  bool _openedInitial = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final orders = await widget.loadOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _lastUpdated = DateTime.now();
      });
      if (!_openedInitial && widget.initialOrderId != null) {
        final initial = orders
            .where((item) => item.id == widget.initialOrderId)
            .firstOrNull;
        if (initial != null) {
          _openedInitial = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && ModalRoute.of(context)?.isCurrent == true) {
              _open(initial);
            }
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _orders = const [];
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(HistoryOrder order) async {
    if (_opening) return;
    _opening = true;
    try {
      await widget.openOrder(order);
      if (mounted) await _load();
    } finally {
      _opening = false;
    }
  }

  bool _matches(HistoryOrder order) {
    final query = _search.text.trim().toLowerCase();
    final matchesFilter = switch (_filter) {
      HistoryFilter.all => true,
      HistoryFilter.topUp => !order.gear,
      HistoryFilter.gear => order.gear,
      _ => order.status == _filter,
    };
    return matchesFilter &&
        (order.id.toLowerCase().contains(query) ||
            order.name.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _orders.where(_matches).toList();
    return Scaffold(
      backgroundColor: const Color(0xfff5f6f8),
      appBar: AppBar(
        toolbarHeight: 64,
        backgroundColor: Colors.white,
        leadingWidth: 64,
        leading: const Padding(
          padding: EdgeInsets.only(left: 20),
          child: Center(child: BuyerBackButton()),
        ),
        titleSpacing: 8,
        title: const Text('ออเดอร์', style: BuyerDesign.title),
        actions: [
          IconButton(
            tooltip: 'ตัวกรองประวัติ',
            icon: buyerIcon('history_filter', BuyerDesign.muted, 20),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            onPressed: () {
              if (_filters.currentContext case final target?) {
                Scrollable.ensureVisible(target);
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 20),
            child: IconButton(
              tooltip: 'โปรไฟล์ส่วนตัว',
              onPressed: widget.openAccount,
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2,
                    color: BuyerDesign.primary.withValues(alpha: .2),
                  ),
                ),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: BuyerDesign.tint,
                  child: buyerIcon('history_profile', BuyerDesign.primary, 20),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.navigation ?? const BuyerOrderNavigation(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                if (widget.preview) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xfffffbeb),
                      border: Border.all(color: const Color(0xfffef3c7)),
                      borderRadius: BuyerDesign.buttonRadius,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'ข้อมูลตัวอย่าง • สำหรับทดสอบการใช้งาน\nตัวอย่างการแสดงผลรายการออเดอร์',
                        style: TextStyle(
                          color: Color(0xff92400e),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        _lastUpdated == null
                            ? 'กำลังโหลดรายการ'
                            : 'อัปเดตล่าสุด: ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_lastUpdated!))}',
                        style: BuyerDesign.caption,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _loading ? null : _load,
                      icon: buyerIcon('refresh', BuyerDesign.primary, 16),
                      label: const Text('รีเฟรชสถานะ'),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: BuyerDesign.primary,
                        minimumSize: const Size(0, 44),
                        visualDensity: VisualDensity.standard,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  decoration: InputDecoration(
                    hintText: 'ค้นหารหัสออเดอร์, ชื่อเกม หรือสินค้า...',
                    hintStyle: BuyerDesign.caption.copyWith(fontSize: 14),
                    prefixIcon: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: buyerIcon('search', BuyerDesign.muted, 18),
                    ),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'ล้างการค้นหา',
                            onPressed: () => setState(_search.clear),
                            icon: buyerIcon('close', BuyerDesign.muted, 18),
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    enabledBorder: const OutlineInputBorder(
                      borderRadius: BuyerDesign.buttonRadius,
                      borderSide: BorderSide(color: BuyerDesign.border),
                    ),
                    focusedBorder: const OutlineInputBorder(
                      borderRadius: BuyerDesign.buttonRadius,
                      borderSide: BorderSide(
                        color: BuyerDesign.primary,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  key: _filters,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in HistoryFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(
                            right: BuyerDesign.space,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: ChoiceChip(
                              label: Text(
                                filter.label,
                                style: TextStyle(
                                  color: _filter == filter
                                      ? Colors.white
                                      : BuyerDesign.muted,
                                ),
                              ),
                              selected: _filter == filter,
                              onSelected: (_) =>
                                  setState(() => _filter = filter),
                              showCheckmark: false,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              shape: const StadiumBorder(),
                              selectedColor: BuyerDesign.primary,
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: _filter == filter
                                    ? BuyerDesign.primary
                                    : BuyerDesign.border,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                if (_failed)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'โหลดออเดอร์ไม่สำเร็จ กรุณารีเฟรชสถานะ',
                      style: BuyerDesign.body,
                    ),
                  ),
                if (filtered.isEmpty && !_loading && !_failed)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        Text(
                          'ไม่พบคำสั่งซื้อที่ค้นหา',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'ลองเปลี่ยนคำค้นหาหรือเลือกสถานะทั้งหมด',
                          style: BuyerDesign.caption,
                        ),
                      ],
                    ),
                  ),
                for (final order in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _HistoryCard(order: order, open: () => _open(order)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.order, required this.open});

  final HistoryOrder order;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final needsAction = order.status == HistoryFilter.action;
    final completed = order.status == HistoryFilter.completed;
    final color = needsAction
        ? const Color(0xff92400e)
        : completed
        ? const Color(0xff047857)
        : BuyerDesign.primary;
    final wash = needsAction
        ? const Color(0xfffffbeb)
        : completed
        ? const Color(0xffecfdf5)
        : BuyerDesign.tint;
    final glyph = needsAction
        ? 'warning'
        : (completed
              ? 'check_circle'
              : order.gear
              ? 'inventory_2'
              : 'sports_esports');
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BuyerDesign.cardRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.id,
                        style: BuyerDesign.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(order.date, style: BuyerDesign.caption),
                    ],
                  ),
                ),
                Flexible(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: wash,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        order.statusLabel,
                        style: BuyerDesign.caption.copyWith(color: color),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                color: BuyerDesign.inputSurface,
                borderRadius: BuyerDesign.buttonRadius,
                border: Border.all(color: BuyerDesign.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: wash,
                      child: buyerIcon(glyph, color, 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            needsAction
                                ? 'รายการรอดำเนินการตรวจสอบ'
                                : order.name,
                            style: BuyerDesign.body.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(order.description, style: BuyerDesign.caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('ยอดรวมชำระ', style: BuyerDesign.caption),
                ),
                const SizedBox(width: BuyerDesign.space),
                Flexible(
                  child: Text(
                    order.amount,
                    textAlign: TextAlign.end,
                    style: BuyerDesign.title,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (needsAction)
              FilledButton(
                onPressed: open,
                style: BuyerDesign.primaryAction(height: 44).copyWith(
                  backgroundColor: const WidgetStatePropertyAll(
                    Color(0xfff59e0b),
                  ),
                ),
                child: const Text('ตรวจสอบรายการเดิม'),
              )
            else
              TextButton(
                onPressed: open,
                style: BuyerDesign.secondary(height: 44),
                child: const Text('ดูรายละเอียด'),
              ),
          ],
        ),
      ),
    );
  }
}
