import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_top_bar.dart';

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
class CourseDetailScreen extends ConsumerWidget {
  const CourseDetailScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(coursesProvider).whenData((l) => l.where((c) => c.id == courseId).firstOrNull);
    final doses = ref.watch(dosesProvider(courseId));
    return course.when(
      loading: () => const Scaffold(body: LoadingBox()),
      error: (e, _) => Scaffold(body: ErrorBox(e)),
      data: (c) {
        if (c == null) return const AitPage(title: 'Tedavi', children: [Text('Tedavi bulunamadı')]);
        return AitPage(
          title: c.title,
          subtitle: routeLabels[c.route],
          trailing: IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/courses/edit', extra: c),
          ),
          bottom: c.isActive
              ? Row(children: [
                  Expanded(
                    child: AppButton(
                      label: 'Yan etki bildir',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => context.push('/reaction?course=${c.id}'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      label: c.isScit ? 'Enjeksiyon kaydet' : 'Dozu aldım',
                      onPressed: () => context.push('/dose?course=${c.id}'),
                    ),
                  ),
                ])
              : null,
          children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _kv('Faz', phaseLabels[c.phase] ?? c.phase),
                if (c.protocol != null) _kv('Protokol', protocolLabels[c.protocol] ?? c.protocol!),
                _kv('Başlangıç', trDate(c.startDate)),
                if (c.plannedEndDate != null) _kv('Planlanan bitiş', trDate(c.plannedEndDate!)),
                if (c.daysOnTreatment != null) _kv('Tedavi süresi', '${c.daysOnTreatment} gün'),
                if (c.maintenanceDose != null) _kv('İdame dozu', c.maintenanceDose!),
                if (c.maintenanceIntervalDays != null) _kv('Enjeksiyon aralığı', '${c.maintenanceIntervalDays} gün'),
                if (c.prescriberName != null) _kv('Hekim', c.prescriberName!),
                if (c.isVenom) ...[
                  if (c.baselineTryptase != null) _kv('Bazal triptaz', '${c.baselineTryptase} µg/L'),
                  if (c.indexReactionGrade != null) _kv('Tedavi öncesi reaksiyon', 'WAO ${c.indexReactionGrade}'),
                  _kv('Otoenjektör', c.hasAutoinjector == true
                      ? 'Var${c.autoinjectorExpiry != null ? ' (SKT ${trDate(c.autoinjectorExpiry!)})' : ''}'
                      : 'Bildirilmedi'),
                ],
              ]),
            ),
            if (c.isVenom &&
                c.autoinjectorExpiry != null &&
                c.autoinjectorExpiry!.isBefore(DateTime.now().add(const Duration(days: 30))))
              const InfoBox('Adrenalin otoenjektörünüzün son kullanma tarihi yaklaşıyor ya da geçti. Yenisini temin edin.',
                  color: AppColors.yellowSoft, icon: Icons.warning_amber_rounded),
            const SectionLabel('Doz geçmişi (son 120 gün)'),
            doses.when(
              loading: () => const LoadingBox(),
              error: (e, _) => ErrorBox(e),
              data: (list) => list.isEmpty
                  ? Text('Henüz doz kaydı yok.', style: AppTextStyles.small)
                  : Column(children: [
                      for (final d in list.take(60))
                        Dismissible(
                          key: ValueKey(d.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 16),
                              color: AppColors.redSoft,
                              child: const Icon(Icons.delete_outline, color: AppColors.red)),
                          onDismissed: (_) async {
                            await AitRepo.deleteDose(d.id);
                            ref.invalidate(dosesProvider(courseId));
                            ref.invalidate(coursesProvider);
                          },
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              d.status == 'taken' ? Icons.check_circle_rounded : d.status == 'missed' ? Icons.cancel_rounded : Icons.schedule_rounded,
                              color: d.status == 'taken' ? AppColors.green : d.status == 'missed' ? AppColors.red : AppColors.ink3,
                            ),
                            title: Text(d.when != null ? trDateTime(d.when!) : '—', style: AppTextStyles.body),
                            subtitle: Text(
                              [
                                if (d.doseAmount != null) '${d.doseAmount} ${d.doseUnit ?? ''}'.trim(),
                                if (d.vial != null) d.vial!,
                                if (d.site == 'left_arm') 'sol kol',
                                if (d.site == 'right_arm') 'sağ kol',
                                if (d.status == 'missed') 'atlandı',
                                if (d.status == 'planned') 'planlandı',
                              ].join(' · '),
                              style: AppTextStyles.caption,
                            ),
                          ),
                        ),
                    ]),
            ),
          ],
        );
      },
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 150, child: Text(k, style: AppTextStyles.small)),
          Expanded(child: Text(v, style: AppTextStyles.bodyBold)),
        ]),
      );
}
