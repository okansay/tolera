import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/offline.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../domain/legal/consent_texts.dart';
import '../auth/consent_gate_screen.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/citation_footer.dart';
import '../../../domain/providers/environment_provider.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/brand_mark.dart';
import '../../widgets/dashboard/env_card.dart';
import '../../widgets/dashboard/today_med_slots.dart';
import '../../widgets/dashboard/pollen_mini.dart';
import '../../widgets/dashboard/profile_picker.dart';
import '../../widgets/dashboard/quick_action.dart';

/// Ana sayfa. Verileri ekran her öne geldiğinde tazeler:
/// başka bir ekrandan (doz, günlük, ilaç…) dönünce, uygulama arka
/// plandan açılınca ve çevrimdışı kayıtlar sunucuya ulaşınca. Eskiden yalnızca
/// kayıt ekranındaki `invalidate` çağrısına güveniliyordu; bazı geçişlerde
/// yeni istek hiç atılmadığı için "Bugün gerekli" eski haliyle kalıyordu.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  GoRouterDelegate? _delegate;
  bool _wasOnDashboard = true;
  DateTime _last = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    OfflineStore.synced.addListener(_refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = GoRouter.of(context).routerDelegate;
    if (!identical(d, _delegate)) {
      _delegate?.removeListener(_onRoute);
      _delegate = d..addListener(_onRoute);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OfflineStore.synced.removeListener(_refresh);
    _delegate?.removeListener(_onRoute);
    super.dispose();
  }

  bool get _onDashboard {
    final m = _delegate?.currentConfiguration;
    if (m == null || m.isEmpty) return false;
    return m.uri.path == '/home/dashboard' || m.uri.path == '/home';
  }

  void _onRoute() {
    final now = _onDashboard;
    if (now && !_wasOnDashboard) _refresh();
    _wasOnDashboard = now;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _onDashboard) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    // Aynı anda gelen tetikleri birleştir
    if (DateTime.now().difference(_last) < const Duration(milliseconds: 800)) return;
    _last = DateTime.now();
    ref.invalidate(coursesProvider);
    ref.invalidate(todayDiaryProvider);
    ref.invalidate(dosesProvider(null));
    ref.invalidate(medicationsProvider);
    ref.invalidate(todayMedLogsProvider);
    ref.invalidate(questionnaireScheduleProvider);
  }

  bool _consentOpen = false;

  /// Eski hesaplar ya da güncellenen metin: bir kez onay ekranı.
  void _maybeAskConsent(UserProfile? p) {
    if (p == null || _consentOpen || p.consentVersion == consentVersion) return;
    _consentOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ConsentGateScreen()),
      );
      _consentOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileProvider, (_, next) => _maybeAskConsent(next.valueOrNull));
    ref.listen<AsyncValue<List<AitCourse>>>(coursesProvider, (_, next) {
      final list = next.valueOrNull;
      if (list == null) return;
      final act = list.where((c) => c.isActive);
      final slit = act.where((c) => c.isSlit);
      if (slit.isNotEmpty && slit.every((c) => c.isPaused)) {
        NotificationService.cancelExerciseReminders();
      } else if (slit.isNotEmpty) {
        NotificationService.rescheduleExerciseReminders();
      }
      NotificationService.syncCourseReminders(
        injections: [for (final c in act.where((c) => c.isScit && !c.isPaused && c.nextDoseDue != null)) (c.title, c.nextDoseDue!)],
        aaiExpiry: [for (final c in act.where((c) => c.autoinjectorExpiry != null)) c.autoinjectorExpiry!],
      );
    });
    // Ölçek takvimi geldikçe telefondaki yerel hatırlatmaları güncelle
    ref.listen<AsyncValue<List<ScheduleItem>>>(questionnaireScheduleProvider, (_, next) {
      final list = next.valueOrNull;
      if (list == null) return;
      final avail = list.where((s) => s.available);
      NotificationService.syncQuestionnaireReminders(
        due: [for (final s in avail.where((s) => s.isDue)) s.shortName],
        upcoming: [for (final s in avail.where((s) => s.status == 'upcoming')) (s.shortName, s.nextDue)],
      );
    });
    _maybeAskConsent(ref.read(profileProvider).valueOrNull);
    return const _DashboardBody();
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(activeCoursesProvider);
    final today = ref.watch(todayDiaryProvider);
    final doses = ref.watch(dosesProvider(null));
    final meds = ref.watch(medicationsProvider);
    // Çevre verisi profildeki il/ilçeye göre gelir. Profil yüklenmeden
    // (null, null) gönderilir; backend o durumda profildeki konumu kullanır.
    final profileAsync = ref.watch(profileProvider);
    final EnvLocation envLoc = profileAsync.maybeWhen(
      data: (p) => (provinceCode: p?.provinceCode, district: p?.district),
      orElse: () => (provinceCode: null, district: null),
    );
    final env = ref.watch(environmentProvider(envLoc));

    return SafeArea(
      child: Column(
        children: [
          // Brand strip — keeps AiTakip visible on the main screen.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                const BrandMark.bare(size: 46),
                const SizedBox(width: 8),
                const BrandWordmark(size: 22),
                const Spacer(),
                _NotifBell(),
              ],
            ),
          ),
          const _GreetingRow(),
          const ProfilePicker(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  courses.when(
                    data: (list) => _TodayCard(
                      courses: list,
                      doses: doses.valueOrNull ?? const [],
                      diaryDone: today.valueOrNull != null,
                    ),
                    loading: () => const SizedBox(height: 140),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  const _DueQuestionnaires(),
                  const SizedBox(height: 16),
                  const AppSectionHeader(title: 'Hızlı Eylem'),
                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.4,
                    children: [
                      QuickAction(
                        iconBuilder: (sz, c) => Icon(Icons.vaccines_rounded, size: sz, color: c),
                        label: 'Doz kaydet',
                        sub: 'Damla, tablet, iğne',
                        color: AppColors.brand,
                        onTap: () => context.push('/dose'),
                      ),
                      QuickAction(
                        iconBuilder: (sz, c) => Icon(Icons.edit_note_rounded, size: sz, color: c),
                        label: 'Günlük',
                        sub: today.maybeWhen(
                          data: (e) => e != null ? 'Bugün kaydedildi ✓' : 'Bugünü kaydet',
                          orElse: () => 'Bugünü kaydet',
                        ),
                        color: AppColors.green,
                        highlight: today.valueOrNull == null,
                        onTap: () => context.push('/diary'),
                      ),
                      QuickAction(
                        iconBuilder: (sz, c) => Icon(Icons.report_gmailerrorred_rounded, size: sz, color: c),
                        label: 'Yan etki',
                        sub: 'Reaksiyon bildir',
                        color: AppColors.red,
                        onTap: () => context.push('/reaction'),
                      ),
                      if ((courses.valueOrNull ?? const <AitCourse>[]).any((c) => c.isVenom))
                        QuickAction(
                          iconBuilder: (sz, c) => Icon(Icons.emoji_nature_rounded, size: sz, color: c),
                          label: 'Arı sokması',
                          sub: 'Sokulma kaydet',
                          color: const Color(0xFFD98E04),
                          onTap: () => context.push('/stings'),
                        )
                      else
                        QuickAction(
                          iconBuilder: (sz, c) => Icon(Icons.fact_check_outlined, size: sz, color: c),
                          label: 'Ölçekler',
                          sub: 'Hayat kalitesi',
                          color: AppColors.lavender,
                          onTap: () => context.push('/questionnaires'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  AppSectionHeader(
                    title: 'Semptomatik ilaçlar',
                    actionLabel: 'Tümü →',
                    onAction: () => context.go('/home/meds'),
                  ),
                  meds.when(
                    data: (list) {
                      if (list.isEmpty) {
                        return _EmptyMeds(onAdd: () => context.push('/medications/add'));
                      }
                      // Per-slot rows (med × time-of-day). Each row tap
                      // toggles its taken state — green/red colour comes
                      // straight from today's MedicationLog rows on the
                      // server, so it's consistent across devices.
                      final low = list.where((m) => m.tracksStock && m.lowStock).toList();
                      return Column(
                        children: [
                          for (final m in low)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                onTap: () => context.go('/home/meds'),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.redTint,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.red.withValues(alpha: 0.35)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.inventory_2_outlined, color: AppColors.red, size: 20),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          m.dosesRemaining == 0
                                              ? '${m.name} bitti — yenisini temin edin'
                                              : m.daysLeft != null
                                                  ? '${m.name} bitmek üzere · ~${m.daysLeft! < 1 ? '1 günden az' : '${m.daysLeft!.floor()} gün'}'
                                                  : '${m.name} azaldı · ${m.dosesRemaining} doz kaldı',
                                          style: AppTextStyles.small.copyWith(
                                              color: AppColors.red, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded, color: AppColors.red),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          TodayMedSlots(meds: list),
                        ],
                      );
                    },
                    loading: () => const SizedBox(height: 80),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 20),
                  AppSectionHeader(
                    title: 'Çevre & Hava',
                    actionLabel: 'Detay →',
                    onAction: () => context.push('/environment'),
                  ),
                  env.when(
                    data: (s) {
                      if (s == null) {
                        return const PollenUnavailable(
                          message: 'Çevre verisi şu an alınamadı. İnternet bağlantını kontrol et.',
                        );
                      }
                      return Column(
                        children: [
                          if (!s.locationResolved) ...[
                            const ChooseLocationCard(),
                            const SizedBox(height: 10),
                          ],
                          EnvCard(env: s, onTap: () => context.push('/environment')),
                          const SizedBox(height: 10),
                          PollenMini(
                            pollen: s.pollen,
                            location: s.city,
                            onTap: () => context.push('/environment'),
                          ),
                        ],
                      );
                    },
                    loading: () => const SizedBox(height: 100),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 8),
                  const MedicalDisclaimer(),
                  const CitationFooter(
                    label: 'EAACI Allergen Immunotherapy Guidelines',
                    url: 'https://eaaci.org/guidelines/',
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

class _EmptyMeds extends StatelessWidget {
  const _EmptyMeds({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onAdd,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text('Semptomatik ilaç eklenmedi',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Antihistaminik, burun spreyi gibi ilaçlarını ekleyebilirsin', style: AppTextStyles.small),
          ],
        ),
      ),
    );
  }
}

class _GreetingRow extends ConsumerWidget {
  const _GreetingRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final firstName = profile.maybeWhen(data: (p) => p?.firstName, orElse: () => null);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              firstName == null ? 'Merhaba!' : 'Merhaba $firstName 👋',
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Top-right bell on the dashboard. Tapping it routes to the notification
/// settings — that screen now also exposes the test-notification button +
/// permission diagnostics, so the bell becomes the single entry point for
/// "is push working?" type questions.
class _NotifBell extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('/settings/notifications'),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.card,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Stack(
            children: [
              Center(child: AppIcons.bell(20, AppColors.ink2)),
              Positioned(
                top: 8,
                right: 9,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Bugünkü durum: aktif tedavi, sıradaki doz ve günlük kaydı.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.courses, required this.doses, required this.diaryDone});
  final List<AitCourse> courses;
  final List<AitDose> doses;
  final bool diaryDone;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) {
      return AppCard(
        background: AppColors.brandTint,
        onTap: () => context.push('/courses/new'),
        child: Row(children: [
          const Icon(Icons.add_circle_rounded, color: AppColors.brand, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('İmmünoterapini ekle', style: AppTextStyles.subtitle),
              Text('Ürün, başlangıç tarihi ve doz düzenini gir; takibe başlayalım.', style: AppTextStyles.small),
            ]),
          ),
        ]),
      );
    }
    final now = DateTime.now();
    bool takenToday(AitCourse c) => doses.any((d) =>
        d.courseId == c.id && d.status == 'taken' && d.takenAt != null &&
        d.takenAt!.year == now.year && d.takenAt!.month == now.month && d.takenAt!.day == now.day);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Bugün', style: AppTextStyles.sectionLabel),
        const SizedBox(height: 8),
        for (final c in courses)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => context.push('/courses/${c.id}'),
              child: Row(children: [
                Icon(
                  c.isScit
                      ? Icons.event_available_rounded
                      : (takenToday(c) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded),
                  color: c.isScit ? AppColors.brand : (takenToday(c) ? AppColors.green : AppColors.ink3),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.title, style: AppTextStyles.bodyBold),
                    Text(
                      c.isPaused
                          ? 'Tedaviye ara verildi'
                          : c.isScit
                          ? (c.nextDoseDue != null ? 'Sıradaki enjeksiyon: ${trDate(c.nextDoseDue!)}' : 'Enjeksiyon tarihini kaydet')
                          : (takenToday(c) ? 'Bugünkü doz alındı' : 'Bugünkü doz bekleniyor'),
                      style: AppTextStyles.small,
                    ),
                  ]),
                ),
                if (!c.isScit && !c.isPaused && !takenToday(c))
                  TextButton(onPressed: () => context.push('/dose?course=${c.id}'), child: const Text('Aldım')),
              ]),
            ),
          ),
        const Divider(height: 16),
        InkWell(
          onTap: () => context.push('/diary'),
          child: Row(children: [
            Icon(diaryDone ? Icons.check_circle_rounded : Icons.edit_note_rounded,
                color: diaryDone ? AppColors.green : AppColors.yellow),
            const SizedBox(width: 10),
            Expanded(
              child: Text(diaryDone ? 'Bugünkü günlük kaydedildi' : 'Bugünkü belirti–ilaç günlüğünü doldur',
                  style: AppTextStyles.bodyBold),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
          ]),
        ),
      ]),
    );
  }
}


/// Takvime göre sırası gelmiş ölçekler (varsa).
class _DueQuestionnaires extends ConsumerWidget {
  const _DueQuestionnaires();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = (ref.watch(questionnaireScheduleProvider).valueOrNull ?? const <ScheduleItem>[])
        .where((s) => s.available && s.isDue)
        .toList();
    if (due.isEmpty) return const SizedBox.shrink();
    final overdue = due.any((s) => s.isOverdue);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        onTap: () => context.push('/questionnaires'),
        child: Row(children: [
          Icon(Icons.assignment_outlined, color: overdue ? AppColors.red : AppColors.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(due.length == 1 ? 'Doldurman gereken 1 ölçek var' : 'Doldurman gereken ${due.length} ölçek var',
                  style: AppTextStyles.bodyBold),
              const SizedBox(height: 2),
              Text(due.map((s) => s.shortName).join(' · '),
                  style: AppTextStyles.small, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
        ]),
      ),
    );
  }
}
