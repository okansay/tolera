import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';

/// Tedavi ayrıntısı — SCIT/VIT ve SLIT için ayrı düzen.
class CourseDetailScreen extends ConsumerWidget {
  const CourseDetailScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(coursesProvider).whenData((l) => l.where((c) => c.id == courseId).firstOrNull);
    return course.when(
      loading: () => const Scaffold(body: LoadingBox()),
      error: (e, _) => Scaffold(body: ErrorBox(e)),
      data: (c) {
        if (c == null) return const AitPage(title: 'Tedavi', children: [Text('Tedavi bulunamadı')]);
        return AitPage(
          title: c.title,
          subtitle: c.isScit ? 'Enjeksiyon immünoterapisi (SCIT${c.isVenom ? ' / VIT' : ''})' : 'Dil altı immünoterapi (SLIT)',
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
                      label: c.isScit ? 'Enjeksiyon kaydet' : 'Doz kaydet',
                      onPressed: () => context.push('/dose?course=${c.id}'),
                    ),
                  ),
                ])
              : null,
          children: [
            const _PatientSummary(),
            if (c.isScit) ..._scit(context, c) else ..._slit(context, c),
            const SectionLabel('Rutin kullandığı ilaçlar'),
            const _RoutineMeds(),
            const SectionLabel('Doz geçmişi (son 120 gün)'),
            _DoseHistory(courseId: c.id),
          ],
        );
      },
    );
  }

  // ── SCIT / VIT ──────────────────────────────────────────────────────
  List<Widget> _scit(BuildContext context, AitCourse c) {
    final ref = c.reactionCounts;
    return [
      const SectionLabel('Tedavi'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          KV('Faz', phaseLabels[c.phase] ?? c.phase),
          if (c.protocol != null) KV('Protokol', protocolLabels[c.protocol] ?? c.protocol!),
          KV('Başlangıç', trDate(c.startDate)),
          if (c.plannedEndDate != null) KV('Planlanan bitiş', trDate(c.plannedEndDate!)),
          if (c.daysOnTreatment != null) KV('Tedavi süresi', '${c.daysOnTreatment} gün'),
          if (c.maintenanceDose != null) KV('İdame dozu', c.maintenanceDose!),
          if (c.maintenanceIntervalDays != null) KV('Enjeksiyon aralığı', '${c.maintenanceIntervalDays} gün'),
          if (c.prescriberName != null) KV('Hekim', c.prescriberName!),
        ]),
      ),
      const SectionLabel('Uygulama'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          KV('Son uygulama', c.lastDoseAt == null
              ? 'Kayıt yok'
              : [trDateTime(c.lastDoseAt!), if (c.lastDoseAmount != null) c.lastDoseAmount!].join(' · ')),
          KV('Son uygulama kolu', siteLabels[c.lastSite] ?? '—'),
          KV('Sonraki uygulama', c.nextDoseDue != null ? trDate(c.nextDoseDue!) : '—'),
          if (c.suggestedSite != null)
            KV('Sıradaki enjeksiyon', '${siteLabels[c.suggestedSite]} (kolları dönüşümlü kullan)'),
          KV('Zamanında uygulama (12 ay)', c.onTimePct == null
              ? 'Hesap için en az 2 enjeksiyon ve aralık bilgisi gerekli'
              : '%${c.onTimePct!.toStringAsFixed(0)}${(c.lateInjections12m ?? 0) > 0 ? ' · ${c.lateInjections12m} gecikme' : ''}'),
          KV('Atlanan / ertelenen (30 gün)', '${c.dosesMissed30d}'),
        ]),
      ),
      const SectionLabel('Reaksiyonlar (tedavi boyunca)'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          KV('Lokal (enjeksiyon yeri)', '${ref['injection_local'] ?? 0}'),
          KV('Büyük lokal (>10 cm)', '${ref['large_local'] ?? 0}'),
          KV('Sistemik', '${ref['systemic'] ?? 0}'),
          KV('Son reaksiyon', _lastReaction(c)),
        ]),
      ),
      if (c.isVenom) ...[
        const SectionLabel('Venoma özgü'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (c.baselineTryptase != null) KV('Bazal triptaz', '${c.baselineTryptase} µg/L'),
            if (c.indexReactionGrade != null) KV('Tedavi öncesi reaksiyon', 'WAO ${c.indexReactionGrade}'),
            KV('Otoenjektör', c.hasAutoinjector == true
                ? 'Var${c.autoinjectorExpiry != null ? ' (SKT ${trDate(c.autoinjectorExpiry!)})' : ''}'
                : 'Bildirilmedi'),
          ]),
        ),
        if (c.autoinjectorExpiry != null && c.autoinjectorExpiry!.isBefore(DateTime.now().add(const Duration(days: 30))))
          const InfoBox('Adrenalin otoenjektörünün son kullanma tarihi yaklaşıyor ya da geçti. Yenisini temin et.',
              color: AppColors.yellowSoft, icon: Icons.warning_amber_rounded),
      ],
    ];
  }

  // ── SLIT ────────────────────────────────────────────────────────────
  List<Widget> _slit(BuildContext context, AitCourse c) {
    final rc = c.reactionCounts;
    final reasons = <String, int>{...c.skipReasons30d};
    c.selfReportedReasons.forEach((k, v) => reasons[k] = (reasons[k] ?? 0) + v);
    return [
      const SectionLabel('Tedavi'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          KV('İlk doz tarihi', trDate(c.firstDoseDate ?? c.startDate)),
          KV('Günlük doz', c.maintenanceDose ?? 'Girilmedi'),
          KV('Faz', phaseLabels[c.phase] ?? c.phase),
          if (c.protocol != null) KV('Protokol', protocolLabels[c.protocol] ?? c.protocol!),
          KV('Planlanan uygulama saati', c.dailyTime ?? '—'),
          KV('Genellikle aldığı saat (30 gün)', c.usualTime ?? '—'),
          KV('Son doz', c.lastDoseAt != null ? trDateTime(c.lastDoseAt!) : 'Kayıt yok'),
          if (c.plannedEndDate != null) KV('Planlanan bitiş', trDate(c.plannedEndDate!)),
        ]),
      ),
      const SectionLabel('Evde uygulama uyumu'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: _Big('${c.adherence30d?.toStringAsFixed(0) ?? '—'}%', 'Kayıtlı uyum\nson 30 gün')),
            Expanded(child: _Big('${c.adherence90d?.toStringAsFixed(0) ?? '—'}%', 'Kayıtlı uyum\nson 90 gün')),
            Expanded(child: _Big(c.selfReportedAdherence == null ? '—' : '${c.selfReportedAdherence!.toStringAsFixed(0)}%', 'Öz bildirim\nson 4 hafta')),
          ]),
          const Divider(height: 22),
          KV('Alınan doz (30 gün)', '${c.dosesTaken30d}'),
          KV('Atlanan doz (30 gün)', '${c.dosesMissed30d}'),
          if (c.daysUnrecorded30d != null) KV('Kaydı olmayan gün (30 gün)', '${c.daysUnrecorded30d}'),
          if (reasons.isNotEmpty)
            Consumer(builder: (context, ref, _) {
              final rd = ref.watch(referenceProvider).valueOrNull;
              final txt = (reasons.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
                  .map((e) => '${rd?.skipReasonLabel(e.key) ?? e.key} (${e.value})')
                  .join(', ');
              return KV('Atlama nedenleri', txt);
            }),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: AppButton(
          label: 'Haftalık uyum sorusunu yanıtla',
          variant: AppButtonVariant.ghost,
          full: true,
          onPressed: () => context.push('/questionnaires/slit_adherence'),
        ),
      ),
      const SectionLabel('Yan etkiler (tedavi boyunca)'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          KV('Lokal oral reaksiyon', '${rc['oral_local'] ?? 0}'),
          KV('Gastrointestinal belirti', '${rc['gi_local'] ?? 0}'),
          KV('Sistemik reaksiyon', '${rc['systemic'] ?? 0}'),
          KV('Son reaksiyon', _lastReaction(c)),
        ]),
      ),
    ];
  }

  String _lastReaction(AitCourse c) {
    final r = c.lastReaction;
    if (r == null) return 'Yok';
    final at = DateTime.parse(r['at'] as String).toLocal();
    final g = r['wao_systemic_grade'] ?? r['wao_slit_grade'];
    return '${trDate(at)} · ${reactionCategoryLabels[r['category']] ?? r['category']}'
        '${g != null ? ' · derece $g' : ''}';
  }
}

class KV extends StatelessWidget {
  const KV(this.k, this.v, {super.key});
  final String k;
  final String v;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 150, child: Text(k, style: AppTextStyles.small)),
          Expanded(child: Text(v, style: AppTextStyles.bodyBold)),
        ]),
      );
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label);
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: AppTextStyles.title.copyWith(color: AppColors.brand)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: AppTextStyles.caption),
      ]);
}

/// Yaş, kilo/boy, tanılar, astım kontrol durumu
class _PatientSummary extends ConsumerWidget {
  const _PatientSummary();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cp = ref.watch(clinicalProvider).valueOrNull;
    final ac = ref.watch(coursesProvider).valueOrNull?.firstOrNull?.asthmaControl;
    if (cp == null) return const SizedBox.shrink();
    final empty = cp.diagnoses.isEmpty && cp.weightKg == null;
    return AppCard(
      onTap: () => context.push('/clinical'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Hasta özeti', style: AppTextStyles.subtitle),
          const Spacer(),
          Text(empty ? 'Bilgileri ekle' : 'Düzenle', style: AppTextStyles.caption.copyWith(color: AppColors.brand)),
        ]),
        const SizedBox(height: 6),
        KV('Yaş', cp.age != null ? '${cp.age}' : '—'),
        KV('Kilo / boy', cp.weightKg == null && cp.heightCm == null
            ? '—'
            : '${cp.weightKg?.toStringAsFixed(1) ?? '—'} kg / ${cp.heightCm?.toStringAsFixed(0) ?? '—'} cm'
                '${cp.bmi != null ? ' (VKİ ${cp.bmi})' : ''}'),
        KV('Tanılar', cp.diagnoses.isEmpty ? '—' : cp.diagnoses.map((d) => diagnosisLabels[d] ?? d).join(', ')),
        if (cp.has('asthma'))
          KV('Astım kontrol durumu', ac == null
              ? 'Henüz ölçek doldurulmadı'
              : '${ac['interpretation'] ?? ac['total']} (${trDate(DateTime.parse(ac['at'] as String).toLocal())})'),
      ]),
    );
  }
}

class _RoutineMeds extends ConsumerWidget {
  const _RoutineMeds();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meds = ref.watch(medicationsProvider).valueOrNull ?? const [];
    final active = meds.where((m) => m.isActive).toList();
    if (active.isEmpty) {
      return AppCard(
        onTap: () => context.push('/medications/add'),
        child: Text('Kayıtlı ilaç yok. Düzenli kullandığın ilaçları (burun spreyi, antihistaminik, astım ilacı…) eklemek için dokun.',
            style: AppTextStyles.small),
      );
    }
    return AppCard(
      onTap: () => context.go('/home/meds'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final m in active)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Icon(m.isRegular ? Icons.event_repeat_rounded : Icons.medication_outlined, size: 18, color: AppColors.ink3),
              const SizedBox(width: 8),
              Expanded(child: Text(m.name, style: AppTextStyles.bodyBold)),
              Text(m.isRegular ? (m.isReliever ? 'düzenli + gerektiğinde' : 'düzenli') : 'gerektiğinde',
                  style: AppTextStyles.caption),
            ]),
          ),
      ]),
    );
  }
}

class _DoseHistory extends ConsumerWidget {
  const _DoseHistory({required this.courseId});
  final String courseId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doses = ref.watch(dosesProvider(courseId));
    final rd = ref.watch(referenceProvider).valueOrNull;
    return doses.when(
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
                        if (d.status == 'postponed') 'ertelendi',
                        if (d.status == 'planned') 'planlandı',
                        if (d.skipReason != null) rd?.skipReasonLabel(d.skipReason!) ?? d.skipReason!,
                      ].join(' · '),
                      style: AppTextStyles.caption,
                    ),
                  ),
                ),
            ]),
    );
  }
}
