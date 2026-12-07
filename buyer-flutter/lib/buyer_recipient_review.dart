import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'buyer_design.dart';

bool isBuyerZoneField(String field) =>
    RegExp('zone|server', caseSensitive: false).hasMatch(field);

String buyerRecipientLabel(String field) => isBuyerZoneField(field)
    ? 'โซนเซิร์ฟเวอร์ (Zone ID)'
    : 'หมายเลขผู้เล่น (User ID)';

bool isBuyerRecipientValue(String value) =>
    RegExp(r'^\d{1,32}$').hasMatch(value);

final buyerRecipientFormatters = [
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(32),
];

/// BUY-24 / P6-02. Edits format errors without sending an order.
class BuyerRecipientReviewPage extends StatefulWidget {
  const BuyerRecipientReviewPage({
    super.key,
    required this.game,
    required this.initialValues,
    required this.invalidFields,
  });

  final String game;
  final Map<String, String> initialValues;
  final Set<String> invalidFields;

  @override
  State<BuyerRecipientReviewPage> createState() =>
      _BuyerRecipientReviewPageState();
}

class _BuyerRecipientReviewPageState extends State<BuyerRecipientReviewPage> {
  static const _surface = Color(0xfff5f6fa);
  static const _amber = Color(0xfffff8e7);
  static const _blue = Color(0xff1856f3);
  final _form = GlobalKey<FormState>();
  var _tried = false;
  late final _fields = widget.initialValues.map(
    (field, value) => MapEntry(field, TextEditingController(text: value)),
  );

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _apply() {
    setState(() => _tried = true);
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      _fields.map((field, controller) => MapEntry(field, controller.text)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _surface,
    appBar: AppBar(
      backgroundColor: _surface,
      surfaceTintColor: Colors.transparent,
      leading: const Center(child: BuyerBackButton()),
      centerTitle: true,
      title: const Text('ตรวจข้อมูลผู้รับ', style: BuyerDesign.title),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Form(
            key: _form,
            autovalidateMode: _tried
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'ข้อมูลผู้รับไม่ผ่านการตรวจ',
                  style: BuyerDesign.title,
                ),
                const SizedBox(height: 6),
                const Text(
                  'ตรวจหมายเลขกับหน้าโปรไฟล์เกม แล้วแก้ช่องที่ระบบระบุ',
                  style: BuyerDesign.body,
                ),
                const SizedBox(height: 16),
                _card([
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _amber,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        buyerIcon('recipient_review_edit_note', _blue, 22),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'ตรวจข้อมูลที่คุณระบุไว้',
                            style: BuyerDesign.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(widget.game, style: BuyerDesign.title),
                  const SizedBox(height: 8),
                  for (final entry in widget.initialValues.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            buyerRecipientLabel(entry.key),
                            style: BuyerDesign.caption,
                          ),
                          Text(
                            entry.value.isEmpty ? 'ยังไม่ได้กรอก' : entry.value,
                            style: BuyerDesign.body,
                          ),
                        ],
                      ),
                    ),
                ]),
                const SizedBox(height: 16),
                _card([
                  const Text('แก้ไขข้อมูลผู้รับ', style: BuyerDesign.title),
                  for (final entry in _fields.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextFormField(
                        controller: entry.value,
                        keyboardType: TextInputType.number,
                        inputFormatters: buyerRecipientFormatters,
                        decoration: InputDecoration(
                          labelText: buyerRecipientLabel(entry.key),
                          helperText: widget.invalidFields.contains(entry.key)
                              ? 'ช่องนี้ต้องตรวจสอบ'
                              : null,
                          border: const OutlineInputBorder(
                            borderRadius: BuyerDesign.buttonRadius,
                          ),
                        ),
                        validator: (value) {
                          final input = value ?? '';
                          if (!isBuyerRecipientValue(input)) {
                            return 'กรอกตัวเลข 1–32 หลัก';
                          }
                          if (widget.invalidFields.contains(entry.key) &&
                              input == widget.initialValues[entry.key]) {
                            return 'กรุณาแก้ข้อมูลช่องนี้ก่อนดำเนินการต่อ';
                          }
                          return null;
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      buyerIcon('recipient_review_info', _blue, 18),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'ดูหมายเลขผู้เล่นจากโปรไฟล์ในเกม หากแพ็กนี้ต้องการ Zone ID ให้ใช้เลขเซิร์ฟเวอร์ที่เกมระบุ',
                          style: BuyerDesign.caption,
                        ),
                      ),
                    ],
                  ),
                ]),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _apply,
                  style: BuyerDesign.primaryAction(),
                  child: const Text('ตรวจสอบข้อมูลอีกครั้ง'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _card(List<Widget> children) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BuyerDesign.cardRadius,
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
