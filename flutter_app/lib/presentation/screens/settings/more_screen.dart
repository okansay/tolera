import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/delete_account.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: Column(
        children: [
          const AppTopBar(title: 'Daha'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppSectionHeader(title: 'Sağlık'),
                  AppCard(
                    padding: 4,
                    child: Column(
                      children: [
                        _Row(
                          icon: AppIcons.user,
                          color: AppColors.brand,
                          label: 'Tanılar, kilo/boy ve ölçümler',
                          onTap: () => context.push('/clinical'),
                        ),
                        _Row(
                          icon: AppIcons.book,
                          color: const Color(0xFF2563EB),
                          label: 'Eğitim ve acil eylem planları',
                          onTap: () => context.push('/education'),
                        ),
                        _Row(
                          icon: AppIcons.heart,
                          color: AppColors.rose,
                          label: 'Ölçekler (kontrol, hayat kalitesi)',
                          onTap: () => context.push('/questionnaires'),
                        ),
                        _Row(
                          icon: AppIcons.alert,
                          color: AppColors.red,
                          label: 'Yan etki bildir',
                          onTap: () => context.push('/reaction'),
                        ),
                        _Row(
                          icon: AppIcons.flower,
                          color: const Color(0xFFD98E04),
                          label: 'Arı sokmaları',
                          onTap: () => context.push('/stings'),
                        ),
                        _Row(
                          icon: AppIcons.calendar,
                          color: AppColors.green,
                          label: 'Semptomatik ilaç uyumu',
                          onTap: () => context.push('/adherence'),
                        ),
                        _Row(
                          icon: AppIcons.send,
                          color: AppColors.brand,
                          label: 'Hekime Rapor Gönder',
                          onTap: () => context.push('/reports/send'),
                        ),
                        _Row(
                          // Front-and-center entry to the citation list —
                          // Apple wants medical sources reachable in a
                          // single tap, not buried under Settings.
                          icon: AppIcons.book,
                          color: AppColors.brand,
                          label: 'Bilimsel Kaynaklar',
                          onTap: () => context.push('/references'),
                          last: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AppSectionHeader(title: 'Hesap'),
                  AppCard(
                    padding: 4,
                    child: Column(
                      children: [
                        _Row(
                          icon: AppIcons.user,
                          color: AppColors.brand,
                          label: 'Profilim',
                          onTap: () => context.push('/settings/profile'),
                        ),
                        _Row(
                          icon: AppIcons.book,
                          color: AppColors.green,
                          label: 'Araştırma katılımı',
                          onTap: () => context.push('/settings/study'),
                        ),
                        _Row(
                          icon: AppIcons.bell,
                          color: AppColors.peach,
                          label: 'Bildirimler',
                          onTap: () => context.push('/settings/notifications'),
                        ),
                        _Row(
                          icon: AppIcons.settings,
                          color: AppColors.ink2,
                          label: 'Ayarlar',
                          onTap: () => context.push('/settings'),
                          last: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppCard(
                    onTap: () async {
                      await ref.read(authProvider.notifier).logout();
                      if (context.mounted) context.go('/welcome');
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Çıkış Yap',
                          style: AppTextStyles.bodyBold.copyWith(color: AppColors.danger),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      key: const Key('more-delete-account'),
                      onPressed: () => showDeleteAccountFlow(context, ref),
                      child: Text(
                        'Hesabımı sil',
                        style: AppTextStyles.small.copyWith(color: AppColors.ink3, decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.last = false,
  });

  final Widget Function(double, Color) icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: last ? BorderSide.none : const BorderSide(color: AppColors.lineSoft),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: icon(20, color),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: AppTextStyles.bodyBold.copyWith(fontSize: 15))),
            AppIcons.chevron(18, AppColors.ink3),
          ],
        ),
      ),
    );
  }
}
