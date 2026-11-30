import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/exercise_program.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_segmented.dart';
import '../../widgets/common/app_top_bar.dart';

/// Egzersiz uyum raporu — hangi gün yapıldı, yarım kaldı, yapılmadı.
class ExerciseHistoryScreen extends ConsumerStatefulWidget {
  const ExerciseHistoryScreen({super.key});

  @override
  ConsumerState<ExerciseHistoryScreen> createState() => _ExerciseHistoryScreenState();
}

class _ExerciseHistoryScreenState extends ConsumerState<ExerciseHistoryScreen> {
  static const _ranges = <(String, int)>[('7 gün', 7), ('30 gün', 30), ('90 gün', 90)];
  int _rangeIdx = 1;

  @override
  Widget build(BuildContext context) {
    final days = _ranges[_rangeIdx].$2;
    final stats = ref.watch(exerciseStatsProvider(days));
    final today = ref.watch(exerciseTodayProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Egzersiz Raporu', onBack: () => context.pop()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: AppSegmented(
                options: [for (final r in _ranges) r.$1],
                selected: _rangeIdx,
                onChanged: (i) => setState(() => _rangeIdx = i),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(exerciseStatsProvider(days)),
                child: stats.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, __) => _Offline(today: today),
                  data: (s) => s == null ? _Offline(today: today) : _Body(stats: s),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.stats});
  final ExerciseStats stats;

  @override
  Widget build(BuildContext context) {
    final list = stats.days
        .where((d) => d.status != 'untracked')
        .toList()
        .reversed
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            _Tile(
              value: '%${stats.adherencePct.toStringAsFixed(stats.adherencePct % 1 == 0 ? 0 : 1)}',
              label: 'Uyum',
              color: stats.adherencePct >= 80
                  ? AppColors.green
                  : stats.adherencePct >= 50
                      ? AppColors.yellow
                      : AppColors.red,
            ),
            _Tile(
              value: '${stats.daysComplete}',
              label: 'Tamamlanan gün',
              color: AppColors.brand,
            ),
            _Tile(
              value: '${stats.currentStreak} gün',
              label: 'Güncel seri',
              color: AppColors.green,
            ),
            _Tile(
              value: '${stats.longestStreak} gün',
              label: 'En uzun seri',
              color: AppColors.lavender,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Yarım kalan: ${stats.daysPartial} gün · Yapılmayan: ${stats.daysMissed} gün · '
          '${stats.daysBlocked > 0 ? 'Güvenlik nedeniyle ara: ${stats.daysBlocked} gün · ' : ''}'
          'Toplam süre: ${stats.totalMinutes} dk',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 16),
        const AppSectionHeader(title: 'Takvim'),
        AppCard(child: _Calendar(days: stats.days)),
        const SizedBox(height: 8),
        const _Legend(),
        const SizedBox(height: 16),
        const AppSectionHeader(title: 'Günlük kayıt'),
        AppCard(
          padding: 4,
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++)
                _DayRow(day: list[i], last: i == list.length - 1),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Bu aralıkta kayıt yok.', style: AppTextStyles.small),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppButton(
          label: 'Hekime rapor gönder',
          variant: AppButtonVariant.ghost,
          full: true,
          onPressed: () => context.push('/reports/send'),
        ),
      ],
    );
  }
}

Color _statusColor(String s) => switch (s) {
      'complete' => AppColors.green,
      'partial' => AppColors.yellow,
      'missed' => AppColors.red,
      'blocked' => AppColors.lavender,
      _ => AppColors.line,
    };

String _statusLabel(String s) => switch (s) {
      'complete' => 'Tamamlandı',
      'partial' => 'Yarım kaldı',
      'missed' => 'Yapılmadı',
      'blocked' => 'Güvenlik: ara',
      'pending' => 'Bugün',
      _ => '—',
    };

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(value, style: AppTextStyles.title.copyWith(color: color, fontSize: 22)),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.days});
  final List<ExerciseDayStat> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    const names = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    final lead = days.first.date.weekday - 1; // Pazartesi başlangıçlı
    final cells = <ExerciseDayStat?>[...List.filled(lead, null), ...days];
    return Column(
      children: [
        Row(
          children: [
            for (final n in names)
              Expanded(
                child: Center(child: Text(n, style: AppTextStyles.caption)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          children: [
            for (final d in cells)
              if (d == null)
                const SizedBox.shrink()
              else
                Tooltip(
                  message: '${d.date.day}.${d.date.month} · ${_statusLabel(d.status)}'
                      ' (${d.stepsCompleted}/${d.totalSteps})',
                  child: Container(
                    decoration: BoxDecoration(
                      color: d.status == 'pending' || d.status == 'untracked'
                          ? Colors.transparent
                          : _statusColor(d.status).withValues(alpha: d.status == 'partial' ? 0.55 : 0.85),
                      borderRadius: BorderRadius.circular(8),
                      border: d.status == 'pending'
                          ? Border.all(color: AppColors.brand, width: 1.5)
                          : d.status == 'untracked'
                              ? Border.all(color: AppColors.lineSoft)
                              : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${d.date.day}',
                      style: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: d.status == 'complete' || d.status == 'missed'
                            ? Colors.white
                            : AppColors.ink2,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 4),
            Text(t, style: AppTextStyles.caption),
          ],
        );
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        item(AppColors.green, 'Tamamlandı'),
        item(AppColors.yellow.withValues(alpha: 0.6), 'Yarım kaldı'),
        item(AppColors.red, 'Yapılmadı'),
        item(AppColors.lavender, 'Güvenlik nedeniyle ara'),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.last});
  final ExerciseDayStat day;
  final bool last;

  static const _months = [
    'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
  ];
  static const _days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  @override
  Widget build(BuildContext context) {
    final d = day.date;
    final color = day.status == 'pending' ? AppColors.brand : _statusColor(day.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: last ? BorderSide.none : const BorderSide(color: AppColors.lineSoft),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              '${d.day} ${_months[d.month - 1]} ${_days[d.weekday - 1]}',
              style: AppTextStyles.bodyBold.copyWith(fontSize: 14),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: day.stepsCompleted / day.totalSteps,
                minHeight: 6,
                backgroundColor: AppColors.lineSoft,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          AppPill(
            text: '${day.stepsCompleted}/${day.totalSteps} · ${_statusLabel(day.status)}',
            background: color.withValues(alpha: 0.12),
            color: color == AppColors.line ? AppColors.ink3 : color,
            size: PillSize.sm,
          ),
        ],
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline({required this.today});
  final ExerciseDayProgress today;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Rapor şu an yüklenemedi', style: AppTextStyles.subtitle),
              const SizedBox(height: 6),
              Text(
                'İnternet bağlantını kontrol et. Bugünkü ilerlemen cihazında kayıtlı: '
                '${today.completed}/${ExerciseProgram.total} egzersiz. Bağlantı gelince '
                'otomatik olarak gönderilecek.',
                style: AppTextStyles.small,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
