import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../common/app_card.dart';

class QuickAction extends StatelessWidget {
  const QuickAction({
    super.key,
    required this.iconBuilder,
    required this.label,
    required this.sub,
    required this.color,
    this.highlight = false,
    this.onTap,
  });

  final Widget Function(double, Color) iconBuilder;
  final String label;
  final String sub;
  final Color color;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = highlight ? Colors.white : AppColors.ink;
    final tileBg = highlight ? Colors.white.withValues(alpha: 0.2) : color.withValues(alpha: 0.19);
    final tileColor = highlight ? Colors.white : color;
    return AppCard(
      padding: 14,
      radius: 18,
      background: highlight ? AppColors.brand : null,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tileBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: iconBuilder(22, tileColor),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: highlight ? Colors.white.withValues(alpha: 0.8) : AppColors.ink3,
            ),
          ),
        ],
      ),
    );
  }
}
