import 'package:flutter/material.dart';

import 'buyer_design.dart';

class BuyerPrivacyPreferences {
  const BuyerPrivacyPreferences({
    required this.feedSharing,
    required this.marketingAllowed,
  });

  factory BuyerPrivacyPreferences.fromJson(Map<String, dynamic> json) =>
      BuyerPrivacyPreferences(
        feedSharing: json['feed_sharing'] as bool,
        marketingAllowed: json['marketing_allowed'] as bool,
      );

  final bool feedSharing, marketingAllowed;

  BuyerPrivacyPreferences copyWith({
    bool? feedSharing,
    bool? marketingAllowed,
  }) => BuyerPrivacyPreferences(
    feedSharing: feedSharing ?? this.feedSharing,
    marketingAllowed: marketingAllowed ?? this.marketingAllowed,
  );

  Map<String, bool> toJson() => {
    'feed_sharing': feedSharing,
    'marketing_allowed': marketingAllowed,
  };
}

class BuyerPrivacyData {
  const BuyerPrivacyData(this.preferences, this.defaults);

  factory BuyerPrivacyData.fromJson(Map<String, dynamic> json) =>
      BuyerPrivacyData(
        BuyerPrivacyPreferences.fromJson(
          json['preferences'] as Map<String, dynamic>,
        ),
        BuyerPrivacyPreferences.fromJson(
          json['defaults'] as Map<String, dynamic>,
        ),
      );

  final BuyerPrivacyPreferences preferences, defaults;
}

/// Buyer-35. This page does not claim consent for systems that are unavailable.
class BuyerPrivacyPage extends StatefulWidget {
  const BuyerPrivacyPage({super.key, required this.load, required this.save});

  final Future<BuyerPrivacyData> Function() load;
  final Future<BuyerPrivacyData> Function(BuyerPrivacyPreferences) save;

  @override
  State<BuyerPrivacyPage> createState() => _BuyerPrivacyPageState();
}

class _BuyerPrivacyPageState extends State<BuyerPrivacyPage> {
  static const _blue = Color(0xff1d4ed8);
  static const _pale = Color(0xffeff4ff);
  static const _teal = Color(0xff006591);
  late Future<BuyerPrivacyData> _load = widget.load();
  BuyerPrivacyPreferences? _edited;
  bool _saving = false;
  bool _saved = false;
  bool _failed = false;

  void _edit(BuyerPrivacyPreferences value) => setState(() {
    _edited = value;
    _saved = false;
    _failed = false;
  });

  Future<void> _save(BuyerPrivacyPreferences value) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saved = false;
      _failed = false;
    });
    try {
      final result = await widget.save(value);
      if (!mounted) return;
      setState(() {
        _edited = result.preferences;
        _saved = true;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: const Color(0xfff8f9ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: const Text('ความเป็นส่วนตัว', style: BuyerDesign.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: _teal,
              child: buyerIcon('person', Colors.white, 18),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: FutureBuilder<BuyerPrivacyData>(
            future: _load,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = snapshot.data;
              if (data == null) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('โหลดการตั้งค่าความเป็นส่วนตัวไม่สำเร็จ'),
                      TextButton(
                        onPressed: () {
                          final retry = widget.load();
                          setState(() {
                            _load = retry;
                          });
                        },
                        child: const Text('ลองอีกครั้ง'),
                      ),
                    ],
                  ),
                );
              }
              return _body(data, _edited ?? data.preferences);
            },
          ),
        ),
      ),
    ),
  );

  Widget _body(BuyerPrivacyData data, BuyerPrivacyPreferences prefs) =>
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          const Text(
            'การควบคุมความเป็นส่วนตัวและความยินยอม',
            style: BuyerDesign.title,
          ),
          const Text(
            'เลือกการเปิดเผยในฟีดและสิทธิ์เกี่ยวกับโปรโมชัน',
            style: BuyerDesign.caption,
          ),
          const SizedBox(height: 16),
          _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                buyerIcon('notification_lock', _teal, 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'ข้อมูลจำเป็นต่อการให้บริการ',
                        style: BuyerDesign.body,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'ข้อมูลบัญชีและประวัติธุรกรรมใช้สำหรับเข้าสู่ระบบและดำเนินการตามคำสั่งซื้อของคุณ',
                  style: BuyerDesign.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text('หมวดหมู่ความยินยอม', style: BuyerDesign.title),
              ),
              TextButton(
                onPressed: _saving ? null : () => _edit(data.defaults),
                style: TextButton.styleFrom(foregroundColor: _blue),
                child: const Text('รีเซ็ตสิทธิ์'),
              ),
            ],
          ),
          _toggle(
            'privacy_feed',
            'การเปิดเผยข้อมูลในฟีด',
            prefs.feedSharing
                ? 'เลือกผู้ชมเฉพาะเพื่อนในร่างโพสต์ได้ · ซ่อน UID จริง'
                : 'ร่างโพสต์แสดงเฉพาะฉัน · ซ่อน UID จริง',
            prefs.feedSharing,
            (value) => _edit((_edited ?? prefs).copyWith(feedSharing: value)),
          ),
          const SizedBox(height: 12),
          _toggle(
            'privacy_marketing',
            'ข้อเสนอพิเศษและการตลาด',
            'อนุญาตให้เปิดหมวดการตลาดในหน้าตั้งค่าการแจ้งเตือน',
            prefs.marketingAllowed,
            (value) => _edit((_edited ?? prefs).copyWith(marketingAllowed: value)),
          ),
          const SizedBox(height: 12),
          _card(
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ส่วนที่ยังไม่เปิดใช้งาน', style: BuyerDesign.body),
                SizedBox(height: 6),
                Text(
                  'การวิเคราะห์แมตช์ การเก็บภาพผลแข่ง คำแนะนำเฉพาะบุคคล สถิติเพื่อพัฒนาแอป และคำขอข้อมูลบัญชี',
                  style: BuyerDesign.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : () => _save(_edited ?? prefs),
            style: BuyerDesign.primaryAction(height: 52),
            child: Text(
              _saving ? 'กำลังบันทึก' : 'บันทึกการตั้งค่าความเป็นส่วนตัว',
            ),
          ),
          if (_saved || _failed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _failed
                      ? 'บันทึกการตั้งค่าไม่สำเร็จ กรุณาลองอีกครั้ง'
                      : 'บันทึกการตั้งค่าความเป็นส่วนตัวเรียบร้อยแล้ว',
                  style: BuyerDesign.caption,
                ),
              ),
            ),
        ],
      );

  Widget _toggle(
    String icon,
    String title,
    String detail,
    bool value,
    ValueChanged<bool> onChanged,
  ) => _card(
    MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: _pale,
              borderRadius: BuyerDesign.buttonRadius,
            ),
            child: buyerIcon(icon, _teal, 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: BuyerDesign.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(detail, style: BuyerDesign.caption),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: _saving ? null : onChanged,
            activeTrackColor: _blue,
            activeThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xffd3e4fe),
            inactiveThumbColor: Colors.white,
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    ),
  );

  Widget _card(Widget child) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BuyerDesign.cardRadius,
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}
