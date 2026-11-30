import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Mirrors handoff `Card` — soft white surface, layered shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = 16,
    this.radius = 20,
    this.background,
    this.onTap,
  });

  final Widget child;
  final double padding;
  final double radius;
  final Color? background;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: background ?? AppColors.card,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0x0A141928), blurRadius: 2, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x0A141928), blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      padding: EdgeInsets.all(padding),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: card,
      ),
    );
  }
}
