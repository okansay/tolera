import 'package:flutter/material.dart';

/// Design tokens — mirrored from `design-handoff/project/src/theme.jsx` `T` object.
/// Warm, supportive palette: soft pastels, rounded corners, filled icons.
class AppColors {
  AppColors._();

  // Brand
  static const brand = Color(0xFF0F766E);
  static const brandSoft = Color(0xFFDDF4F1);
  static const brandTint = Color(0xFFF0FAF8);

  // Zone colors (pastel)
  static const green = Color(0xFF4FB286);
  static const greenSoft = Color(0xFFE5F5EE);
  static const greenTint = Color(0xFFF1FAF5);
  static const yellow = Color(0xFFE8B86B);
  static const yellowSoft = Color(0xFFFCF1DD);
  static const yellowTint = Color(0xFFFDF8EE);
  static const red = Color(0xFFE07A6F);
  static const redSoft = Color(0xFFFBE5E1);
  static const redTint = Color(0xFFFDF1EE);
  /// Metin için koyu kırmızı (beyaz zeminde ≥4.5:1 kontrast).
  static const danger = Color(0xFFB3382D);

  // Neutrals (warm grey)
  static const ink = Color(0xFF1F2433);
  static const ink2 = Color(0xFF454B5E);
  static const ink3 = Color(0xFF5B6070);
  static const ink4 = Color(0xFF80869A);
  static const line = Color(0xFFEAEAEF);
  static const lineSoft = Color(0xFFF2F2F5);
  static const bg = Color(0xFFFAF8F5);
  static const bgAlt = Color(0xFFF4F1EC);
  static const card = Color(0xFFFFFFFF);

  // Accents
  static const lavender = Color(0xFFB8B4F0);
  static const peach = Color(0xFFF4C9B5);
  static const mint = Color(0xFFB5E0CC);
  static const rose = Color(0xFFF0B8C4);
  static const sky = Color(0xFFB5D4F0);

  // Dark mode (Phase 3)
  static const inkDark = Color(0xFFF1F2F7);
  static const ink2Dark = Color(0xFFC5C8D6);
  static const ink3Dark = Color(0xFFA9ADBE);
  static const lineDark = Color(0xFF363A4A);
  static const lineSoftDark = Color(0xFF2C3040);
  static const bgDark = Color(0xFF16181F);
  static const bgAltDark = Color(0xFF1F2230);
  static const cardDark = Color(0xFF262936);
}
