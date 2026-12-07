import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_profile.dart';
import 'buyer_settings.dart';
import 'order_history.dart';

class BuyerAccountOrders {
  const BuyerAccountOrders({required this.username, required this.orders});

  final String username;
  final List<HistoryOrder> orders;
}

class BuyerSignInRequired implements Exception {
  const BuyerSignInRequired();
}

/// Private recent orders section from BUY-05 (P2-09).
class AccountOrdersPage extends StatefulWidget {
  const AccountOrdersPage({
    super.key,
    required this.loadAccount,
    required this.openHistory,
    this.preview = false,
    this.openStore,
    this.openHome,
    this.openFeed,
    this.signIn,
    this.signOut,
    this.openNotifications,
    this.openPrivacy,
    this.openDisplaySettings,
    this.openHelp,
    this.loadProfile,
    this.saveProfile,
  });

  final Future<BuyerAccountOrders> Function() loadAccount;
  final Future<void> Function() openHistory;
  final bool preview;
  final VoidCallback? openStore, openHome, openFeed;
  final Future<void> Function()? signIn, signOut;
  final void Function(BuildContext)? openNotifications,
      openPrivacy,
      openDisplaySettings,
      openHelp;
  final Future<BuyerProfile?> Function()? loadProfile;
  final Future<void> Function(BuyerProfile)? saveProfile;

  @override
  State<AccountOrdersPage> createState() => _AccountOrdersPageState();
}

enum _RecentFilter {
  all('ทั้งหมด'),
  unpaid('รอชำระ'),
  shipping('กำลังจัดส่ง'),
  complete('สำเร็จ');

  const _RecentFilter(this.label);
  final String label;

  bool matches(HistoryOrder order) => switch (this) {
    all => true,
    unpaid => order.statusLabel == 'รอชำระเงิน',
    shipping => order.gear && order.status == HistoryFilter.progress,
    complete => order.status == HistoryFilter.completed,
  };
}

/// This preview only accepts the explicitly editable public-profile fields.
class _PublicProfilePreview extends StatelessWidget {
  const _PublicProfilePreview({
    required this.returnToAccount,
    required this.profile,
    required this.loading,
    required this.failed,
  });

  final VoidCallback returnToAccount;
  final BuyerProfile? profile;
  final bool loading, failed;

  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey('buyer-public-profile-preview'),
    padding: const EdgeInsets.all(16),
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: const BoxDecoration(
          color: Color(0xfff59e0b),
          borderRadius: BuyerDesign.buttonRadius,
        ),
        child: Row(
          children: [
            buyerIcon('account_public', BuyerDesign.ink, 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'ตัวอย่างมุมมองสาธารณะ',
                style: BuyerDesign.caption.copyWith(
                  color: BuyerDesign.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: returnToAccount,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xff92400e),
                backgroundColor: Colors.white,
                textStyle: BuyerDesign.caption,
              ),
              child: const Text('กลับบัญชีของฉัน'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BuyerDesign.cardRadius,
        child: ColoredBox(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 152,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      bottom: 40,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xff1e293b),
                              Color(0xff334155),
                              Color(0xff312e81),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 40,
                        backgroundColor: Colors.white,
                        child: CircleAvatar(
                          radius: 36,
                          backgroundColor: const Color(0xfff1f5f9),
                          child: buyerIcon(
                            'notification_profile',
                            BuyerDesign.muted,
                            32,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: _profileContent(),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      const Text('โพสต์', style: BuyerDesign.title),
      const SizedBox(height: 8),
      const Text('ยังไม่มีโพสต์สาธารณะให้แสดง', style: BuyerDesign.caption),
    ],
  );

  Widget _profileContent() {
    final data = profile;
    if (loading) return const LinearProgressIndicator();
    if (failed) {
      return const Text('โหลดโปรไฟล์ไม่สำเร็จ', style: BuyerDesign.body);
    }
    if (data == null) {
      return const Text(
        'ยังไม่มีข้อมูลโปรไฟล์สาธารณะ',
        style: BuyerDesign.body,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(data.displayName, style: BuyerDesign.title),
        Text('@${data.handle}', style: BuyerDesign.caption),
        if (data.bio.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(data.bio, style: BuyerDesign.body),
        ],
        if (data.gameTags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final tag in data.gameTags)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: BuyerDesign.inputSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(tag, style: BuyerDesign.caption),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _AccountOrdersPageState extends State<AccountOrdersPage> {
  late Future<BuyerAccountOrders> _account = widget.loadAccount();
  late Future<BuyerProfile?> _profile = _loadProfile(_account);
  _RecentFilter _filter = _RecentFilter.all;
  bool _public = false;
  bool _covered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && _covered) _load();
    _covered = !current;
  }

  Future<BuyerProfile?> _loadProfile(Future<BuyerAccountOrders> account) async {
    final load = widget.loadProfile;
    if (load == null) return null;
    try {
      await account;
    } catch (_) {
      return null;
    }
    return load();
  }

  void _load() {
    _account = widget.loadAccount();
    _profile = _loadProfile(_account);
  }

  void _refresh() => setState(_load);

  void _togglePublic() => setState(() => _public = !_public);

  void _settings(String username) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => BuyerSettingsPage(
        username: username,
        signOut: widget.signOut,
        openNotifications: widget.openNotifications,
        openPrivacy: widget.openPrivacy,
        openDisplaySettings: widget.openDisplaySettings,
        openHelp: widget.openHelp,
      ),
    ),
  );

  void _editProfile(BuyerProfile? profile) {
    final save = widget.saveProfile;
    if (save == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      constraints: const BoxConstraints(maxWidth: 430),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BuyerProfileEditor(profile: profile, save: save),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<BuyerProfile?>(
    future: _profile,
    builder: (context, profileSnapshot) => FutureBuilder<BuyerAccountOrders>(
      future: _account,
      builder: (context, snapshot) =>
          _buildAccount(context, snapshot, profileSnapshot),
    ),
  );

  Widget _buildAccount(
    BuildContext context,
    AsyncSnapshot<BuyerAccountOrders> snapshot,
    AsyncSnapshot<BuyerProfile?> profileSnapshot,
  ) {
    final account = snapshot.connectionState == ConnectionState.done
        ? snapshot.data
        : null;
    final profileLoading =
        profileSnapshot.connectionState != ConnectionState.done;
    final profile = account == null || profileLoading
        ? null
        : profileSnapshot.data;
    return Scaffold(
      backgroundColor: const Color(0xfff5f6f8),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.preview && (ModalRoute.canPopOf(context) ?? false)
            ? const Center(child: BuyerBackButton())
            : null,
        backgroundColor: Colors.white,
        toolbarHeight: 56,
        title: Text('บัญชี', style: BuyerDesign.title.copyWith(fontSize: 18)),
        actions: [
          if (_public || account != null)
            OutlinedButton.icon(
              onPressed: _togglePublic,
              icon: buyerIcon('account_public', BuyerDesign.primary, 14),
              style: OutlinedButton.styleFrom(
                foregroundColor: BuyerDesign.primary,
                backgroundColor: const Color(0xfff8fbff),
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                side: const BorderSide(color: BuyerDesign.primary),
                textStyle: BuyerDesign.caption.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              label: Text(_public ? 'ดูแบบของฉัน' : 'ดูแบบสาธารณะ'),
            ),
          if (!_public && account != null)
            IconButton(
              tooltip: 'การตั้งค่า',
              onPressed: () => _settings(account.username),
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xfff1f5f9),
                child: buyerIcon('account_settings', BuyerDesign.ink, 16),
              ),
            ),
          const SizedBox(width: 12),
        ],
      ),
      bottomNavigationBar: BuyerOrderNavigation(
        activeAccount: true,
        openOrders: account == null || _public ? null : widget.openHistory,
        openStore: widget.openStore,
        openHome: widget.openHome,
        openFeed: widget.openFeed,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: _public
              ? _PublicProfilePreview(
                  returnToAccount: _togglePublic,
                  profile: profile,
                  loading: profileLoading,
                  failed: profileSnapshot.hasError,
                )
              : ListView(
                  key: const PageStorageKey('buyer-private-account'),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (widget.preview)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'ข้อมูลตัวอย่าง • สำหรับทดสอบการใช้งาน',
                          style: BuyerDesign.caption,
                        ),
                      ),
                    if (snapshot.connectionState != ConnectionState.done)
                      const LinearProgressIndicator()
                    else if (account == null) ...[
                      Text(
                        snapshot.error is BuyerSignInRequired
                            ? 'เข้าสู่ระบบเพื่อดูออเดอร์ของคุณ'
                            : 'โหลดข้อมูลบัญชีไม่สำเร็จ',
                        style: BuyerDesign.body,
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed:
                            snapshot.error is BuyerSignInRequired &&
                                widget.signIn != null
                            ? widget.signIn
                            : _refresh,
                        style: BuyerDesign.secondary(),
                        child: Text(
                          snapshot.error is BuyerSignInRequired &&
                                  widget.signIn != null
                              ? 'เข้าสู่ระบบ'
                              : 'ลองอีกครั้ง',
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: BuyerDesign.tint,
                            child: buyerIcon(
                              'history_profile',
                              BuyerDesign.primary,
                              20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              profile?.displayName ?? account.username,
                              style: BuyerDesign.title,
                            ),
                          ),
                          if (widget.saveProfile != null &&
                              !profileLoading &&
                              !profileSnapshot.hasError)
                            OutlinedButton(
                              onPressed: () => _editProfile(profile),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                foregroundColor: BuyerDesign.ink,
                                textStyle: BuyerDesign.caption,
                              ),
                              child: const Text('แก้ไขโปรไฟล์'),
                            ),
                        ],
                      ),
                      if (profileSnapshot.hasError)
                        TextButton(
                          onPressed: _refresh,
                          child: const Text('โหลดโปรไฟล์อีกครั้ง'),
                        ),
                      const SizedBox(height: 16),
                      _recentOrders(account),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _recentOrders(BuyerAccountOrders account) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BuyerDesign.cardRadius,
      border: Border.all(color: BuyerDesign.border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: BuyerDesign.tint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: buyerIcon('account_orders', BuyerDesign.primary, 16),
                ),
              ),
              const SizedBox(width: BuyerDesign.space),
              const Expanded(
                child: Text(
                  'ออเดอร์ล่าสุด',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: widget.openHistory,
                style: TextButton.styleFrom(
                  foregroundColor: BuyerDesign.primary,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                iconAlignment: IconAlignment.end,
                icon: buyerIcon('account_chevron', BuyerDesign.primary, 14),
                label: const Text('ดูทั้งหมด'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in _RecentFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        filter.label,
                        style: TextStyle(
                          fontSize: 11,
                          color: filter == _filter
                              ? Colors.white
                              : BuyerDesign.muted,
                        ),
                      ),
                      selected: filter == _filter,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      visualDensity: VisualDensity.standard,
                      showCheckmark: false,
                      selectedColor: BuyerDesign.primary,
                      backgroundColor: BuyerDesign.inputSurface,
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
          for (final order in account.orders.where(_filter.matches).take(2))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _recentOrder(order),
            ),
          if (!account.orders.any(_filter.matches))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'ยังไม่มีออเดอร์ในสถานะนี้',
                style: BuyerDesign.caption,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _recentOrder(HistoryOrder order) => DecoratedBox(
    decoration: BoxDecoration(
      color: BuyerDesign.inputSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: BuyerDesign.border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.id,
                  style: BuyerDesign.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  order.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BuyerDesign.body,
                ),
                Text(order.statusLabel, style: BuyerDesign.caption),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                order.amount,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
