import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/environment.dart';
import '../common/app_card.dart';
import '../common/app_icons.dart';
import '../common/app_pill.dart';

class EnvCard extends StatelessWidget {
  const EnvCard({super.key, required this.env, this.onTap});
  final EnvironmentSummary env;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final aqi = env.air?.aqi ?? 0;
    final (catColor, catLabel) = switch (env.air?.category) {
      'good' => (AppColors.green, 'İyi'),
      'moderate' => (AppColors.yellow, 'Orta'),
      'unhealthy_sensitive' => (AppColors.peach, 'Hassas'),
      'unhealthy' => (AppColors.red, 'Kötü'),
      'very_unhealthy' => (AppColors.red, 'Çok kötü'),
      'hazardous' => (AppColors.red, 'Tehlikeli'),
      _ => (AppColors.ink3, '—'),
    };

    return AppCard(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: AppIcons.cloud(34, catColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(env.city, style: AppTextStyles.small.copyWith(color: AppColors.ink3)),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$aqi',
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('AQI', style: AppTextStyles.bodyBold.copyWith(fontSize: 13)),
                        ),
                        const Spacer(),
                        AppPill(
                          text: catLabel,
                          background: catColor.withValues(alpha: 0.18),
                          color: catColor,
                          size: PillSize.sm,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (env.weather != null || env.pollen != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (env.weather != null) ...[
                  Expanded(
                    child: _Stat(
                      icon: AppIcons.drop,
                      label: 'Nem',
                      value: '%${env.weather!.humidityPct}',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Stat(
                      icon: AppIcons.sun,
                      label: 'Sıcak',
                      value: '${env.weather!.temperatureC.round()}°',
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Stat(
                      icon: AppIcons.wind,
                      label: 'Rüzg.',
                      value: '${env.weather!.windKmh.round()}',
                    ),
                  ),
                ],
                if (env.pollen != null) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: _Stat(
                      icon: AppIcons.flower,
                      label: 'Polen',
                      value: env.pollen!.tree >= 4
                          ? 'Yük.'
                          : env.pollen!.tree >= 3
                              ? 'Orta'
                              : 'Düş.',
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (env.riskLevel != 'low') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: env.riskLevel == 'high' ? AppColors.redTint : AppColors.yellowTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  AppIcons.alert(
                    16,
                    env.riskLevel == 'high' ? AppColors.red : AppColors.yellow,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      env.advice,
                      style: AppTextStyles.small.copyWith(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final Widget Function(double, Color) icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          icon(16, AppColors.ink3),
          const SizedBox(height: 2),
          Text(value, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
          Text(label, style: AppTextStyles.caption.copyWith(fontSize: 10)),
        ],
      ),
    );
  }
}
