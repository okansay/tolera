import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/references.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_top_bar.dart';

/// Citations screen — every health-related score, threshold, and action
/// plan template the app uses traces back to a published source. Apple
/// Guideline 1.4.1 requires this to be reachable from the app for any
/// medical-information feature.
///
/// We keep the page intentionally simple: section per topic, source name
/// + link in brand-blue. The list is the source of truth — if we add a
/// new clinical feature, the citation lands here too.
class ReferencesScreen extends StatelessWidget {
  const ReferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Bilimsel Kaynaklar',
              onBack: () => context.pop(),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
                      child: Text(
                        'AiTakip, alerjen immünoterapisi takibinde uluslararası kılavuzlardan '
                        've Türkçe geçerliliği gösterilmiş ölçeklerden yararlanır. '
                        'Kaynağa gitmek için satıra dokunun.',
                        style: AppTextStyles.small.copyWith(color: AppColors.ink2),
                      ),
                    ),
                    for (final sec in kRefSections)
                      _Section(
                        title: sec,
                        sources: [
                          for (final (i, r) in kMedRefs.indexed)
                            if (r.section == sec)
                              _Source(n: i + 1, title: r.title, detail: r.detail, url: r.url),
                        ],
                      ),
                    _Section(
                      title: 'Veri kaynakları',
                      sources: [
                        _Source(
                          n: kMedRefs.length + 1,
                          title: 'Open-Meteo Air Quality API (Copernicus CAMS)',
                          detail: 'Polen ve hava kalitesi tahminleri; yalnızca il/ilçe koordinatı kullanılır.',
                          url: 'https://open-meteo.com/en/docs/air-quality-api',
                        ),
                      ],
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

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.sources});

  final String title;
  final List<_Source> sources;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text(
              title.toUpperCase(),
              style: AppTextStyles.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.ink3,
              ),
            ),
          ),
          AppCard(
            padding: 0,
            radius: 16,
            child: Column(
              children: [
                for (var i = 0; i < sources.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 44,
                      color: AppColors.lineSoft,
                    ),
                  sources[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tek kaynak satırı — numara, başlık, künye ve kısa alan adı bağlantısı.
class _Source extends StatelessWidget {
  const _Source({
    required this.n,
    required this.title,
    required this.detail,
    required this.url,
  });

  final int n;
  final String title;
  final String detail;
  final String url;

  String get _host {
    final h = Uri.tryParse(url)?.host ?? url;
    return h.startsWith('www.') ? h.substring(4) : h;
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              child: Text(
                '$n',
                style: AppTextStyles.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink4,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.small.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.ink3,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.open_in_new_rounded,
                          size: 12, color: AppColors.brand),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _host,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brand,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
