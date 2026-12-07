import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Shared Buyer controls from FINAL-00 and the approved F05 Stitch frame.
abstract final class BuyerDesign {
  static const primary = Color(0xff1856f3);
  static const ink = Color(0xff111827);
  static const muted = Color(0xff64748b);
  static const border = Color(0xffe2e8f0);
  static const tint = Color(0x1a1856f3);
  static const inputSurface = Color(0xfff8fafc);
  static const feedNavigation = Color(0xff10141e);
  static const feedDivider = Color(0xff293345);
  static const feedIcon = Color(0xffaab7cc);
  static const feedSelectedIcon = Color(0xff82b2ff);
  static const space = 8.0;
  static const cardRadius = BorderRadius.all(Radius.circular(20));
  static const buttonRadius = BorderRadius.all(Radius.circular(16));
  static const buttonShape = RoundedRectangleBorder(borderRadius: buttonRadius);

  static const title = TextStyle(
    color: ink,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
  );
  static const body = TextStyle(color: ink, fontSize: 14, height: 20 / 14);
  static const caption = TextStyle(color: muted, fontSize: 12, height: 16 / 12);

  static ButtonStyle secondary({double height = 48}) => TextButton.styleFrom(
    foregroundColor: primary,
    backgroundColor: tint,
    minimumSize: Size(0, height),
    shape: buttonShape,
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  static ButtonStyle primaryAction({double height = 48}) =>
      FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: border,
        disabledForegroundColor: muted,
        minimumSize: Size(0, height),
        shape: buttonShape,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
}

Widget buyerIcon(String name, Color color, double size) => SvgPicture.asset(
  'assets/$name.svg',
  width: size,
  height: size,
  excludeFromSemantics: true,
  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
);

Widget buyerBackIcon({Color color = BuyerDesign.ink, double size = 24}) =>
    buyerIcon('history_back', color, size);

class BuyerBackButton extends StatelessWidget {
  const BuyerBackButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'ย้อนกลับ',
    icon: buyerBackIcon(),
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    style: IconButton.styleFrom(
      shape: const CircleBorder(),
      hoverColor: const Color(0xffececec),
    ),
    onPressed: () => Navigator.maybePop(context),
  );
}

class BuyerOrderNavigation extends StatelessWidget {
  const BuyerOrderNavigation({
    super.key,
    this.openOrders,
    this.activeAccount = false,
    this.openStore,
    this.openHome,
    this.openFeed,
    this.openAccount,
    this.activeTab,
    this.dark = false,
  });

  final VoidCallback? openOrders;
  final bool activeAccount;
  final VoidCallback? openStore, openHome, openFeed;
  final VoidCallback? openAccount;
  final String? activeTab;
  final bool dark;

  bool _active(String tab) =>
      (activeTab ?? (activeAccount ? 'account' : 'orders')) == tab;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Material(
      color: dark ? BuyerDesign.feedNavigation : Colors.white,
      child: SizedBox(
        height: 72,
        child: Row(
          children: [
            _tab(
              'home',
              'หน้าหลัก',
              selected: _active('home'),
              onTap: openHome,
            ),
            _tab('feed', 'ฟีด', selected: _active('feed'), onTap: openFeed),
            _tab(
              'store',
              'ร้านค้า',
              selected: _active('store'),
              onTap: openStore,
            ),
            _tab(
              'orders',
              'ออเดอร์',
              selected: _active('orders'),
              onTap: openOrders,
            ),
            _tab(
              'account',
              'บัญชี',
              selected: _active('account'),
              onTap: openAccount,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tab(
    String name,
    String label, {
    bool selected = false,
    VoidCallback? onTap,
  }) {
    final color = dark
        ? (selected ? BuyerDesign.feedSelectedIcon : BuyerDesign.feedIcon)
        : (selected ? BuyerDesign.primary : BuyerDesign.muted);
    return Expanded(
      child: Semantics(
        selected: selected,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              buyerIcon('nav_$name', color, 24),
              const SizedBox(height: 4),
              Text(label, style: BuyerDesign.caption.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
