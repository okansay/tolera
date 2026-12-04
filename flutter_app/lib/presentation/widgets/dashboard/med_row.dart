import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../common/app_button.dart';
import '../common/app_card.dart';
import '../common/app_icons.dart';
import '../common/app_pill.dart';

class MedRow extends StatelessWidget {
  const MedRow({
    super.key,
    required this.name,
    required this.dose,
    required this.time,
    required this.isTaken,
    this.takenAt,
    this.onTake,
  });

  final String name;
  final String dose;
  final String time;
  final bool isTaken;
  final String? takenAt;
  final VoidCallback? onTake;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: 14,
      radius: 16,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isTaken ? AppColors.greenSoft : AppColors.brandSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: AppIcons.pill(24, isTaken ? AppColors.green : AppColors.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name, style: AppTextStyles.bodyBold),
                Text(dose, style: AppTextStyles.caption),
              ],
            ),
          ),
          if (isTaken)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppPill(
                  text: 'Alındı',
                  background: AppColors.greenSoft,
                  color: AppColors.green,
                  size: PillSize.sm,
                  leading: AppIcons.check(12, AppColors.green),
                ),
                if (takenAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(takenAt!, style: AppTextStyles.caption.copyWith(fontSize: 12.5)),
                  ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: AppTextStyles.bodyBold),
                const SizedBox(height: 4),
                AppButton(
                  label: 'Aldım',
                  size: AppButtonSize.sm,
                  onPressed: onTake,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
