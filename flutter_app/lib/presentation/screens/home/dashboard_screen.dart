import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/offline.dart';
import '../../../domain/legal/consent_texts.dart';
import '../auth/consent_gate_screen.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/act_score.dart';
import '../../widgets/common/citation_footer.dart';
import '../../../domain/providers/environment_provider.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../../domain/providers/peakflow_provider.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../../domain/providers/scores_provider.dart';
import '../../../domain/providers/symptoms_provider.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/brand_mark.dart';
import '../../widgets/common/lung_glyph.dart';
import '../../widgets/dashboard/env_card.dart';
import '../../widgets/dashboard/exercise_today_card.dart';
import '../../widgets/dashboard/today_med_slots.dart';
import '../../widgets/dashboard/pollen_mini.dart';
import '../../widgets/dashboard/profile_picker.dart';
import '../../widgets/dashboard/quick_action.dart';
import '../../widgets/dashboard/score_mini.dart';
import '../../widgets/dashboard/status_banner.dart';

/// Ana sayfa. Verileri ekran her öne geldiğinde tazeler:
/// başka bir ekrandan (ACT, semptom, PEF, ilaç…) dönünce, uygulama arka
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
    ref.invalidate(latestScoreProvider);
    ref.invalidate(todaySymptomProvider);
    ref.invalidate(latestPeakFlowProvider);
    ref.invalidate(medicationsProvider);
    ref.invalidate(todayMedLogsProvider);
    ref.invalidate(exerciseTodayProvider);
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
    _maybeAskConsent(ref.read(profileProvider).valueOrNull);
    return const _DashboardBody();
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Günaydın';
    if (h < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  static bool _isToday(DateTime d) {
    final now = DateTime.now();
    final local = d.toLocal();
    return now.year == local.year &&
        now.month == local.month &&
        now.day == local.day;
  }

  bool _actDoneToday(AsyncValue<ActScore?> score) {
    return score.maybeWhen(
      data: (s) => s != null && _isToday(s.scoredAt),
      orElse: () => false,
    );
  }

  String _actSubText(AsyncValue<ActScore?> score) {
    return score.maybeWhen(
      data: (s) {
        if (s == null) return 'Bugün gerekli';
        if (_isToday(s.scoredAt)) return 'Bugün dolduruldu ✓';
        final diff = DateTime.now().difference(s.scoredAt.toLocal()).inDays;
        if (diff <= 0) return 'Bugün dolduruldu ✓';
        if (diff == 1) return 'Dün dolduruldu';
        return '$diff gün önce';
      },
      orElse: () => 'Bugün gerekli',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(latestScoreProvider);
    final meds = ref.watch(medicationsProvider);
    // Çevre verisi profildeki il/ilçeye göre gelir. Profil yüklenmeden
    // (null, null) gönderilir; backend o durumda profildeki konumu kullanır.
    final profileAsync = ref.watch(profileProvider);
    final EnvLocation envLoc = profileAsync.maybeWhen(
      data: (p) => (provinceCode: p?.provinceCode, district: p?.district),
      orElse: () => (provinceCode: null, district: null),
    );
    final env = ref.watch(environmentProvider(envLoc));
    final pef = ref.watch(latestPeakFlowProvider);
    final todaySymptom = ref.watch(todaySymptomProvider);

    return SafeArea(
      child: Column(
        children: [
          // Brand strip — keeps NefesAl visible on the main screen.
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
                  score.when(
                    data: (s) => StatusBanner(
                      level: s == null
                          ? ControlLevel.partial
                          : parseControlLevel(s.controlLevel),
                      actScore: s?.totalScore ?? 0,
                      trendDelta: null,
                    ),
                    loading: () => const SizedBox(height: 200),
                    error: (e, _) => StatusBanner(level: ControlLevel.partial, actScore: 0),
                  ),
                  const SizedBox(height: 16),
                  const AppSectionHeader(title: 'Hızlı Eylem'),
                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.6,
                    children: [
                      QuickAction(
                        iconBuilder: AppIcons.pill,
                        label: 'İlaç Al',
                        sub: 'Bugünkü ilaçlar',
                        color: AppColors.green,
                        onTap: () => context.go('/home/meds'),
                      ),
                      QuickAction(
                        iconBuilder: AppIcons.spark,
                        label: 'ACT Doldur',
                        sub: _actSubText(score),
                        color: AppColors.brand,
                        highlight: !_actDoneToday(score),
                        onTap: () => context.push('/act'),
                      ),
                      QuickAction(
                        // Use the same recognisable lungs glyph as the
                        // welcome hero. AppIcons.lung at 22px on a peach
                        // background looked like a blob; LungGlyph keeps
                        // its trachea + bifurcation + lobe contour at any
                        // size, and we boost the stroke a touch for the
                        // small tile. Colour matches the bottom-nav's
                        // Semptom tab so the user has one consistent
                        // visual identity for this section.
                        iconBuilder: (s, c) =>
                            LungGlyph(size: s, color: c, strokeScale: 1.4),
                        label: 'Semptom',
                        sub: todaySymptom.maybeWhen(
                          data: (s) => s != null
                              ? 'Bugün kaydedildi ✓'
                              : 'Bugünü kaydet',
                          orElse: () => 'Bugünü kaydet',
                        ),
                        color: AppColors.red,
                        onTap: () => context.push('/symptoms/entry'),
                      ),
                      QuickAction(
                        iconBuilder: AppIcons.trend,
                        label: 'Peak Flow',
                        sub: pef.maybeWhen(
                              data: (p) => p != null && _isToday(p.measuredAt)
                                  ? 'Bugün ölçüldü ✓'
                                  : 'Yeni ölçüm',
                              orElse: () => 'Yeni ölçüm',
                            ),
                        color: AppColors.lavender,
                        onTap: () => context.push('/peakflow/entry'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const ExerciseTodayCard(),
                  const SizedBox(height: 20),
                  AppSectionHeader(
                    title: 'Bugünkü İlaçlar',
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
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: score.when(
                          data: (s) => ActMini(
                            score: s,
                            onTap: () => context.push('/act'),
                          ),
                          loading: () => const ActMini(score: null),
                          error: (_, __) => const ActMini(score: null),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: pef.when(
                          data: (p) => PefMini(
                            value: p?.pefValue,
                            zone: p?.zone,
                            onTap: () => context.push('/peakflow/history'),
                          ),
                          loading: () => const PefMini(value: null, zone: null),
                          error: (_, __) => const PefMini(value: null, zone: null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const MedicalDisclaimer(),
                  const CitationFooter(
                    label: 'GINA 2026 Asthma Strategy Report',
                    url: 'https://ginasthma.org/reports/',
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
            Text('Henüz ilaç eklemedin',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('İlk ilacını ekleyerek başla', style: AppTextStyles.small),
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
