import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/med_catalog.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/meds/device_icon.dart';

/// Kayıttan hemen sonra: "İlaçlarını ekle" ya da "Sonra ekleyeceğim".
class OnboardingMedsScreen extends ConsumerWidget {
  const OnboardingMedsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meds = ref.watch(medicationsProvider).valueOrNull ?? const [];
    final has = meds.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('İlaçlarını ekleyelim', style: AppTextStyles.headline),
              const SizedBox(height: 8),
              Text(
                'Kullandığın astım ilaçlarını eklersen:',
                style: AppTextStyles.small.copyWith(color: AppColors.ink2),
              ),
              const SizedBox(height: 14),
              for (final (icon, text) in const [
                (Icons.alarm_rounded, 'İlaç saatinde hatırlatma ya da alarm alırsın'),
                (Icons.inventory_2_outlined, 'Kalan doz takip edilir, bitmesine 3 gün kala uyarılırsın'),
                (Icons.description_outlined, 'Hekimine giden rapora ve eylem planına otomatik eklenir'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(icon, size: 20, color: AppColors.brand),
                      const SizedBox(width: 10),
                      Expanded(child: Text(text, style: AppTextStyles.small)),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  children: [
                    for (final m in meds)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Row(
                          children: [
                            DeviceIcon(m.deviceType ?? 'tablet', size: 30),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.name, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                                  Text(
                                    [usageLabel(m.effectiveUsage), if (m.dose != null) m.dose!].join(' · '),
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.check_circle_rounded, color: AppColors.green, size: 20),
                          ],
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/medications/add'),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(has ? 'Bir ilaç daha ekle' : 'İlaç ekle'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ],
                ),
              ),
              AppButton(
                label: has ? 'Devam' : 'Sonra ekleyeceğim',
                full: true,
                size: AppButtonSize.lg,
                variant: has ? AppButtonVariant.primary : AppButtonVariant.neutral,
                onPressed: () => context.go('/home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
