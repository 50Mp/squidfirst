import 'package:flutter/material.dart';

import 'buyer_design.dart';
import 'buyer_feed_search.dart';
import 'buyer_orders_api.dart';
import 'buyer_post_draft.dart';

/// BUY-06 uses the real Buyer username/password contract on this build.
class BuyerSignInPage extends StatefulWidget {
  const BuyerSignInPage({
    super.key,
    required this.api,
    required this.native,
    this.onSignedIn,
  });
  final BuyerOrdersApi api;
  final bool native;
  final VoidCallback? onSignedIn;

  @override
  State<BuyerSignInPage> createState() => _BuyerSignInPageState();
}

class _BuyerSignInPageState extends State<BuyerSignInPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final username = _username.text.trim();
    final password = _password.text;
    if (username.length < 3 || password.length < 12) {
      setState(() => _error = 'ตรวจชื่อผู้ใช้และรหัสผ่านอีกครั้ง');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.signIn(username, password, native: widget.native);
      widget.onSignedIn?.call();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'เข้าสู่ระบบไม่สำเร็จ กรุณาตรวจข้อมูลแล้วลองอีกครั้ง',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BuyerDesign.inputSurface,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: (ModalRoute.canPopOf(context) ?? false)
          ? const Center(child: BuyerBackButton())
          : null,
      backgroundColor: Colors.white,
      title: const Text('SQUID FIRST', style: BuyerDesign.title),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 24),
            const Text('ยินดีต้อนรับกลับ', style: BuyerDesign.title),
            const Text(
              'เข้าสู่ระบบเพื่อจัดการเติมเกม',
              style: BuyerDesign.body,
            ),
            const SizedBox(height: 24),
            AutofillGroup(
              child: Column(
                children: [
                  TextField(
                    controller: _username,
                    enabled: !_busy,
                    autofillHints: const [AutofillHints.username],
                    decoration: _input('ชื่อผู้ใช้'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                    decoration: _input('รหัสผ่าน'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_error case final error?) Text(error, style: BuyerDesign.body),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: BuyerDesign.primaryAction(),
              child: Text(_busy ? 'กำลังเข้าสู่ระบบ…' : 'เข้าสู่ระบบ'),
            ),
          ],
        ),
      ),
    ),
  );
}

InputDecoration _input(String label) => const InputDecoration(
  filled: true,
  fillColor: Colors.white,
  border: OutlineInputBorder(borderRadius: BuyerDesign.buttonRadius),
).copyWith(labelText: label);

class BuyerFeedPreview extends StatefulWidget {
  const BuyerFeedPreview({
    super.key,
    this.navigation,
    this.draft,
    this.allowFriends,
  });
  final Widget? navigation;
  final BuyerPostDraft? draft;
  final Future<bool> Function()? allowFriends;

  @override
  State<BuyerFeedPreview> createState() => _BuyerFeedPreviewState();
}

class _BuyerFeedPreviewState extends State<BuyerFeedPreview> {
  static const _tabs = ['ชุมชน', 'กำลังติดตาม', 'สำหรับคุณ'];
  static const List<BuyerFeedPost> _posts = [
    (
      'Player••57',
      'Mobile Legends',
      'แชร์เทคนิคจังหวะเข้าทำไฟต์ของเมจ Gusion ช่วงเลทเกม',
    ),
    (
      'Gamer••19',
      'RoV',
      'เทคนิคการคุมเลนกลาง: เช็กพุ่มไม้ข้างแม่น้ำก่อนเดินเติมไฟต์',
    ),
    (
      'ProGamer••91',
      'Free Fire',
      'เปรียบเทียบการเลือกเซ็ตไอเทมสำหรับโหมดจัดอันดับ',
    ),
  ];
  final _pages = PageController();
  late final _draft = widget.draft ?? BuyerPostDraft();
  int _selected = 2;
  bool _openingComposer = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final found = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 390),
      backgroundColor: const Color(0xff111827),
      barrierColor: const Color(0x99000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const BuyerFeedSearch(posts: _posts),
    );
    if (!mounted || found == null) return;
    if (_selected == 1) {
      if (found == 1) return;
      setState(() => _selected = 0);
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted && _pages.hasClients) _pages.jumpToPage(found);
  }

  Future<void> _compose() async {
    if (_openingComposer) return;
    _openingComposer = true;
    var allowFriends = false;
    try {
      allowFriends = await (widget.allowFriends?.call() ?? Future.value(true));
    } catch (_) {
      // With no current permission, the draft remains private.
    } finally {
      _openingComposer = false;
    }
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            BuyerPostEditor(draft: _draft, allowFriends: allowFriends),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final posts = _selected == 1 ? [_posts[1]] : _posts;
    return Scaffold(
      backgroundColor: const Color(0xff0b101a),
      bottomNavigationBar: widget.navigation,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 44,
        backgroundColor: BuyerDesign.feedNavigation,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('ฟีด', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          _headerAction('ค้นหา', 'feed_search', Colors.white10, _search),
          _headerAction(
            'สร้างโพสต์ใหม่',
            'feed_compose',
            const Color(0xff1e4acf),
            _compose,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: 44,
              child: Stack(
                children: [
                  const Positioned.fill(
                    top: 5,
                    bottom: 5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xff2a2a31),
                        borderRadius: BorderRadius.all(Radius.circular(11)),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < _tabs.length; i++)
                        Expanded(child: _feedTab(i)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Divider(
            height: 1,
            thickness: 1,
            color: BuyerDesign.feedDivider,
          ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'ข้อมูลตัวอย่าง • สำหรับทดสอบการใช้งาน',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              scrollDirection: Axis.vertical,
              itemCount: posts.length,
              itemBuilder: (context, index) {
                final (name, game, text) = posts[index];
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xff0b2030), Color(0xff051411)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BuyerDesign.cardRadius,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            game,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            text,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerAction(
    String label,
    String asset,
    Color color,
    VoidCallback action,
  ) => IconButton(
    tooltip: label,
    onPressed: action,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    padding: EdgeInsets.zero,
    icon: CircleAvatar(
      radius: 16,
      backgroundColor: color,
      child: buyerIcon(asset, Colors.white, 16),
    ),
  );

  Widget _feedTab(int index) {
    final selected = _selected == index;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: () {
          if (_selected == index) return;
          if (_pages.hasClients) _pages.jumpToPage(0);
          setState(() => _selected = index);
        },
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? const Color(0xff1e4acf) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                _tabs[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xffcbd5e1),
                  fontSize: 13,
                  height: 18 / 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
