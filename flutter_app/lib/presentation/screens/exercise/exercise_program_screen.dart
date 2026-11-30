import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/exercise_program.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../../domain/providers/peakflow_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';
import 'exercise_consent_screen.dart' show hasExerciseConsent;

/// Günlük, SIRALI egzersiz programı.
///
/// Adım N, ancak N-1 bugün tamamlandıysa açılır. Kilitli bir adıma
/// dokunmak hangi adımın önce bitmesi gerektiğini söyler.
class ExerciseProgramScreen extends ConsumerStatefulWidget {
  const ExerciseProgramScreen({super.key});

  @override
  ConsumerState<ExerciseProgramScreen> createState() => _ExerciseProgramScreenState();
}

class _ExerciseProgramScreenState extends ConsumerState<ExerciseProgramScreen>
    with WidgetsBindingObserver {
  NotifPrefs? _prefs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPrefs();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Gece yarısını geçen açık ekran yeni güne geçsin
    if (state == AppLifecycleState.resumed) {
      ref.read(exerciseTodayProvider.notifier).refresh();
    }
  }

  Future<void> _loadPrefs() async {
    final p = await NotificationService.readPrefs();
    if (mounted) setState(() => _prefs = p);
  }

  Future<void> _pickTime() async {
    final current = _prefs?.exerciseTime ?? NotificationService.defaultExerciseTime;
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 18,
        minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
      ),
      helpText: 'Günlük egzersiz hatırlatma saati',
      cancelText: 'Vazgeç',
      confirmText: 'Kaydet',
    );
    if (picked == null) return;
    await NotificationService.setExerciseTime(picked.hour, picked.minute);
    if (_prefs?.exercise == false) {
      await NotificationService.setPref(NotifPrefKey.exercise, true);
    }
    await _loadPrefs();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Her gün ${_prefs!.exerciseTime} için hatırlatma kuruldu')),
    );
  }

  /// Başlatma akışı: hekim onayı (bir kez) → günlük güvenlik kontrolü → adım.
  Future<void> _startFlow(int step) async {
    if (!await hasExerciseConsent(ref)) {
      if (!mounted) return;
      final ok = await context.push<bool>('/exercise/consent');
      if (ok != true || !mounted) return;
    }
    final p = ref.read(exerciseTodayProvider);
    if (!mounted) return;
    if (p.safety == null || !p.safetyPassed) {
      if (p.blockedToday) return; // kart üzerindeki "yeniden değerlendir" ile
      context.push('/exercise/check');
      return;
    }
    context.push('/exercise/step/$step');
  }

  void _open(ExerciseDayProgress p, ExerciseStep step) {
    if (p.blockedToday && !p.isDone(step.number)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('⛔ Bugünkü güvenlik kontrolüne göre egzersiz yapmaman önerildi.'),
        ));
      return;
    }
    if (!p.isUnlocked(step.number)) {
      final need = ExerciseProgram.byNumber(p.completed + 1);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(
            '🔒 Önce ${need.number}. egzersizi (${need.shortTitle}) tamamlamalısın.',
          ),
        ));
      return;
    }
    if (p.isDone(step.number)) {
      context.push('/exercise/step/${step.number}'); // tekrar izleme
      return;
    }
    _startFlow(step.number);
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(exerciseTodayProvider);
    final pef = ref.watch(latestPeakFlowProvider);
    final redZoneToday = pef.maybeWhen(
      data: (p) {
        if (p == null || p.zone != 'red') return false;
        final d = p.measuredAt.toLocal();
        final now = DateTime.now();
        return d.year == now.year && d.month == now.month && d.day == now.day;
      },
      orElse: () => false,
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Nefes ve Göğüs Egzersizleri',
              onBack: () => context.canPop() ? context.pop() : context.go('/home/dashboard'),
              trailing: GestureDetector(
                onTap: () => context.push('/exercise/history'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.brandSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Rapor',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brand,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.read(exerciseTodayProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  children: [
                    _TodayHeader(
                      progress: progress,
                      onStart: progress.nextStep == null || progress.blockedToday
                          ? null
                          : () => _startFlow(progress.nextStep!),
                    ),
                    if (progress.blockedToday) ...[
                      const SizedBox(height: 10),
                      _BlockedCard(
                        onRecheck: () => context.push('/exercise/check'),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _ReminderRow(prefs: _prefs, onTap: _pickTime),
                    if (redZoneToday) ...[
                      const SizedBox(height: 10),
                      const _RedZoneWarning(),
                    ],
                    const SizedBox(height: 10),
                    const _SafetyNote(),
                    const SizedBox(height: 16),
                    const AppSectionHeader(title: 'Program — sırayla yap'),
                    for (final step in ExerciseProgram.steps) ...[
                      _StepTile(
                        step: step,
                        done: progress.isDone(step.number),
                        current: progress.nextStep == step.number,
                        locked: !progress.isUnlocked(step.number) ||
                            (progress.blockedToday && !progress.isDone(step.number)),
                        onTap: () => _open(progress, step),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 4),
                    const MedicalDisclaimer(),
                    const CitationFooter(
                      label: 'Macêdo TMF ve ark. Breathing exercises for children with '
                          'asthma. Cochrane Database Syst Rev. 2016;4:CD011017',
                      url: 'https://doi.org/10.1002/14651858.CD011017.pub2',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.progress, required this.onStart});

  final ExerciseDayProgress progress;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final done = progress.isComplete;
    final next = progress.nextStep;
    final String title;
    final String sub;
    if (progress.blockedToday && !done) {
      title = 'Bugün egzersize ara verildi';
      sub = 'Güvenlik kontrolüne göre bugün egzersiz önerilmiyor.';
    } else if (done) {
      title = 'Bugünkü program tamam! 🎉';
      sub = 'Harika iş çıkardın. Yarın aynı saatte görüşürüz.';
    } else if (progress.completed == 0) {
      title = 'Bugünkü programın hazır';
      sub = '7 egzersiz · yaklaşık ${ExerciseProgram.approxMinutes} dakika · sırayla';
    } else {
      title = '$next. egzersizden devam et';
      sub = '${progress.completed} / ${ExerciseProgram.total} tamamlandı — böyle devam!';
    }
    return AppCard(
      background: done ? AppColors.greenTint : AppColors.brandTint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ProgressRing(
                value: progress.completed / ExerciseProgram.total,
                label: '${progress.completed}/${ExerciseProgram.total}',
                color: done ? AppColors.green : AppColors.brand,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.subtitle.copyWith(fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(sub, style: AppTextStyles.caption),
                  ],
                ),
              ),
            ],
          ),
          if (!done && !progress.blockedToday) ...[
            const SizedBox(height: 14),
            AppButton(
              label: progress.completed == 0
                  ? 'Programa başla'
                  : '$next. egzersize geç',
              full: true,
              size: AppButtonSize.lg,
              onPressed: onStart,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value, required this.label, required this.color});
  final double value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 64,
      child: CustomPaint(
        painter: _RingPainter(value, color),
        child: Center(
          child: Text(
            label,
            style: AppTextStyles.bodyBold.copyWith(color: color, fontSize: 15),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color);
  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bg = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas.drawArc(rect.deflate(4), 0, math.pi * 2, false, bg);
    if (value > 0) {
      canvas.drawArc(
        rect.deflate(4),
        -math.pi / 2,
        math.pi * 2 * value.clamp(0, 1),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value || old.color != color;
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.prefs, required this.onTap});
  final NotifPrefs? prefs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      // Tarayıcıda yerel bildirim yok — yanıltıcı saat göstermeyelim.
      return AppCard(
        padding: 12,
        child: Row(
          children: [
            const Text('🔔', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Günlük egzersiz hatırlatması mobil uygulamada çalışır. '
                'Web sürümünde ilerlemen hesabına kaydedilir.',
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
      );
    }
    final on = prefs?.exercise ?? true;
    final time = prefs?.exerciseTime ?? NotificationService.defaultExerciseTime;
    return AppCard(
      onTap: onTap,
      padding: 12,
      child: Row(
        children: [
          const Text('🔔', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Günlük hatırlatma', style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                Text(
                  on ? 'Her gün $time — program bittiyse o gün sessiz kalır' : 'Kapalı — açmak için dokun',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          AppPill(
            text: on ? time : 'Kapalı',
            background: on ? AppColors.brandSoft : AppColors.bgAlt,
            color: on ? AppColors.brand : AppColors.ink3,
            size: PillSize.sm,
          ),
        ],
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.yellowTint,
        border: Border.all(color: AppColors.yellowSoft),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'Bu egzersizleri hekimine danışmadan ve onayını almadan yapma. '
        'Hışıltı, belirgin nefes darlığı, göğüs ağrısı ya da baş dönmesi olursa '
        'egzersizi bırak; kurtarıcı ilacını kullan ve aksiyon planına uy. Atak '
        'sırasında egzersiz yapma. Program, hekiminin önerdiği tedavinin yerine '
        'geçmez.',
        style: AppTextStyles.small.copyWith(color: AppColors.ink2),
      ),
    );
  }
}

class _RedZoneWarning extends StatelessWidget {
  const _RedZoneWarning();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      background: AppColors.redTint,
      onTap: () => context.push('/action-plan'),
      padding: 12,
      child: Row(
        children: [
          const Text('⚠️', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Bugünkü peak flow ölçümün kırmızı bölgede. Egzersiz yerine aksiyon '
              'planındaki adımları uygula ve hekimine başvur.',
              style: AppTextStyles.small.copyWith(color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.step,
    required this.done,
    required this.current,
    required this.locked,
    required this.onTap,
  });

  final ExerciseStep step;
  final bool done;
  final bool current;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color badgeBg;
    final Widget badge;
    if (done) {
      badgeBg = AppColors.green;
      badge = const Icon(Icons.check_rounded, color: Colors.white, size: 22);
    } else if (current && !locked) {
      badgeBg = AppColors.brand;
      badge = Text('${step.number}',
          style: AppTextStyles.bodyBold.copyWith(color: Colors.white, fontSize: 16));
    } else {
      badgeBg = AppColors.bgAlt;
      badge = const Icon(Icons.lock_rounded, color: AppColors.ink4, size: 18);
    }
    return Opacity(
      opacity: locked ? 0.6 : 1,
      child: AppCard(
        onTap: onTap,
        padding: 12,
        background: current ? AppColors.card : null,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: badgeBg, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: badge,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${step.number}. ${step.category.label}',
                    style: AppTextStyles.caption.copyWith(
                      color: current ? AppColors.brand : AppColors.ink3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(step.title, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      AppPill(
                        text: step.dosageLabel,
                        background: AppColors.bgAlt,
                        color: AppColors.ink2,
                        size: PillSize.sm,
                      ),
                      if (done) ...[
                        const SizedBox(width: 6),
                        const AppPill(
                          text: 'Bitti',
                          background: AppColors.greenSoft,
                          color: AppColors.green,
                          size: PillSize.sm,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              locked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
              color: AppColors.ink4,
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockedCard extends StatelessWidget {
  const _BlockedCard({required this.onRecheck});
  final VoidCallback onRecheck;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      background: AppColors.redTint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('⛔ Bugün egzersize ara ver',
              style: AppTextStyles.subtitle.copyWith(color: AppColors.red, fontSize: 16)),
          const SizedBox(height: 6),
          Text(
            'Güvenlik kontrolünde belirti bildirdin ya da peak flow kırmızı bölgede. '
            'Aksiyon planını uygula. Bu gün raporda “güvenlik nedeniyle yapılmadı” '
            'olarak görünür ve uyum oranını düşürmez.',
            style: AppTextStyles.small.copyWith(color: AppColors.ink),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Aksiyon planı',
                  variant: AppButtonVariant.danger,
                  full: true,
                  onPressed: () => context.push('/action-plan'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: 'Tekrar kontrol',
                  variant: AppButtonVariant.ghost,
                  full: true,
                  onPressed: onRecheck,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Belirtilerin tamamen geçtiyse daha sonra yeniden değerlendirebilirsin.',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}
