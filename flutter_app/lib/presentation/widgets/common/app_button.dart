import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

enum AppButtonVariant { primary, ghost, danger, neutral }
enum AppButtonSize { sm, md, lg }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.full = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool full;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final padding = switch (size) {
      AppButtonSize.sm => const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      AppButtonSize.md => const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      AppButtonSize.lg => const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
    };
    final radius = switch (size) {
      AppButtonSize.sm => 12.0,
      AppButtonSize.md => 14.0,
      AppButtonSize.lg => 16.0,
    };
    final fontSize = switch (size) {
      AppButtonSize.sm => 14.0,
      AppButtonSize.md => 15.0,
      AppButtonSize.lg => 16.0,
    };

    final (bg, fg, border) = switch (variant) {
      AppButtonVariant.primary => (AppColors.brand, Colors.white, null),
      AppButtonVariant.danger => (AppColors.red, Colors.white, null),
      AppButtonVariant.ghost => (Colors.transparent, AppColors.ink, AppColors.line),
      AppButtonVariant.neutral => (AppColors.bgAlt, AppColors.ink, null),
    };

    final enabled = onPressed != null;
    final shadow = enabled && variant == AppButtonVariant.primary
        ? const [BoxShadow(color: Color(0x400F766E), blurRadius: 14, offset: Offset(0, 4))]
        : <BoxShadow>[];

    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.button.copyWith(color: fg, fontSize: fontSize),
          ),
        ),
      ],
    );

    // Pasif buton soluk görünsün — eskiden etkin butonla aynı görünüyordu
    // (ör. KVKK onayı işaretlenmeden "Hesabı Oluştur").
    final button = Material(
      color: bg,
      borderRadius: BorderRadius.circular(radius),
      child: Ink(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          border: border != null ? Border.all(color: border, width: 1.5) : null,
          boxShadow: shadow,
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return enabled ? button : Opacity(opacity: 0.45, child: button);
  }
}
