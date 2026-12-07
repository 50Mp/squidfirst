import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'buyer_design.dart';

enum _Audience {
  public('ทุกคน'),
  friends('เพื่อน'),
  private('เฉพาะฉัน');

  const _Audience(this.label);
  final String label;
}

/// Local draft for the currently running preview. Images stay in the editor.
class BuyerPostDraft {
  String _caption = '';
  _Audience _audience = _Audience.private;

  void clear() {
    _caption = '';
    _audience = _Audience.private;
  }
}

class BuyerPostEditor extends StatefulWidget {
  const BuyerPostEditor({
    super.key,
    required this.draft,
    required this.allowFriends,
  });

  final BuyerPostDraft draft;
  final bool allowFriends;

  @override
  State<BuyerPostEditor> createState() => _BuyerPostEditorState();
}

class _BuyerPostEditorState extends State<BuyerPostEditor> {
  static const _maxImageBytes = 5 * 1024 * 1024;
  static const _surface = Color(0xfff8f9ff);
  static const _fieldSurface = Color(0xffeff4ff);
  static const _primary = Color(0xff006591);
  late final _caption = TextEditingController(text: widget.draft._caption);
  Uint8List? _image;
  bool _picking = false;

  bool _allowed(_Audience audience) =>
      audience == _Audience.private ||
      (widget.allowFriends && audience == _Audience.friends);

  @override
  void initState() {
    super.initState();
    if (!_allowed(widget.draft._audience)) {
      widget.draft._audience = _Audience.private;
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _picking = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (!mounted || files.isEmpty) return;
      final file = files.single;
      if (await file.xFile.length() > _maxImageBytes) {
        if (mounted) _message('รูปภาพต้องมีขนาดไม่เกิน 5 MB');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > _maxImageBytes) {
        _message('เปิดรูปภาพไม่ได้ กรุณาเลือกไฟล์ใหม่');
        return;
      }
      setState(() => _image = bytes);
    } catch (_) {
      if (mounted) _message('เปิดรูปภาพไม่ได้ กรุณาเลือกไฟล์ใหม่');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _preview() async {
    FocusScope.of(context).unfocus();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ตัวอย่างโพสต์'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ตัวอย่าง • ไม่เผยแพร่จริง',
                style: BuyerDesign.caption,
              ),
              if (_image case final image?) ...[
                const SizedBox(height: 12),
                _imagePreview(image),
              ],
              const SizedBox(height: 12),
              Text(_caption.text.trim(), style: BuyerDesign.body),
              const SizedBox(height: 8),
              Text(
                'การมองเห็นโพสต์ · ${widget.draft._audience.label}',
                style: BuyerDesign.caption,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('กลับไปเขียน'),
          ),
        ],
      ),
    );
  }

  Widget _imagePreview(Uint8List bytes) => ClipRRect(
    borderRadius: BuyerDesign.buttonRadius,
    child: Image.memory(
      bytes,
      width: double.infinity,
      height: 148,
      fit: BoxFit.contain,
      cacheWidth: 700,
      semanticLabel: 'รูปตัวอย่างโพสต์',
      errorBuilder: (_, _, _) =>
          const Text('แสดงรูปนี้ไม่ได้ กรุณาเลือกไฟล์ใหม่'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final canPreview = _caption.text.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'ปิดหน้าเขียนโพสต์',
          onPressed: () => Navigator.maybePop(context),
          icon: buyerIcon('close', BuyerDesign.ink, 24),
        ),
        titleSpacing: 0,
        centerTitle: true,
        title: Text(
          'เขียนโพสต์',
          style: BuyerDesign.title.copyWith(fontSize: 18),
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: _primary,
              backgroundColor: Colors.transparent,
            ),
            onPressed: () => _message(
              'เก็บข้อความและตัวเลือกไว้ระหว่างใช้งาน ต้องแนบรูปใหม่เมื่อเปิดร่างอีกครั้ง',
            ),
            icon: buyerIcon('post_draft', _primary, 20),
            label: const Text('ฉบับร่าง'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: _primary,
              child: buyerIcon('person', Colors.white, 18),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'ตัวอย่าง • ไม่เผยแพร่จริง',
                      style: BuyerDesign.caption,
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: _primary),
                    onPressed: canPreview ? _preview : null,
                    child: const Text('ดูตัวอย่าง'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_image case final image?) ...[
                      _imagePreview(image),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => setState(() => _image = null),
                          child: const Text('นำสื่อออก'),
                        ),
                      ),
                    ] else
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: _fieldSurface,
                          shape: BuyerDesign.buttonShape,
                          minimumSize: const Size(0, 148),
                          padding: const EdgeInsets.all(16),
                        ),
                        onPressed: _picking ? null : _pickImage,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: _primary.withValues(alpha: .1),
                              child: buyerIcon('post_upload', _primary, 20),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'เพิ่มรูปภาพไฮไลต์การเล่น',
                              style: BuyerDesign.body,
                              textAlign: TextAlign.center,
                            ),
                            const Text(
                              'เลือกไฟล์เพื่อดูตัวอย่างในเครื่อง',
                              style: BuyerDesign.caption,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _card(
                TextField(
                  controller: _caption,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 500,
                  onChanged: (caption) =>
                      setState(() => widget.draft._caption = caption),
                  decoration: const InputDecoration(
                    labelText: 'ข้อความโพสต์',
                    hintText: 'แบ่งปันเทคนิคการเล่น มุมมองกลยุทธ์ หรือผลงานแมตช์ของคุณ...',
                    filled: true,
                    fillColor: _fieldSurface,
                    border: OutlineInputBorder(
                      borderRadius: BuyerDesign.buttonRadius,
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('การมองเห็นโพสต์', style: BuyerDesign.body),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: _fieldSurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          for (final audience in _Audience.values)
                            Expanded(
                              child: ChoiceChip(
                                label: Text(audience.label),
                                selected: widget.draft._audience == audience,
                                showCheckmark: false,
                                labelStyle: BuyerDesign.caption.copyWith(
                                  color: widget.draft._audience == audience
                                      ? BuyerDesign.primary
                                      : BuyerDesign.muted,
                                ),
                                backgroundColor: Colors.transparent,
                                selectedColor: Colors.white,
                                side: BorderSide.none,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                onSelected: !_allowed(audience)
                                    ? null
                                    : (_) => setState(
                                        () => widget.draft._audience = audience,
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: canPreview ? _preview : null,
                style: BuyerDesign.primaryAction(),
                child: const Text('ตรวจโพสต์จำลอง'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BuyerDesign.cardRadius,
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}
