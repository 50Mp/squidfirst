import 'package:flutter/material.dart';

import 'buyer_design.dart';

class BuyerProfile {
  const BuyerProfile({
    required this.displayName,
    required this.handle,
    required this.bio,
    required this.gameTags,
  });

  factory BuyerProfile.fromJson(Map<String, dynamic> json) => BuyerProfile(
    displayName: json['display_name'] as String,
    handle: json['handle'] as String,
    bio: json['bio'] as String,
    gameTags: List<String>.unmodifiable(
      (json['game_tags'] as List).cast<String>(),
    ),
  );

  final String displayName, handle, bio;
  final List<String> gameTags;

  Map<String, dynamic> toJson() => {
    'display_name': displayName,
    'handle': handle,
    'bio': bio,
    'game_tags': gameTags,
  };
}

class BuyerProfileHandleTaken implements Exception {
  const BuyerProfileHandleTaken();
}

/// The edit-profile sheet in BUY-05 saves the fields shown in its public preview.
class BuyerProfileEditor extends StatefulWidget {
  const BuyerProfileEditor({
    super.key,
    required this.profile,
    required this.save,
  });

  final BuyerProfile? profile;
  final Future<void> Function(BuyerProfile) save;

  @override
  State<BuyerProfileEditor> createState() => _BuyerProfileEditorState();
}

class _BuyerProfileEditorState extends State<BuyerProfileEditor> {
  static const _radius = BorderRadius.all(Radius.circular(12));
  static const _buttonShape = RoundedRectangleBorder(borderRadius: _radius);
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile?.displayName);
  late final _handle = TextEditingController(text: widget.profile?.handle);
  late final _bio = TextEditingController(text: widget.profile?.bio);
  late final _tags = TextEditingController(
    text: widget.profile?.gameTags.join(', '),
  );
  bool _busy = false;
  String? _error;

  List<String> get _gameTags => _tags.text
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _bio.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.save(
        BuyerProfile(
          displayName: _name.text.trim(),
          handle: _handle.text.trim(),
          bio: _bio.text.trim(),
          gameTags: _gameTags,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is BuyerProfileHandleTaken
            ? 'ชื่อผู้ใช้ (Handle) นี้ถูกใช้แล้ว'
            : 'บันทึกข้อมูลไม่สำเร็จ กรุณาลองอีกครั้ง';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'แก้ไขโปรไฟล์',
                        style: BuyerDesign.title.copyWith(fontSize: 16),
                      ),
                    ),
                    IconButton(
                      tooltip: 'ปิดหน้าแก้ไขโปรไฟล์',
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: buyerIcon('close', BuyerDesign.muted, 16),
                    ),
                  ],
                ),
                const Text(
                  'ข้อมูลนี้ใช้ดูตัวอย่างโปรไฟล์ของคุณ',
                  style: BuyerDesign.caption,
                ),
                const SizedBox(height: 16),
                _field(
                  _name,
                  'ชื่อโปรไฟล์',
                  limit: 40,
                  validate: (value) => (value ?? '').trim().isEmpty
                      ? 'กรุณาระบุชื่อโปรไฟล์'
                      : null,
                ),
                _field(
                  _handle,
                  'ชื่อผู้ใช้ (Handle)',
                  limit: 31,
                  validate: (value) =>
                      !RegExp(r'^@?[a-zA-Z0-9_]{3,30}$')
                          .hasMatch((value ?? '').trim())
                      ? 'ใช้ a–z, 0–9 หรือ _ จำนวน 3–30 ตัว'
                      : null,
                ),
                _field(_bio, 'คำอธิบายตัวตน (Bio)', limit: 160, lines: 2),
                _field(
                  _tags,
                  'แท็กเกมที่ชื่นชอบ',
                  hint: 'คั่นแต่ละแท็กด้วยจุลภาค',
                  limit: 130,
                  validate: (_) {
                    if (_gameTags.length > 5 ||
                        _gameTags.any((tag) => tag.length > 24)) {
                      return 'ใช้ได้สูงสุด 5 แท็ก แท็กละไม่เกิน 24 ตัวอักษร';
                    }
                    return null;
                  },
                ),
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: _buttonShape,
                          foregroundColor: BuyerDesign.ink,
                          side: const BorderSide(color: BuyerDesign.border),
                        ),
                        child: const Text('ยกเลิก'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : _save,
                        style: BuyerDesign.primaryAction(height: 44).copyWith(
                          shape: const WidgetStatePropertyAll(_buttonShape),
                        ),
                        child: Text(_busy ? 'กำลังบันทึก' : 'บันทึกข้อมูล'),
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

  Widget _field(
    TextEditingController controller,
    String label, {
    required int limit,
    int lines = 1,
    String? hint,
    FormFieldValidator<String>? validate,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      maxLines: lines,
      maxLength: limit,
      validator: validate,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        border: const OutlineInputBorder(borderRadius: _radius),
        enabledBorder: const OutlineInputBorder(
          borderRadius: _radius,
          borderSide: BorderSide(color: BuyerDesign.border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: _radius,
          borderSide: BorderSide(color: BuyerDesign.primary),
        ),
      ),
    ),
  );
}
