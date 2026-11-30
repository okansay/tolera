import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'brand_mark.dart';
import '../../../core/theme/app_text_styles.dart';

/// Top app bar with optional back button and trailing widget.
/// Always shows a tiny "NefesAl" badge on the right of the title row when
/// `showBranding` is true (default) — gives every screen consistent identity.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.showBranding = true,
  });

  final String? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool showBranding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          if (onBack != null) ...[
            GestureDetector(
              onTap: onBack,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (title != null)
                      Flexible(child: Text(title!, style: AppTextStyles.subtitle)),
                    if (showBranding && trailing == null) ...[
                      const SizedBox(width: 8),
                      const _NefestalBadge(),
                    ],
                  ],
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: AppTextStyles.small),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Small "NefesAl" pill — appears next to page titles to give the brand
/// presence on every screen without taking up real estate.
class _NefestalBadge extends StatelessWidget {
  const _NefestalBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F6F7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandMark.bare(size: 14),
          SizedBox(width: 3),
          BrandWordmark(size: 10.5),
        ],
      ),
    );
  }
}
