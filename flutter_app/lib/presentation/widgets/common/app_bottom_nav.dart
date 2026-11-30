import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Bottom nav with full per-tab color identity.
///
/// Each tab owns a (color, soft-background) pair. The icon is always rendered
/// in its tab's color — never grey. Inactive tabs draw the outline variant of
/// the icon at slight transparency; the active tab draws the filled variant
/// at full opacity over a soft pill of its own color. This is what the user
/// has been asking for: visibly distinct, vibrant tabs that match the
/// dashboard quick-action palette.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.activeIndex, required this.onTap});

  final int activeIndex;
  final ValueChanged<int> onTap;

  static const List<_TabSpec> _tabs = [
    _TabSpec(
      label: 'Ana Sayfa',
      iconOutline: Icons.home_outlined,
      iconFilled: Icons.home_rounded,
      color: AppColors.brand,
      softColor: AppColors.brandSoft,
    ),
    _TabSpec(
      label: 'İlaçlar',
      iconOutline: Icons.medication_outlined,
      iconFilled: Icons.medication_rounded,
      color: AppColors.green,
      softColor: AppColors.greenSoft,
    ),
    _TabSpec(
      label: 'Semptom',
      iconOutline: Icons.favorite_border_rounded,
      iconFilled: Icons.favorite_rounded,
      color: AppColors.red,
      softColor: AppColors.redSoft,
    ),
    _TabSpec(
      label: 'Trend',
      iconOutline: Icons.show_chart_rounded,
      iconFilled: Icons.insights_rounded,
      color: AppColors.yellow,
      softColor: AppColors.yellowSoft,
    ),
    _TabSpec(
      label: 'Daha',
      iconOutline: Icons.grid_view_outlined,
      iconFilled: Icons.grid_view_rounded,
      color: Color(0xFF7A5AE0),
      softColor: Color(0xFFEFEAFE),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.lineSoft)),
      ),
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _Tab(
                spec: _tabs[i],
                active: i == activeIndex,
                onTap: () => onTap(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({
    required this.label,
    required this.iconOutline,
    required this.iconFilled,
    required this.color,
    required this.softColor,
  });
  final String label;
  final IconData iconOutline;
  final IconData iconFilled;
  final Color color;
  final Color softColor;
}

class _Tab extends StatelessWidget {
  const _Tab({required this.spec, required this.active, required this.onTap});

  final _TabSpec spec;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Even inactive tabs keep their identity color (just a touch dimmer) —
    // this is what stops them from looking grey/washed-out.
    final iconColor = active ? spec.color : spec.color.withValues(alpha: 0.55);
    final labelColor = active ? spec.color : spec.color.withValues(alpha: 0.65);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: active ? spec.softColor : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                active ? spec.iconFilled : spec.iconOutline,
                size: 26,
                color: iconColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              spec.label,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                color: labelColor,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
