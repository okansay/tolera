import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_top_bar.dart';

/// Used by Symptoms / Trends / More tabs in Phase 1. Real screens land in
/// Phase 2 (`symptoms`, `trends`) and Phase 3 (`more`).
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title, this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          AppTopBar(title: title),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Yakında',
                      style: AppTextStyles.headline.copyWith(color: AppColors.ink3),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      body ?? 'Bu ekran sonraki fazlarda etkinleşecek.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.small,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
