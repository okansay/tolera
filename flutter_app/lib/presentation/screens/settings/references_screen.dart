import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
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
                    _Section(
                      title: 'İmmünoterapi kılavuzları',
                      sources: [
                        _Source(
                          n: 1,
                          title: 'EAACI Guidelines on Allergen Immunotherapy: Allergic rhinoconjunctivitis',
                          detail: 'Roberts G ve ark. Allergy 2018;73:765-98. Endikasyon, süre ve takip önerileri.',
                          url: 'https://doi.org/10.1111/all.13317',
                        ),
                        _Source(
                          n: 2,
                          title: 'EAACI Guidelines on Allergen Immunotherapy: Hymenoptera venom allergy',
                          detail: 'Sturm GJ ve ark. Allergy 2018;73:744-64. Venom immünoterapisi, süre ve otoenjektör önerileri.',
                          url: 'https://doi.org/10.1111/all.13262',
                        ),
                        _Source(
                          n: 3,
                          title: '2019 ARIA Care pathways for allergen immunotherapy',
                          detail: 'Bousquet J ve ark. Allergy 2019;74:2087-102. Tedavi uyumu ve izlem yolları.',
                          url: 'https://doi.org/10.1111/all.13805',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Günlük semptom–ilaç skoru',
                      sources: [
                        _Source(
                          n: 4,
                          title: 'EAACI Position Paper: AİT çalışmalarında klinik sonlanım noktaları (CSMS)',
                          detail: 'Pfaar O ve ark. Allergy 2014;69:854-67. Günlük belirti (dSS) ve ilaç (dMS) skorları, CSMS 0–6.',
                          url: 'https://doi.org/10.1111/all.12383',
                        ),
                        _Source(
                          n: 5,
                          title: 'MASK-air: birleşik semptom–ilaç skorlarının geliştirilmesi ve doğrulanması',
                          detail: 'Sousa-Pinto B ve ark. Allergy 2022. Görsel analog ölçekler (VAS 0–100).',
                          url: 'https://doi.org/10.1111/all.15199',
                        ),
                        _Source(
                          n: 6,
                          title: 'AİT\'de en küçük klinik anlamlı fark',
                          detail: 'Allergy 2025. CSMS ve RQLQ için hasta görüşüne dayalı eşikler.',
                          url: 'https://doi.org/10.1111/all.16654',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Yan etki derecelendirme',
                      sources: [
                        _Source(
                          n: 7,
                          title: 'WAO: SLIT lokal yan etkilerinin derecelendirilmesi',
                          detail: 'Passalacqua G ve ark. J Allergy Clin Immunol 2013;132:93-8.',
                          url: 'https://doi.org/10.1016/j.jaci.2013.03.039',
                        ),
                        _Source(
                          n: 8,
                          title: 'WAO 2024 güncel sistemik reaksiyon derecelendirmesi',
                          detail: 'Turner PJ ve ark. World Allergy Organ J 2024;17:100876.',
                          url: 'https://doi.org/10.1016/j.waojou.2024.100876',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Ölçekler',
                      sources: [
                        _Source(
                          n: 9,
                          title: 'CARAT — Türkçe geçerlilik ve güvenilirlik',
                          detail: 'Clin Respir J 2021.',
                          url: 'https://doi.org/10.1111/crj.13428',
                        ),
                        _Source(
                          n: 10,
                          title: 'CARATKids — Türkçe geçerlilik ve güvenilirlik',
                          detail: 'J Asthma 2019.',
                          url: 'https://doi.org/10.1080/02770903.2018.1534969',
                        ),
                        _Source(
                          n: 11,
                          title: 'RQLQ ve mini-RQLQ — Türkçe geçerlilik',
                          detail: 'Allergol Immunopathol 2009.',
                          url: 'https://doi.org/10.1016/j.aller.2009.04.006',
                        ),
                        _Source(
                          n: 12,
                          title: 'VQLQ-T — Vespid Alerjisi Yaşam Kalitesi Anketi Türkçe sürümü',
                          detail: 'Sin BA ve ark. SpringerPlus 2016;5:583.',
                          url: 'https://doi.org/10.1186/s40064-016-2246-x',
                        ),
                        _Source(
                          n: 13,
                          title: 'ESPIA — immünoterapi memnuniyet ölçeği',
                          detail: 'Justicia JL ve ark. J Allergy Clin Immunol 2013;131:1539-46.',
                          url: 'https://doi.org/10.1016/j.jaci.2012.11.049',
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                      child: Text(
                        'Uygulamadaki bilgiler genel amaçlıdır ve tıbbi muayene ya da '
                        'tedavinin yerine geçmez. İmmünoterapiye ilişkin kararlar '
                        'hekiminizle birlikte verilmelidir.',
                        style: AppTextStyles.caption,
                      ),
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
