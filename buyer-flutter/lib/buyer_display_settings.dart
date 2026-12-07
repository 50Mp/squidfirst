import 'package:flutter/material.dart';

import 'buyer_design.dart';

class BuyerDisplayPreferences {
  const BuyerDisplayPreferences(this.textScale, this.reduceMotion);

  factory BuyerDisplayPreferences.fromJson(Map<String, dynamic> json) =>
      BuyerDisplayPreferences(
        json['text_scale'] as int,
        json['reduce_motion'] as bool,
      );

  static const standard = BuyerDisplayPreferences(100, false);
  static const scales = [85, 100, 115, 130, 150];
  final int textScale;
  final bool reduceMotion;

  BuyerDisplayPreferences copyWith({int? textScale, bool? reduceMotion}) =>
      BuyerDisplayPreferences(
        textScale ?? this.textScale,
        reduceMotion ?? this.reduceMotion,
      );

  Map<String, dynamic> toJson() => {
    'text_scale': textScale,
    'reduce_motion': reduceMotion,
  };

  TextScaler scaler(TextScaler inherited) {
    final system = inherited is _BuyerTextScaler ? inherited.system : inherited;
    return textScale == 100
        ? system
        : _BuyerTextScaler(system, textScale / 100);
  }

  MediaQueryData applyTo(MediaQueryData data) => data.copyWith(
    textScaler: scaler(data.textScaler),
    disableAnimations: data.disableAnimations || reduceMotion,
  );
}

class _BuyerTextScaler extends TextScaler {
  const _BuyerTextScaler(this.system, this.factor);

  final TextScaler system;
  final double factor;

  @override
  double scale(double fontSize) => system.scale(fontSize * factor);

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _BuyerTextScaler &&
      other.system == system &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(system, factor);
}

class BuyerInstantTransitions extends PageTransitionsBuilder {
  const BuyerInstantTransitions();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

class BuyerDisplaySettingsData {
  const BuyerDisplaySettingsData(this.preferences, this.defaults);

  factory BuyerDisplaySettingsData.fromJson(Map<String, dynamic> json) =>
      BuyerDisplaySettingsData(
        BuyerDisplayPreferences.fromJson(
          json['preferences'] as Map<String, dynamic>,
        ),
        BuyerDisplayPreferences.fromJson(
          json['defaults'] as Map<String, dynamic>,
        ),
      );

  final BuyerDisplayPreferences preferences, defaults;
}

/// BUY-36. Preview changes locally, then apply the saved settings to Buyer.
class BuyerDisplaySettingsPage extends StatefulWidget {
  const BuyerDisplaySettingsPage({
    super.key,
    required this.load,
    required this.save,
  });

  final Future<BuyerDisplaySettingsData> Function() load;
  final Future<BuyerDisplaySettingsData> Function(BuyerDisplayPreferences) save;

  @override
  State<BuyerDisplaySettingsPage> createState() =>
      _BuyerDisplaySettingsPageState();
}

class _BuyerDisplaySettingsPageState extends State<BuyerDisplaySettingsPage> {
  static const _labels = ['เล็ก', 'มาตรฐาน', 'ปานกลาง', 'ใหญ่', 'ใหญ่พิเศษ'];
  static const _surface = Color(0xfff8f9ff);
  static const _pale = Color(0xffeff4ff);
  static const _teal = Color(0xff006591);
  late Future<BuyerDisplaySettingsData> _data = widget.load();
  BuyerDisplayPreferences? _draft;
  bool _saving = false;
  String? _message;

  void _edit(BuyerDisplayPreferences value) => setState(() {
    _draft = value;
    _message = null;
  });

  Future<void> _save(BuyerDisplayPreferences prefs) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final result = await widget.save(_draft ?? prefs);
      if (!mounted) return;
      setState(() {
        _draft = result.preferences;
        _message = 'บันทึกการตั้งค่าเรียบร้อยแล้ว';
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'บันทึกการตั้งค่าไม่สำเร็จ กรุณาลองอีกครั้ง';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: const Center(child: BuyerBackButton()),
        toolbarHeight: MediaQuery.textScalerOf(context)
            .scale(56)
            .clamp(64.0, 128.0),
        titleSpacing: 4,
        title: const Text(
          'การแสดงผลและการเข้าถึง',
          style: BuyerDesign.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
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
          child: FutureBuilder<BuyerDisplaySettingsData>(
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
                      const Text('โหลดการตั้งค่าการแสดงผลไม่สำเร็จ'),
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
              return _body(data, _draft ?? data.preferences);
            },
          ),
        ),
      ),
    ),
  );

  Widget _body(BuyerDisplaySettingsData data, BuyerDisplayPreferences prefs) {
    final step = BuyerDisplayPreferences.scales.indexOf(prefs.textScale);
    final selected = '${_labels[step]} (${prefs.textScale}%)';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const Text('การช่วยการเข้าถึงและการแสดงผล', style: BuyerDesign.title),
        const Text(
          'ปรับขนาดตัวอักษรและการเคลื่อนไหวของแอป',
          style: BuyerDesign.caption,
        ),
        const SizedBox(height: 16),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading('display_text', 'ขนาดตัวอักษรระบบ'),
              const SizedBox(height: 6),
              Text(
                selected,
                style: BuyerDesign.body.copyWith(
                  color: BuyerDesign.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Slider(
                value: step.toDouble(),
                min: 0,
                max: 4,
                divisions: 4,
                label: selected,
                activeColor: BuyerDesign.primary,
                semanticFormatterCallback: (value) =>
                    '${_labels[value.round()]} ${BuyerDisplayPreferences.scales[value.round()]}%',
                onChanged: _saving
                    ? null
                    : (value) => _edit(
                        (_draft ?? prefs).copyWith(
                          textScale:
                              BuyerDisplayPreferences.scales[value.round()],
                        ),
                      ),
              ),
              Row(
                children: [
                  for (final label in _labels)
                    Expanded(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: BuyerDesign.caption,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: _pale,
                  borderRadius: BuyerDesign.buttonRadius,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        buyerIcon(
                          'display_preview',
                          const Color(0xff006c49),
                          16,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'กล่องทดสอบการแสดงผลจริง',
                            style: BuyerDesign.caption,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'ตัวอย่างเติม Mobile Legends สำเร็จ',
                      style: BuyerDesign.body,
                      textScaler: prefs.scaler(
                        MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading('display_controls', 'การควบคุมการมองเห็นและการสัมผัส'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('ลดการเคลื่อนไหว', style: BuyerDesign.body),
                subtitle: const Text(
                  'ลดแอนิเมชันระหว่างเปลี่ยนหน้า',
                  style: BuyerDesign.caption,
                ),
                value: prefs.reduceMotion,
                activeTrackColor: BuyerDesign.primary,
                onChanged: _saving
                    ? null
                    : (value) => _edit(
                        (_draft ?? prefs).copyWith(reduceMotion: value),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'ธีมทั้งแอป คอนทราสต์สูง และตัวเลือกการเข้าถึงอื่น ๆ ยังไม่เปิดใช้',
          style: BuyerDesign.caption,
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _saving ? null : () => _save(prefs),
          style: BuyerDesign.primaryAction(height: 52),
          child: Text(_saving ? 'กำลังบันทึก' : 'บันทึกการตั้งค่าการแสดงผล'),
        ),
        TextButton(
          onPressed: _saving ? null : () => _edit(data.defaults),
          style: TextButton.styleFrom(foregroundColor: BuyerDesign.primary),
          child: const Text('รีเซ็ตเป็นค่าเริ่มต้น'),
        ),
        if (_message case final message?)
          Semantics(
            liveRegion: true,
            child: Text(message, style: BuyerDesign.caption),
          ),
      ],
    );
  }

  Widget _heading(String icon, String text) => Row(
    children: [
      CircleAvatar(
        radius: 16,
        backgroundColor: _pale,
        child: buyerIcon(icon, BuyerDesign.primary, 16),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: BuyerDesign.body.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );

  Widget _card(Widget child) => Material(
    color: Colors.white,
    borderRadius: BuyerDesign.cardRadius,
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}
