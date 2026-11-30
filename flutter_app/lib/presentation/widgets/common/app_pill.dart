import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

enum PillSize { sm, md }

class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    required this.text,
    this.background = AppColors.brandSoft,
    this.color = AppColors.brand,
    this.size = PillSize.md,
    this.leading,
  });

  final String text;
  final Color background;
  final Color color;
  final PillSize size;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final fs = size == PillSize.sm ? 12.0 : 13.0;
    final pad = size == PillSize.sm
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 6);

    return Container(
      padding: pad,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontFamily: 'PlusJakartaSans',
              fontSize: fs,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}
