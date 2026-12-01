import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/references.dart';
import '../../widgets/common/citation_footer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_top_bar.dart';

export 'course_detail_screen.dart';

/// "Tedavim" sekmesi: aktif ve geçmiş immünoterapiler.
class TreatmentScreen extends ConsumerWidget {
  const TreatmentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(coursesProvider);
    final refData = ref.watch(referenceProvider).valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(coursesProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              const AppTopBar(title: 'Tedavim', subtitle: 'İmmünoterapi planın ve dozların'),
              courses.when(
                loading: () => const LoadingBox(),
                error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(coursesProvider)),
                data: (list) {
                  final active = list.where((c) => c.isActive).toList();
                  final past = list.where((c) => !c.isActive).toList();
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (list.isEmpty)
                      AppCard(
                        child: Column(children: [
                          const Icon(Icons.vaccines_outlined, size: 40, color: AppColors.brand),
                          const SizedBox(height: 8),
                          Text('Henüz tedavi eklenmedi', style: AppTextStyles.subtitle),
                          const SizedBox(height: 4),
                          Text('Hekiminizin başlattığı immünoterapiyi ekleyin; doz, yan etki ve belirtilerinizi buradan takip edin.',
                              textAlign: TextAlign.center, style: AppTextStyles.small),
                        ]),
                      ),
                    for (final c in active) _CourseCard(course: c, labeler: refData?.allergenLabel),
                    if (past.isNotEmpty) ...[
                      const SectionLabel('Geçmiş tedaviler'),
                      for (final c in past) _CourseCard(course: c, labeler: refData?.allergenLabel),
                    ],
                    const SizedBox(height: 12),
                    AppButton(
                      label: 'Tedavi ekle',
                      icon: const Icon(Icons.add, color: Colors.white, size: 18),
                      full: true,
                      onPressed: () => context.push('/courses/new'),
                    ),
                  ]);
                },
              ),
              const Citations(ScreenRefs.courseForm),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, this.labeler});
  final AitCourse course;
  final String Function(String)? labeler;

  @override
  Widget build(BuildContext context) {
    final c = course;
    final allergens = c.allergens.map((a) => labeler?.call(a) ?? a).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => context.push('/courses/${c.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(c.isVenom ? Icons.emoji_nature_rounded : Icons.grass_rounded,
                color: c.isVenom ? const Color(0xFFD98E04) : AppColors.green),
            const SizedBox(width: 8),
            Expanded(child: Text(c.title, style: AppTextStyles.subtitle)),
            AppPill(
              text: phaseLabels[c.phase] ?? c.phase,
              size: PillSize.sm,
              background: c.isActive ? AppColors.greenSoft : AppColors.lineSoft,
              color: c.isActive ? AppColors.green : AppColors.ink3,
            ),
          ]),
          const SizedBox(height: 6),
          Text(allergens, style: AppTextStyles.small),
          Text('${routeLabels[c.route]}${c.protocol != null ? ' · ${protocolLabels[c.protocol]}' : ''}',
              style: AppTextStyles.caption),
          if (c.progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: c.progress,
                minHeight: 8,
                backgroundColor: AppColors.lineSoft,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${trDate(c.startDate)} başladı · plan: ${c.plannedEndDate != null ? trDate(c.plannedEndDate!) : '—'}',
              style: AppTextStyles.caption,
            ),
          ],
          if (c.isActive) ...[
            const SizedBox(height: 8),
            if (c.isScit && c.nextDoseDue != null)
              Text('Sıradaki enjeksiyon: ${trDate(c.nextDoseDue!)}', style: AppTextStyles.bodyBold.copyWith(color: AppColors.brand)),
            if (!c.isScit && c.adherence30d != null)
              Text('Son 30 gün doz uyumu: %${c.adherence30d!.round()}',
                  style: AppTextStyles.bodyBold.copyWith(
                      color: c.adherence30d! >= 80 ? AppColors.green : c.adherence30d! >= 60 ? AppColors.yellow : AppColors.red)),
          ],
        ]),
      ),
    );
  }
}

/// Tek tedavinin ayrıntısı: doz geçmişi + doz kaydı + düzenleme.
