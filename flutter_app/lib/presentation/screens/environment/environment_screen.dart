import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/references.dart';
import '../../widgets/common/citation_footer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/environment.dart';
import '../../../domain/providers/environment_provider.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/dashboard/pollen_mini.dart';

class EnvironmentScreen extends ConsumerWidget {
  const EnvironmentScreen({super.key, this.city});

  /// Optional override — when null, the screen uses the user's profile
  /// city (same logic as the dashboard's mini-card). Passing an explicit
  /// value lets us reuse the screen for child profiles or future
  /// "travel mode" overrides without rewiring the route.
  final String? city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);
    final EnvLocation loc = profileAsync.maybeWhen(
      data: (p) => (provinceCode: p?.provinceCode, district: p?.district),
      orElse: () => (provinceCode: null, district: null),
    );
    final env = ref.watch(environmentProvider(loc));
    final String resolvedCity = city ?? env.maybeWhen(data: (s) => s?.city ?? '', orElse: () => '');

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Çevre & Hava',
              subtitle: resolvedCity,
              onBack: () => context.pop(),
            ),
            Expanded(
              child: env.when(
                data: (s) {
                  if (s == null) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Çevre verisi alınamadı.',
                          style: AppTextStyles.small,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (s.air != null) _AqiHero(air: s.air!),
                        const SizedBox(height: 16),
                        if (s.weather != null) ...[
                          const AppSectionHeader(title: 'Hava Durumu'),
                          AppCard(
                            child: _WeatherGrid(weather: s.weather!),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (!s.locationResolved) ...[
                          const ChooseLocationCard(),
                          const SizedBox(height: 16),
                        ],
                        const AppSectionHeader(title: 'Polen'),
                        PollenMini(pollen: s.pollen),
                        const SizedBox(height: 16),
                        AppCard(
                          background: switch (s.riskLevel) {
                            'high' => AppColors.redSoft,
                            'moderate' => AppColors.yellowSoft,
                            _ => AppColors.greenSoft,
                          },
                          child: Row(
                            children: [
                              AppIcons.alert(
                                24,
                                switch (s.riskLevel) {
                                  'high' => AppColors.red,
                                  'moderate' => AppColors.yellow,
                                  _ => AppColors.green,
                                },
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Alerji riski: ${switch (s.riskLevel) {
                                        'high' => 'Yüksek',
                                        'moderate' => 'Orta',
                                        _ => 'Düşük',
                                      }}',
                                      style: AppTextStyles.bodyBold,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(s.advice, style: AppTextStyles.small),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Citations(ScreenRefs.environment, extra: [
                          ('Polen ve hava kalitesi verisi: Open-Meteo / Copernicus CAMS', 'https://open-meteo.com/en/docs/air-quality-api'),
                        ]),
                      ],
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Hata: $e', style: AppTextStyles.small)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AqiHero extends StatelessWidget {
  const _AqiHero({required this.air});
  final AirQuality air;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (air.category) {
      'good' => (AppColors.green, 'İYİ'),
      'moderate' => (AppColors.yellow, 'ORTA'),
      'unhealthy_sensitive' => (AppColors.peach, 'HASSAS GRUP'),
      'unhealthy' => (AppColors.red, 'KÖTÜ'),
      'very_unhealthy' => (AppColors.red, 'ÇOK KÖTÜ'),
      _ => (AppColors.red, 'TEHLİKELİ'),
    };
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0.32)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppPill(text: label, background: Colors.white, color: color, size: PillSize.sm),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${air.aqi}',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 64,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  letterSpacing: -2,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('AQI', style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink2)),
              ),
            ],
          ),
          if (air.pm25 != null || air.pm10 != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (air.pm25 != null)
                  Expanded(child: _PollutantCell(label: 'PM2.5', value: '${air.pm25!.toStringAsFixed(0)} µg/m³')),
                if (air.pm10 != null) ...[
                  const SizedBox(width: 8),
                  Expanded(child: _PollutantCell(label: 'PM10', value: '${air.pm10!.toStringAsFixed(0)} µg/m³')),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PollutantCell extends StatelessWidget {
  const _PollutantCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.caption.copyWith(fontSize: 12)),
          Text(value, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
        ],
      ),
    );
  }
}

class _WeatherGrid extends StatelessWidget {
  const _WeatherGrid({required this.weather});
  final Weather weather;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 16,
      mainAxisSpacing: 12,
      childAspectRatio: 3.0,
      children: [
        _StatRow(icon: AppIcons.sun, label: 'Sıcaklık', value: '${weather.temperatureC.round()}°C', sub: weather.feelsLikeC != null ? 'His ${weather.feelsLikeC!.round()}°' : null),
        _StatRow(icon: AppIcons.drop, label: 'Nem', value: '%${weather.humidityPct}'),
        _StatRow(icon: AppIcons.wind, label: 'Rüzgar', value: '${weather.windKmh.round()} km/h', sub: weather.windDirection),
        if (weather.cloudCoverPct != null)
          _StatRow(icon: AppIcons.cloud, label: 'Bulut', value: '%${weather.cloudCoverPct}'),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.icon, required this.label, required this.value, this.sub});
  final Widget Function(double, Color) icon;
  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: AppColors.bgAlt, borderRadius: BorderRadius.circular(12)),
          child: icon(20, AppColors.brand),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label.toUpperCase(), style: AppTextStyles.caption.copyWith(fontSize: 12.5)),
              Text(value, style: AppTextStyles.bodyBold.copyWith(fontSize: 17)),
              if (sub != null) Text(sub!, style: AppTextStyles.caption.copyWith(fontSize: 12.5)),
            ],
          ),
        ),
      ],
    );
  }
}

