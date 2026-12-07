import 'package:flutter/material.dart';

import 'buyer_design.dart';

enum BuyerNotificationChannel {
  push('push', 'พุชแจ้งเตือน'),
  inApp('in_app', 'ในแอป'),
  email('email', 'อีเมล');

  const BuyerNotificationChannel(this.key, this.label);
  final String key, label;
}

enum BuyerNotificationCategory {
  recommendations(
    'คำแนะนำความคุ้มค่าจาก SQUID',
    'แพ็กเติมเกมและคำแนะนำตามเกมที่คุณสนใจ',
  ),
  rewards(
    'สิทธิพิเศษและแต้มสะสม SQUID Rewards',
    'แต้มสะสม ภารกิจ และสิทธิประโยชน์สมาชิก',
  ),
  community('ชุมชนและกิจกรรมในฟีด', 'การตอบกลับ การกดถูกใจ และการแท็กในชุมชน'),
  news(
    'ข่าวสารผลิตภัณฑ์และอัปเดตฟีเจอร์',
    'เกมใหม่ การซ่อมบำรุง และฟีเจอร์ใหม่',
  ),
  marketing(
    'สิทธิประโยชน์ทางการตลาดและโปรโมชัน',
    'ข้อเสนอและโปรโมชันจากร้านหรือผู้ให้บริการเกม',
  );

  const BuyerNotificationCategory(this.label, this.detail);
  final String label, detail;

  List<BuyerNotificationChannel> get channels => switch (this) {
    community => const [
      BuyerNotificationChannel.push,
      BuyerNotificationChannel.inApp,
    ],
    marketing => const [
      BuyerNotificationChannel.push,
      BuyerNotificationChannel.email,
    ],
    _ => BuyerNotificationChannel.values,
  };
}

class BuyerDeliveryPreference {
  const BuyerDeliveryPreference(this.enabled, this.channels);

  final bool enabled;
  final Set<BuyerNotificationChannel> channels;

  factory BuyerDeliveryPreference.fromJson(Map<String, dynamic> json) {
    final selected = (json['channels'] as List).cast<String>();
    return BuyerDeliveryPreference(
      json['enabled'] as bool,
      BuyerNotificationChannel.values
          .where((channel) => selected.contains(channel.key))
          .toSet(),
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'channels': channels.map((channel) => channel.key).toList(),
  };
}

class BuyerNotificationPreferences {
  const BuyerNotificationPreferences(this.categories, this.quietHours);

  final Map<BuyerNotificationCategory, BuyerDeliveryPreference> categories;
  final bool quietHours;

  factory BuyerNotificationPreferences.fromJson(Map<String, dynamic> json) =>
      BuyerNotificationPreferences({
        for (final category in BuyerNotificationCategory.values)
          category: BuyerDeliveryPreference.fromJson(
            json[category.name] as Map<String, dynamic>,
          ),
      }, json['quiet_hours'] as bool);

  Map<String, dynamic> toJson() => {
    for (final item in categories.entries) item.key.name: item.value.toJson(),
    'quiet_hours': quietHours,
  };
}

class BuyerNotificationSettingsData {
  const BuyerNotificationSettingsData(
    this.preferences,
    this.defaults, {
    this.marketingAllowed = false,
  });

  factory BuyerNotificationSettingsData.fromJson(Map<String, dynamic> json) =>
      BuyerNotificationSettingsData(
        BuyerNotificationPreferences.fromJson(
          json['preferences'] as Map<String, dynamic>,
        ),
        BuyerNotificationPreferences.fromJson(
          json['defaults'] as Map<String, dynamic>,
        ),
        marketingAllowed: json['marketing_allowed'] == true,
      );

  final BuyerNotificationPreferences preferences, defaults;
  final bool marketingAllowed;
}

/// BUY-34 stores delivery preferences. Delivery itself is handled separately.
class BuyerNotificationSettingsPage extends StatefulWidget {
  const BuyerNotificationSettingsPage({
    super.key,
    required this.load,
    required this.save,
  });

  final Future<BuyerNotificationSettingsData> Function() load;
  final Future<BuyerNotificationSettingsData> Function(
    BuyerNotificationPreferences,
  )
  save;

  @override
  State<BuyerNotificationSettingsPage> createState() =>
      _BuyerNotificationSettingsPageState();
}

class _BuyerNotificationSettingsPageState
    extends State<BuyerNotificationSettingsPage> {
  static const _blue = Color(0xff1d4ed8);
  static const _pale = Color(0xffeff4ff);
  late Future<BuyerNotificationSettingsData> _data = widget.load();
  BuyerNotificationPreferences? _edited;
  bool _saving = false;
  bool _saved = false;
  String? _error;

  void _edit(BuyerNotificationPreferences next) => setState(() {
    _edited = next;
    _saved = false;
    _error = null;
  });

  Future<void> _save(BuyerNotificationPreferences preferences) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
      _saved = false;
    });
    try {
      final result = await widget.save(preferences);
      if (!mounted) return;
      setState(() {
        _edited = result.preferences;
        _saving = false;
        _saved = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'บันทึกการตั้งค่าไม่สำเร็จ กรุณาลองอีกครั้ง';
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
        toolbarHeight: 64,
        leading: const Center(child: BuyerBackButton()),
        titleSpacing: 4,
        title: const Text('การแจ้งเตือน', style: BuyerDesign.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xff006591),
              child: buyerIcon('person', Colors.white, 18),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: FutureBuilder<BuyerNotificationSettingsData>(
            future: _data,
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
                      const Text('โหลดการตั้งค่าการแจ้งเตือนไม่สำเร็จ'),
                      TextButton(
                        onPressed: () {
                          final retry = widget.load();
                          setState(() {
                            _data = retry;
                          });
                        },
                        child: const Text('ลองอีกครั้ง'),
                      ),
                    ],
                  ),
                );
              }
              return _settings(data, _edited ?? data.preferences);
            },
          ),
        ),
      ),
    ),
  );

  Widget _settings(
    BuyerNotificationSettingsData data,
    BuyerNotificationPreferences prefs,
  ) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    children: [
      const Text('การตั้งค่าการแจ้งเตือน', style: BuyerDesign.title),
      const Text(
        'บันทึกค่ารายบัญชี · ระบบส่งแจ้งเตือนตามค่ายังไม่เปิดใช้',
        style: BuyerDesign.caption,
      ),
      const SizedBox(height: 16),
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('การแจ้งเตือนที่จำเป็น', style: BuyerDesign.title),
            const SizedBox(height: 8),
            _mandatory(
              'สถานะคำสั่งซื้อและการส่งมอบไอเทม',
              'การชำระเงิน การส่งมอบ และปัญหาของออเดอร์',
            ),
            const SizedBox(height: 12),
            _mandatory(
              'ความปลอดภัยของบัญชีและการเข้าสู่ระบบ',
              'กิจกรรมที่สำคัญต่อความปลอดภัยของบัญชี',
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const Text('การแจ้งเตือนแนะนำและกิจกรรม', style: BuyerDesign.title),
      const Text(
        'เลือกหมวดและช่องทางที่ต้องการรับ',
        style: BuyerDesign.caption,
      ),
      for (final category in BuyerNotificationCategory.values) ...[
        const SizedBox(height: 12),
        _categoryCard(
          prefs,
          category,
          allowed:
              category != BuyerNotificationCategory.marketing ||
              data.marketingAllowed,
        ),
      ],
      const SizedBox(height: 16),
      _card(
        Column(
          children: [
            _switchRow(
              'โหมดช่วงเวลาห้ามรบกวน',
              'ยกเว้นการแจ้งเตือนด้านความปลอดภัยระดับวิกฤต',
              prefs.quietHours,
              (value) =>
                  _edit(BuyerNotificationPreferences(prefs.categories, value)),
              icon: 'notification_moon',
            ),
            const SizedBox(height: 12),
            const Text(
              'ช่วงเวลาพักผ่อนประจำวัน 22:00 น. – 08:00 น.',
              style: BuyerDesign.caption,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _saving ? null : () => _edit(data.defaults),
          style: TextButton.styleFrom(foregroundColor: _blue),
          child: const Text('คืนค่าตามมาตรฐานแนะนำ'),
        ),
      ),
      FilledButton.icon(
        onPressed: _saving ? null : () => _save(prefs),
        style: BuyerDesign.primaryAction(height: 52).copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? BuyerDesign.border
                : _blue,
          ),
        ),
        icon: buyerIcon(
          'notification_save',
          _saving ? BuyerDesign.muted : Colors.white,
          20,
        ),
        label: Text(_saving ? 'กำลังบันทึก' : 'บันทึกการตั้งค่าการแจ้งเตือน'),
      ),
      if (_saved || _error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _error ?? 'บันทึกการตั้งค่าเรียบร้อยแล้ว',
              style: BuyerDesign.caption.copyWith(
                color: _error == null
                    ? const Color(0xff006c49)
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        ),
    ],
  );

  Widget _categoryCard(
    BuyerNotificationPreferences prefs,
    BuyerNotificationCategory category, {
    required bool allowed,
  }) {
    final setting = prefs.categories[category]!;
    void update(BuyerDeliveryPreference next) => _edit(
      BuyerNotificationPreferences({
        ...prefs.categories,
        category: next,
      }, prefs.quietHours),
    );
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switchRow(
            category.label,
            allowed
                ? category.detail
                : 'เปิดสิทธิ์การตลาดในหน้าความเป็นส่วนตัวก่อน',
            allowed && setting.enabled,
            !allowed
                ? null
                : (enabled) => update(
                    BuyerDeliveryPreference(enabled, setting.channels),
                  ),
          ),
          const SizedBox(height: 8),
          const Text('รับผ่าน:', style: BuyerDesign.caption),
          Wrap(
            spacing: 6,
            children: [
              for (final channel in category.channels)
                FilterChip(
                  label: Text(channel.label),
                  selected: setting.channels.contains(channel),
                  selectedColor: const Color(0xffdce1ff),
                  backgroundColor: _pale,
                  disabledColor: _pale,
                  shape: const StadiumBorder(),
                  side: BorderSide.none,
                  labelStyle: BuyerDesign.caption,
                  onSelected: _saving || !allowed || !setting.enabled
                      ? null
                      : (selected) {
                          final next = {...setting.channels};
                          if (selected) {
                            next.add(channel);
                          } else {
                            next.remove(channel);
                          }
                          update(BuyerDeliveryPreference(true, next));
                        },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _switchRow(
    String title,
    String detail,
    bool value,
    ValueChanged<bool>? onChanged, {
    String? icon,
  }) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          buyerIcon(icon, _blue, 18),
          const SizedBox(width: 8),
        ],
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
        const SizedBox(width: 8),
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
  );

  Widget _mandatory(String title, String detail) => DecoratedBox(
    decoration: const BoxDecoration(
      color: _pale,
      borderRadius: BuyerDesign.buttonRadius,
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: BuyerDesign.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(detail, style: BuyerDesign.caption),
                const Text('จำเป็นต้องเปิด', style: BuyerDesign.caption),
              ],
            ),
          ),
          const SizedBox(width: 8),
          buyerIcon('notification_lock', BuyerDesign.muted, 16),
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
