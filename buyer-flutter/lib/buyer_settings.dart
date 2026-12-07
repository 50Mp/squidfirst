import 'package:flutter/material.dart';

import 'buyer_design.dart';

typedef _Setting = (
  String title,
  String subtitle,
  String icon,
  VoidCallback? open,
);

/// BUY-33. Actions without a Buyer service remain unavailable.
class BuyerSettingsPage extends StatefulWidget {
  const BuyerSettingsPage({
    super.key,
    required this.username,
    this.signOut,
    this.openNotifications,
    this.openPrivacy,
    this.openDisplaySettings,
    this.openHelp,
  });

  final String username;
  final Future<void> Function()? signOut;
  final void Function(BuildContext)? openNotifications,
      openPrivacy,
      openDisplaySettings,
      openHelp;

  @override
  State<BuyerSettingsPage> createState() => _BuyerSettingsPageState();
}

class _BuyerSettingsPageState extends State<BuyerSettingsPage> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    final signOut = widget.signOut;
    if (signOut == null || _signingOut) return;
    setState(() => _signingOut = true);
    try {
      await signOut();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ออกจากระบบไม่สำเร็จ กรุณาลองอีกครั้ง')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_signingOut,
    child: Scaffold(
      backgroundColor: const Color(0xfff5f6f8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: const Center(child: BuyerBackButton()),
        centerTitle: true,
        title: const Text('ตั้งค่า', style: BuyerDesign.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: IconButton(
              tooltip: 'โปรไฟล์ย่อ',
              onPressed: _signingOut ? null : () => Navigator.maybePop(context),
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: BuyerDesign.tint,
                child: buyerIcon(
                  'notification_profile',
                  BuyerDesign.primary,
                  20,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              _panel([
                ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: BuyerDesign.tint,
                    child: buyerIcon(
                      'notification_profile',
                      BuyerDesign.primary,
                      24,
                    ),
                  ),
                  title: Text(
                    widget.username,
                    style: BuyerDesign.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'บัญชีของฉัน',
                    style: BuyerDesign.caption,
                  ),
                ),
              ]),
              _group('บัญชีและการเชื่อมต่อ', const [
                (
                  'บัญชีและความปลอดภัย',
                  'รหัสผ่านและการยืนยันตัวตน',
                  'settings_security',
                  null,
                ),
                (
                  'เกมที่เชื่อมต่อ',
                  'จัดการการผูกข้อมูลเซิร์ฟเวอร์',
                  'settings_games',
                  null,
                ),
              ]),
              _group('การตั้งค่าและการแจ้งเตือน', [
                (
                  'การแจ้งเตือน',
                  'เลือกหมวดและช่องทางการแจ้งเตือน',
                  'settings_bell',
                  _action(widget.openNotifications),
                ),
                (
                  'ภาษาและสกุลเงิน',
                  'ภูมิภาคการชำระเงิน',
                  'settings_language',
                  null,
                ),
                (
                  'ความเป็นส่วนตัว',
                  'การแสดงผล UID และผู้ชมเนื้อหา',
                  'settings_privacy',
                  _action(widget.openPrivacy),
                ),
                (
                  'การแสดงผลและการเข้าถึง',
                  'ขนาดอักษรและลดการเคลื่อนไหว',
                  'settings_display',
                  _action(widget.openDisplaySettings),
                ),
              ]),
              _group('ศูนย์ช่วยเหลือและกฎหมาย', [
                (
                  'การช่วยเหลือ',
                  'ติดต่อร้านผ่านแชท',
                  'settings_help',
                  _action(widget.openHelp),
                ),
                (
                  'ข้อกำหนดและนโยบาย',
                  'เงื่อนไขการให้บริการและนโยบายความเป็นส่วนตัว',
                  'settings_policy',
                  null,
                ),
              ]),
              if (widget.signOut != null) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _signingOut ? null : _signOut,
                  icon: buyerIcon(
                    'settings_logout',
                    const Color(0xffef4444),
                    20,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xffef4444),
                    backgroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: BuyerDesign.buttonShape,
                    side: const BorderSide(color: Color(0xfffee2e2)),
                  ),
                  label: Text(_signingOut ? 'กำลังออกจากระบบ' : 'ออกจากระบบ'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  VoidCallback? _action(void Function(BuildContext)? open) =>
      open == null || _signingOut ? null : () => open(context);

  Widget _group(String heading, List<_Setting> settings) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: Text(
            heading,
            style: BuyerDesign.caption.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        _panel([
          for (final (index, (title, subtitle, icon, open))
              in settings.indexed) ...[
            if (index > 0)
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: BuyerDesign.border,
              ),
            ListTile(
              enabled: open != null,
              onTap: open,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xffeff6ff),
                  borderRadius: BuyerDesign.buttonRadius,
                ),
                child: buyerIcon(icon, BuyerDesign.primary, 20),
              ),
              title: Text(
                title,
                style: BuyerDesign.body.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                open == null ? 'ยังไม่เปิดใช้ · $subtitle' : subtitle,
                style: BuyerDesign.caption,
              ),
              trailing: open == null
                  ? null
                  : buyerIcon('account_chevron', BuyerDesign.muted, 20),
            ),
          ],
        ]),
      ],
    ),
  );

  Widget _panel(List<Widget> children) => Material(
    color: Colors.white,
    borderRadius: BuyerDesign.cardRadius,
    clipBehavior: Clip.antiAlias,
    elevation: 1,
    shadowColor: const Color(0x10000000),
    child: Column(children: children),
  );
}
