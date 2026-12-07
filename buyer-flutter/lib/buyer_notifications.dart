import 'package:flutter/material.dart';

import 'account_orders.dart';
import 'buyer_design.dart';
import 'order_history.dart';

enum _Category {
  all('ทั้งหมด'),
  orders('คำสั่งซื้อ'),
  feed('ฟีด'),
  system('ระบบ');

  const _Category(this.label);
  final String label;
}

/// BUY-32. The order API supplies current states, without unread flags or events.
class BuyerNotificationsPage extends StatefulWidget {
  const BuyerNotificationsPage({
    super.key,
    required this.loadOrders,
    required this.openOrder,
    required this.signIn,
    required this.openAccount,
    this.openSettings,
    this.navigation,
  });

  final Future<List<HistoryOrder>> Function() loadOrders;
  final Future<void> Function(String id) openOrder;
  final Future<void> Function() signIn;
  final VoidCallback openAccount;
  final VoidCallback? openSettings;
  final Widget? navigation;

  @override
  State<BuyerNotificationsPage> createState() => _BuyerNotificationsPageState();
}

class _BuyerNotificationsPageState extends State<BuyerNotificationsPage> {
  late Future<List<HistoryOrder>> _orders = widget.loadOrders();
  _Category _category = _Category.all;
  bool _covered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && _covered) _orders = widget.loadOrders();
    _covered = !current;
  }

  void _reload() {
    final orders = widget.loadOrders();
    setState(() {
      _orders = orders;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff5f6f8),
    appBar: AppBar(
      backgroundColor: Colors.white,
      leading: const Center(child: BuyerBackButton()),
      titleSpacing: 8,
      title: Text(
        'การแจ้งเตือน',
        style: BuyerDesign.title.copyWith(fontSize: 18),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: IconButton(
            tooltip: 'โปรไฟล์',
            style: IconButton.styleFrom(
              backgroundColor: BuyerDesign.inputSurface,
            ),
            onPressed: widget.openAccount,
            icon: buyerIcon('notification_profile', BuyerDesign.ink, 20),
          ),
        ),
      ],
    ),
    bottomNavigationBar: widget.navigation,
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: FutureBuilder<List<HistoryOrder>>(
          future: _orders,
          builder: (context, snapshot) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final category in _Category.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(category.label),
                          labelStyle: BuyerDesign.body.copyWith(
                            color: _category == category
                                ? Colors.white
                                : BuyerDesign.muted,
                          ),
                          selected: _category == category,
                          onSelected: (_) =>
                              setState(() => _category = category),
                          showCheckmark: false,
                          backgroundColor: Colors.white,
                          selectedColor: BuyerDesign.primary,
                          side: BorderSide(
                            color: _category == category
                                ? BuyerDesign.primary
                                : BuyerDesign.border,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData &&
                  widget.openSettings != null) ...[
                const SizedBox(height: 8),
                Material(
                  color: Colors.white,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BuyerDesign.cardRadius,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: BuyerDesign.tint,
                        borderRadius: BuyerDesign.buttonRadius,
                      ),
                      child: buyerIcon(
                        'settings_bell',
                        BuyerDesign.primary,
                        20,
                      ),
                    ),
                    title: Text(
                      'ตั้งค่าการแจ้งเตือน',
                      style: BuyerDesign.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'จัดการการแจ้งเตือนแอปและการอัปเดตไอเทม',
                      style: BuyerDesign.caption,
                    ),
                    trailing: buyerIcon(
                      'account_chevron',
                      BuyerDesign.muted,
                      20,
                    ),
                    onTap: widget.openSettings,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ..._content(snapshot),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(AsyncSnapshot<List<HistoryOrder>> snapshot) {
    if (_category == _Category.feed || _category == _Category.system) {
      return [const _EmptyState('ยังไม่เปิดใช้การแจ้งเตือนหมวดนี้')];
    }
    if (snapshot.connectionState != ConnectionState.done) {
      return [
        const Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'กำลังโหลดการแจ้งเตือน',
          ),
        ),
      ];
    }
    if (snapshot.error is BuyerSignInRequired) {
      return [
        const _EmptyState(
          'ดูสถานะคำสั่งซื้อของคุณหลังเข้าสู่ระบบ',
          title: 'กรุณาเข้าสู่ระบบ',
        ),
        Center(
          child: TextButton(
            onPressed: widget.signIn,
            child: const Text('เข้าสู่ระบบ'),
          ),
        ),
      ];
    }
    if (snapshot.hasError) {
      return [
        const Center(child: Text('โหลดสถานะคำสั่งซื้อไม่สำเร็จ')),
        Center(
          child: TextButton(onPressed: _reload, child: const Text('ลองใหม่')),
        ),
      ];
    }
    final orders = snapshot.data ?? const <HistoryOrder>[];
    if (orders.isEmpty) {
      return [const _EmptyState('ไม่มีรายการใหม่ในหมวดหมู่นี้')];
    }
    return [
      const Text('สถานะล่าสุดของออเดอร์', style: BuyerDesign.body),
      const SizedBox(height: 8),
      for (final order in orders)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Colors.white,
            shape: const RoundedRectangleBorder(
              borderRadius: BuyerDesign.cardRadius,
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: BuyerDesign.tint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: buyerIcon('notification_order', BuyerDesign.primary, 24),
              ),
              title: Text(
                order.statusLabel,
                style: BuyerDesign.body.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${order.name}\n${order.id}',
                style: BuyerDesign.caption,
              ),
              onTap: () => widget.openOrder(order.id),
            ),
          ),
        ),
    ];
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.message, {this.title = 'ไม่มีการแจ้งเตือน'});

  final String message;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 32, bottom: 8),
    child: Column(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BuyerDesign.buttonRadius,
            border: Border.all(color: BuyerDesign.border),
          ),
          child: buyerIcon('notification_empty', BuyerDesign.muted, 32),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        Text(message, textAlign: TextAlign.center, style: BuyerDesign.caption),
      ],
    ),
  );
}
