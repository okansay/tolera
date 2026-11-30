import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Plus Jakarta Sans — warm + supportive feel from the handoff.
class AppTextStyles {
  AppTextStyles._();
  static const _font = 'PlusJakartaSans';

  static const headline = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w800,
    fontSize: 28,
    letterSpacing: -0.8,
    height: 1.15,
    color: AppColors.ink,
  );

  static const title = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w800,
    fontSize: 22,
    letterSpacing: -0.5,
    height: 1.3,
    color: AppColors.ink,
  );

  static const subtitle = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w800,
    fontSize: 18,
    letterSpacing: -0.4,
    color: AppColors.ink,
  );

  static const body = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w500,
    fontSize: 15,
    height: 1.45,
    color: AppColors.ink,
  );

  static const bodyBold = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w700,
    fontSize: 15,
    color: AppColors.ink,
  );

  static const small = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w600,
    fontSize: 13,
    color: AppColors.ink2,
  );

  static const caption = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w600,
    fontSize: 12,
    color: AppColors.ink3,
  );

  static const sectionLabel = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    letterSpacing: 0.6,
    color: AppColors.ink2,
  );

  static const buttonLg = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w700,
    fontSize: 16,
    letterSpacing: -0.2,
  );

  static const button = TextStyle(
    fontFamily: _font,
    fontWeight: FontWeight.w700,
    fontSize: 15,
    letterSpacing: -0.2,
  );
}
