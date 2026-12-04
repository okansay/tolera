import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/environment.dart';
import '../common/app_card.dart';
import '../common/app_pill.dart';

const pollenLevelLabels = ['Yok', 'Çok düşük', 'Düşük', 'Orta', 'Yüksek', 'Çok yüksek'];

Color pollenLevelColor(int v) {
  if (v >= 4) return AppColors.red;
  if (v >= 3) return AppColors.yellow;
  if (v >= 1) return AppColors.green;
  return AppColors.ink3;
}

const _days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

/// Ana sayfadaki polen kartı.
///
/// Dört durum ayrı gösterilir (eskiden hepsinde kart tamamen gizleniyordu):
///  • veri yok  → "Polen verisi alınamadı"
///  • mevsim dışı → "Önümüzdeki 4 günde ölçülebilir polen beklenmiyor"
///  • normal → tür bazında düzey + 4 günlük tahmin şeridi
class PollenMini extends StatelessWidget {
  const PollenMini({super.key, required this.pollen, this.location, this.onTap});

  final Pollen? pollen;
  final String? location;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = pollen;
    if (p == null || !p.dataAvailable) {
      return const PollenUnavailable(
        message: 'Bu konum için polen verisi şu an alınamadı. Biraz sonra tekrar dene.',
      );
    }
    final maxLevel = p.maxLevel;
    final maxColor = pollenLevelColor(maxLevel);

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  location == null ? '🌸 Polen Durumu' : '🌸 Polen · $location',
                  style: AppTextStyles.bodyBold,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppPill(
                text: p.inSeason ? 'En yüksek: ${pollenLevelLabels[maxLevel.clamp(0, 5)]}' : 'Mevsim dışı',
                background: (p.inSeason ? maxColor : AppColors.ink3).withValues(alpha: 0.15),
                color: p.inSeason ? maxColor : AppColors.ink2,
                size: PillSize.sm,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!p.inSeason)
            Text(
              'Bugün ve önümüzdeki 4 günde ölçülebilir polen beklenmiyor. '
              'Polen mevsimi başladığında burada tür bazında gösterilecek.',
              style: AppTextStyles.small.copyWith(color: AppColors.ink2),
            )
          else ...[
            for (final s in p.bySpecies)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(width: 96, child: Text(s.label, style: AppTextStyles.small)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: (s.level / 5).clamp(0, 1).toDouble(),
                          minHeight: 6,
                          backgroundColor: AppColors.line,
                          valueColor: AlwaysStoppedAnimation(pollenLevelColor(s.level)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 70,
                      child: Text(
                        pollenLevelLabels[s.level.clamp(0, 5)],
                        textAlign: TextAlign.right,
                        style: AppTextStyles.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          color: pollenLevelColor(s.level),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (p.forecast.isNotEmpty) ...[
              const SizedBox(height: 10),
              PollenForecastStrip(days: p.forecast),
            ],
          ],
          const SizedBox(height: 8),
          Text(
            'Kaynak: Copernicus CAMS modeli (tahmin), ilçe merkezi.',
            style: AppTextStyles.caption.copyWith(fontSize: 12, color: AppColors.ink3),
          ),
        ],
      ),
    );
  }
}

/// 4 günlük tahmin: her gün için en yüksek düzey ve baskın tür.
class PollenForecastStrip extends StatelessWidget {
  const PollenForecastStrip({super.key, required this.days});
  final List<PollenDay> days;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Row(
      children: [
        for (var i = 0; i < days.length && i < 4; i++) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: pollenLevelColor(days[i].maxLevel).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text(
                    _isSameDay(days[i].date, today) ? 'Bugün' : _days[days[i].date.weekday - 1],
                    style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pollenLevelLabels[days[i].maxLevel.clamp(0, 5)],
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption.copyWith(
                      color: pollenLevelColor(days[i].maxLevel),
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  if (days[i].topSpecies != null)
                    Text(
                      days[i].topSpecies!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
          if (i < days.length - 1 && i < 3) const SizedBox(width: 6),
        ],
      ],
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class PollenUnavailable extends StatelessWidget {
  const PollenUnavailable({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Text('🌸', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: AppTextStyles.small.copyWith(color: AppColors.ink2))),
        ],
      ),
    );
  }
}

/// Profilde geçerli il yoksa: kullanıcıyı ilini seçmeye yönlendirir.
class ChooseLocationCard extends StatelessWidget {
  const ChooseLocationCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      background: AppColors.yellowTint,
      onTap: () => context.push('/settings/profile'),
      child: Row(
        children: [
          const Text('📍', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Polen ve hava verisini doğru göstermek için profilinden ilini (ve '
              'istersen ilçeni) seç. Şimdilik İstanbul gösteriliyor.',
              style: AppTextStyles.small.copyWith(color: AppColors.ink),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
        ],
      ),
    );
  }
}
