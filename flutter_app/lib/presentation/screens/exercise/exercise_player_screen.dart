import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/haptics.dart';
import '../../../core/platform/voice_coach.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/exercise_program.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/exercise/exercise_animation.dart';
import '../../widgets/exercise/kid_rig.dart' show KidLook;

/// Test/QA için hızlandırma: `--dart-define=EXERCISE_SPEED=10`
/// (yalnızca debug derlemede etkili).
const _debugSpeed = int.fromEnvironment('EXERCISE_SPEED', defaultValue: 1);
double get _speed => kDebugMode ? _debugSpeed.toDouble() : 1.0;

enum _Mode { preview, running, paused, finished }

class ExercisePlayerScreen extends ConsumerStatefulWidget {
  const ExercisePlayerScreen({super.key, required this.number});
  final int number;

  @override
  ConsumerState<ExercisePlayerScreen> createState() => _ExercisePlayerScreenState();
}

class _ExercisePlayerScreenState extends ConsumerState<ExercisePlayerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final ExerciseStep _step = ExerciseProgram.byNumber(widget.number);
  late final List<TimelineSegment> _timeline = _step.buildTimeline();
  late final double _total = _timeline.isEmpty ? 0 : _timeline.last.end;
  late final List<TimelineSegment> _previewLoop =
      _timeline.where((s) => s.set == 1 && s.rep == 1 && !s.isRest).toList();

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  double _clock = 0; // serbest akan süre (süsler + önizleme)
  double _elapsed = 0; // egzersizde geçen aktif süre
  _Mode _mode = _Mode.preview;
  int _segIndex = 0;
  bool _showHowTo = true;

  /// Bu adım bugün zaten bitmişse tekrar izleme modu (kayıt yapılmaz).
  late final bool _review;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _review = ref.read(exerciseTodayProvider).isDone(widget.number);
    _ticker = createTicker(_onTick)..start();
    // ignore: discarded_futures
    _voice.init();
  }

  final VoiceCoach _voice = VoiceCoach.instance;

  /// Şu anki fazın yönergesini sesli okur.
  void _speakCurrent() {
    if (_timeline.isEmpty) return;
    // ignore: discarded_futures
    _voice.say(_timeline[_segIndex].phase.cue);
  }

  void _pause() {
    setState(() => _mode = _Mode.paused);
    // ignore: discarded_futures
    _voice.stop();
  }

  void _resume() {
    setState(() => _mode = _Mode.running);
    _speakCurrent();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    // ignore: discarded_futures
    _voice.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _mode == _Mode.running) {
      _pause();
    }
  }

  void _onTick(Duration now) {
    final dt = ((now - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _lastTick = now;
    setState(() {
      _clock += dt;
      if (_mode != _Mode.running) return;
      _elapsed += dt * _speed;
      if (_elapsed >= _total) {
        _elapsed = _total;
        _finish();
        return;
      }
      final idx = _indexAt(_elapsed);
      if (idx != _segIndex) {
        _segIndex = idx;
        final seg = _timeline[idx];
        if (seg.isRest || seg.phaseIndex == 0) {
          Haptics.medium();
        } else {
          Haptics.light();
        }
        _speakCurrent();
      }
    });
  }

  int _indexAt(double t) {
    var i = _segIndex.clamp(0, _timeline.length - 1);
    while (i < _timeline.length - 1 && t >= _timeline[i].end) {
      i++;
    }
    while (i > 0 && t < _timeline[i].start) {
      i--;
    }
    return i;
  }

  void _start() {
    if (!_review) ref.read(exerciseTodayProvider.notifier).markStarted();
    setState(() {
      _mode = _Mode.running;
      _showHowTo = false;
    });
    Haptics.medium();
    _speakCurrent();
  }

  void _restart() {
    setState(() {
      _elapsed = 0;
      _segIndex = 0;
      _mode = _Mode.running;
    });
    // ignore: discarded_futures
    _voice.stop().then((_) => _speakCurrent());
  }

  void _finish() {
    _mode = _Mode.finished;
    Haptics.heavy();
    // ignore: discarded_futures
    _voice.sayDone();
    if (!_review) {
      // ignore: discarded_futures
      ref
          .read(exerciseTodayProvider.notifier)
          .completeStep(widget.number, _total.round());
    }
  }

  Future<bool> _confirmLeave() async {
    if (_mode != _Mode.running && _mode != _Mode.paused) return true;
    if (_review) return true;
    _pause();
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Egzersizden çıkılsın mı?'),
        content: const Text(
          'Bu egzersiz tamamlanmadı. Çıkarsan bir dahaki sefere baştan başlar ve '
          'sonraki egzersiz kilitli kalır.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Devam et'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Çık'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _back() async {
    if (await _confirmLeave() && mounted) context.pop();
  }

  void _goNext() {
    if (widget.number >= ExerciseProgram.total) {
      context.pushReplacement('/exercise/done');
    } else {
      context.pushReplacement('/exercise/step/${widget.number + 1}');
    }
  }

  // ── Görünüm ─────────────────────────────────────────────────────────

  (TimelineSegment, double) _currentFrame() {
    if (_mode == _Mode.preview) {
      final loopLen = _previewLoop.fold(0.0, (a, s) => a + s.seconds);
      // Önizleme biraz daha yavaş: çocuk hareketi izleyebilsin
      final t = (_clock * 0.9) % loopLen;
      var acc = 0.0;
      for (final s in _previewLoop) {
        if (t < acc + s.seconds) return (s, (t - acc) / s.seconds);
        acc += s.seconds;
      }
      return (_previewLoop.last, 1);
    }
    if (_mode == _Mode.finished) {
      final last = _timeline.last;
      return (last, 1);
    }
    final seg = _timeline[_segIndex];
    return (seg, ((_elapsed - seg.start) / seg.seconds).clamp(0.0, 1.0));
  }

  String _fmt(double seconds) {
    final s = seconds.ceil();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(exerciseTodayProvider);
    if (!progress.isUnlocked(widget.number)) {
      return _LockedView(number: widget.number, next: progress.nextStep ?? 1);
    }
    // Günlük güvenlik kontrolü geçilmeden (tekrar izleme hariç) başlatılamaz
    if (!_review && !progress.safetyPassed && progress.loadedOnce) {
      return _NeedsCheckView(blocked: progress.blockedToday);
    }

    final (seg, t) = _currentFrame();
    final finished = _mode == _Mode.finished;

    return PopScope(
      canPop: _mode == _Mode.preview || _mode == _Mode.finished || _review,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) context.pop();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(
                title: '${_step.number}. ${_step.shortTitle}',
                subtitle: _review ? 'Tekrar izleme — bugün tamamlandı' : _step.category.label,
                onBack: _back,
                trailing: ValueListenableBuilder<bool>(
                  valueListenable: _voice.enabled,
                  builder: (context, on, _) => IconButton(
                    tooltip: on ? 'Sesli yönergeyi kapat' : 'Sesli yönergeyi aç',
                    icon: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                        color: on ? AppColors.brand : AppColors.ink3),
                    onPressed: () {
                      // ignore: discarded_futures
                      _voice.setEnabled(!on);
                      if (!on && _mode == _Mode.running) _speakCurrent();
                    },
                  ),
                ),
              ),
              _StepDots(current: widget.number, done: progress.completed),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  children: [
                    AppCard(
                      padding: 8,
                      child: Column(
                        children: [
                          ExerciseAnimation(
                            step: _step,
                            segment: seg,
                            t: t,
                            clock: _clock,
                            look: (ref.watch(profileProvider).valueOrNull?.isGirl ?? false)
                                ? KidLook.girl
                                : KidLook.boy,
                          ),
                          if (_mode == _Mode.preview)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 6),
                              child: Text('Önizleme — önce nasıl yapıldığını izle',
                                  style: AppTextStyles.caption),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (finished)
                      _FinishedBanner(step: _step, review: _review)
                    else ...[
                      Text(
                        _mode == _Mode.preview ? _step.title : seg.phase.cue,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.title.copyWith(
                          fontSize: _mode == _Mode.preview ? 18 : 22,
                          color: seg.isRest ? AppColors.green : AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _Counters(
                        step: _step,
                        seg: seg,
                        mode: _mode,
                        remaining: _total - _elapsed,
                        restRemaining: seg.isRest ? seg.end - _elapsed : null,
                        fmt: _fmt,
                      ),
                    ],
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: _total == 0 ? 0 : _elapsed / _total,
                        minHeight: 8,
                        backgroundColor: AppColors.lineSoft,
                        color: finished ? AppColors.green : AppColors.brand,
                      ),
                    ),
                    if (_step.equipment != null && _mode == _Mode.preview) ...[
                      const SizedBox(height: 12),
                      _InfoChip(icon: '🧰', text: 'Hazırla: ${_step.equipment}'),
                    ],
                    const SizedBox(height: 12),
                    _HowTo(
                      step: _step,
                      expanded: _showHowTo,
                      onToggle: () => setState(() => _showHowTo = !_showHowTo),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: _buttons(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons() {
    switch (_mode) {
      case _Mode.preview:
        return AppButton(
          label: _step.isTimed ? 'Başla (${_step.totalSeconds! ~/ 60} dk)' : 'Başla',
          full: true,
          size: AppButtonSize.lg,
          onPressed: _start,
        );
      case _Mode.running:
        return AppButton(
          label: 'Duraklat',
          variant: AppButtonVariant.neutral,
          full: true,
          size: AppButtonSize.lg,
          onPressed: _pause,
        );
      case _Mode.paused:
        return Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Baştan',
                variant: AppButtonVariant.ghost,
                full: true,
                size: AppButtonSize.lg,
                onPressed: _restart,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: AppButton(
                label: 'Devam et',
                full: true,
                size: AppButtonSize.lg,
                onPressed: _resume,
              ),
            ),
          ],
        );
      case _Mode.finished:
        if (_review) {
          return AppButton(
            label: 'Programa dön',
            full: true,
            size: AppButtonSize.lg,
            onPressed: () => context.pop(),
          );
        }
        final last = widget.number >= ExerciseProgram.total;
        final next = last ? null : ExerciseProgram.byNumber(widget.number + 1);
        return AppButton(
          label: last ? 'Programı bitir 🎉' : 'Sıradaki: ${next!.shortTitle} →',
          full: true,
          size: AppButtonSize.lg,
          onPressed: _goNext,
        );
    }
  }
}

class _Counters extends StatelessWidget {
  const _Counters({
    required this.step,
    required this.seg,
    required this.mode,
    required this.remaining,
    required this.restRemaining,
    required this.fmt,
  });

  final ExerciseStep step;
  final TimelineSegment seg;
  final _Mode mode;
  final double remaining;
  final double? restRemaining;
  final String Function(double) fmt;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    if (mode == _Mode.preview) {
      chips.add(_InfoChip(icon: '⏱', text: step.dosageLabel));
    } else if (restRemaining != null) {
      chips.add(_InfoChip(icon: '🌿', text: 'Dinlenme ${fmt(restRemaining!)}'));
      chips.add(_InfoChip(icon: '➡️', text: 'Sırada ${seg.set + 1}. set'));
    } else if (step.isTimed) {
      chips.add(_InfoChip(icon: '⏱', text: '${fmt(remaining)} kaldı', strong: true));
      chips.add(_InfoChip(icon: '🌬️', text: '${seg.rep}. nefes'));
    } else {
      if (step.sets > 1) chips.add(_InfoChip(icon: '🔁', text: 'Set ${seg.set}/${step.sets}'));
      chips.add(_InfoChip(icon: '✋', text: 'Tekrar ${seg.rep}/${step.reps}', strong: true));
    }
    if (mode == _Mode.paused) {
      chips.add(const _InfoChip(icon: '⏸', text: 'Duraklatıldı'));
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: chips,
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text, this.strong = false});
  final String icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: strong ? AppColors.brandSoft : AppColors.bgAlt,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$icon  $text',
        style: AppTextStyles.bodyBold.copyWith(
          fontSize: 14,
          color: strong ? AppColors.brand : AppColors.ink2,
        ),
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo({required this.step, required this.expanded, required this.onToggle});
  final ExerciseStep step;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                const Expanded(
                  child: Text('Nasıl yapılır?', style: AppTextStyles.bodyBold),
                ),
                Icon(
                  expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: AppColors.ink3,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < step.howTo.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(right: 10, top: 1),
                      decoration: const BoxDecoration(
                        color: AppColors.brandSoft,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text('${i + 1}',
                          style: AppTextStyles.caption.copyWith(
                              color: AppColors.brand, fontWeight: FontWeight.w800)),
                    ),
                    Expanded(child: Text(step.howTo[i], style: AppTextStyles.body)),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Text(step.description, style: AppTextStyles.small.copyWith(color: AppColors.ink2)),
          ],
        ],
      ),
    );
  }
}

class _FinishedBanner extends StatelessWidget {
  const _FinishedBanner({required this.step, required this.review});
  final ExerciseStep step;
  final bool review;

  @override
  Widget build(BuildContext context) {
    final last = step.number >= ExerciseProgram.total;
    return Column(
      children: [
        Text(
          review ? 'İzleme bitti 👏' : (last ? 'Son egzersiz de tamam! 🏆' : 'Süpersin! ✅'),
          style: AppTextStyles.title.copyWith(fontSize: 22, color: AppColors.green),
        ),
        const SizedBox(height: 4),
        Text(
          review
              ? 'Bu egzersiz bugün zaten tamamlanmıştı.'
              : last
                  ? 'Bugünkü 7 egzersizin hepsini sırayla bitirdin.'
                  : '${step.number}. egzersiz bitti — sıradaki egzersizin kilidi açıldı.',
          textAlign: TextAlign.center,
          style: AppTextStyles.small,
        ),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.current, required this.done});
  final int current;
  final int done;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 1; i <= ExerciseProgram.total; i++) ...[
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i <= done
                      ? AppColors.green
                      : i == current
                          ? AppColors.brand
                          : AppColors.lineSoft,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            if (i < ExerciseProgram.total) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

class _LockedView extends StatelessWidget {
  const _LockedView({required this.number, required this.next});
  final int number;
  final int next;

  @override
  Widget build(BuildContext context) {
    final need = ExerciseProgram.byNumber(next);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Egzersiz kilitli', onBack: () => context.pop()),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🔒', style: TextStyle(fontSize: 56)),
                    const SizedBox(height: 12),
                    Text('$number. egzersiz henüz açılmadı', style: AppTextStyles.title),
                    const SizedBox(height: 8),
                    Text(
                      'Program sırayla yapılır. Önce ${need.number}. egzersizi '
                      '(${need.shortTitle}) tamamla.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      label: '${need.number}. egzersize git',
                      size: AppButtonSize.lg,
                      onPressed: () => context.pushReplacement('/exercise/step/${need.number}'),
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

class _NeedsCheckView extends StatelessWidget {
  const _NeedsCheckView({required this.blocked});
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Önce güvenlik kontrolü', onBack: () => context.pop()),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(blocked ? '⛔' : '🩺', style: const TextStyle(fontSize: 56)),
                    const SizedBox(height: 12),
                    Text(
                      blocked ? 'Bugün egzersize ara ver' : 'Bugünkü kontrol yapılmadı',
                      style: AppTextStyles.title,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      blocked
                          ? 'Güvenlik kontrolüne göre bugün egzersiz yapmaman önerildi.'
                          : 'Egzersize başlamadan önce 3 kısa soruyu cevapla.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      label: blocked ? 'Programa dön' : 'Kontrolü yap',
                      size: AppButtonSize.lg,
                      onPressed: () => blocked
                          ? context.pop()
                          : context.pushReplacement('/exercise/check'),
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
