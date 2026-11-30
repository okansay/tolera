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
                        'NefesAl, astım takibinde uluslararası klinik '
                        'kılavuzlar ve doğrulanmış ölçeklerden yararlanır. '
                        'Kaynağa gitmek için satıra dokunun.',
                        style: AppTextStyles.small.copyWith(color: AppColors.ink2),
                      ),
                    ),
                    _Section(
                      title: 'Astım Kontrolü ve Yönetimi',
                      sources: [
                        _Source(
                          n: 1,
                          title: 'GINA — Global Strategy for Asthma Management and '
                              'Prevention',
                          detail: 'Uygulamadaki aksiyon planı (yeşil/sarı/kırmızı '
                              'bölge), ilaç yönetimi yaklaşımı ve PEF eşik '
                              'değerleri için temel kılavuz.',
                          url: 'https://ginasthma.org/reports/',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'ACT (Asthma Control Test)',
                      sources: [
                        _Source(
                          n: 2,
                          title: 'Nathan RA, Sorkness CA, Kosinski M, et al. — '
                              'Development of the Asthma Control Test',
                          detail: 'Journal of Allergy and Clinical Immunology, '
                              '2004. ACT skorunun klinik geçerlilik çalışması.',
                          url: 'https://pubmed.ncbi.nlm.nih.gov/14713908/',
                        ),
                        _Source(
                          n: 3,
                          title: 'C-ACT — Development and cross-sectional '
                              'validation of the Childhood Asthma Control Test',
                          detail: 'Liu AH, Zeiger R, Sorkness C, et al. — '
                              'Journal of Allergy and Clinical Immunology, 2007. '
                              '4-11 yaş çocuklar için doğrulanmış skor.',
                          url: 'https://pubmed.ncbi.nlm.nih.gov/17353040/',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'AQLQ (Yaşam Kalitesi)',
                      sources: [
                        _Source(
                          n: 4,
                          title: 'Evaluation of impairment of health-related '
                              'quality of life in asthma',
                          detail: 'Juniper EF, Guyatt GH, Epstein RS, et al. — '
                              'Thorax, 1992;47:76-83. 32 soruluk doğrulanmış '
                              'yaşam kalitesi ölçeği; Mini-AQLQ versiyonu '
                              'uygulamada kullanılmıştır.',
                          url: 'https://pubmed.ncbi.nlm.nih.gov/1549827/',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'PEF (Peak Expiratory Flow)',
                      sources: [
                        _Source(
                          n: 5,
                          title: 'NIH NHLBI — Peak Flow Meter Reference',
                          detail: 'Kişisel en iyi değerin %80 (yeşil) ve %50 '
                              '(kırmızı) eşik aralıkları standardı.',
                          url: 'https://www.nhlbi.nih.gov/health/asthma',
                        ),
                        _Source(
                          n: 6,
                          title: 'New regression equations for predicting peak '
                              'expiratory flow in adults',
                          detail: 'Nunn AJ, Gregg I. — BMJ, 1989;298:1068-1070. '
                              'Yetişkinlerde yaş, boy ve cinsiyete göre PEF '
                              'tahmin denklemleri.',
                          url: 'https://pubmed.ncbi.nlm.nih.gov/2497892/',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Nefes ve Göğüs Mobilitesi Egzersizleri',
                      sources: [
                        _Source(
                          n: 7,
                          title: 'Breathing exercises for children with asthma',
                          detail: 'Macêdo TMF, Freitas DA, Chaves GSS, Holloway EA, '
                              'Mendonça KMPP — Cochrane Database Syst Rev, '
                              '2016;4:CD011017. Lateral kostal, diyafragmatik ve '
                              'büzük dudak solunumu içeren programlar.',
                          url: 'https://doi.org/10.1002/14651858.CD011017.pub2',
                        ),
                        _Source(
                          n: 8,
                          title: 'Physical training for asthma',
                          detail: 'Carson KV ve ark. — Cochrane Database Syst Rev, '
                              '2013;(9):CD001116. Stabil astımda düzenli egzersiz '
                              'eğitiminin güvenliği ve kardiyopulmoner kazanımları.',
                          url: 'https://doi.org/10.1002/14651858.CD001116.pub4',
                        ),
                        _Source(
                          n: 9,
                          title: 'Video game-based breathing vs. conventional '
                              'breathing exercises in children with asthma',
                          detail: 'Ucgun H, Akinci B, Teber S, Kaya Aytutuldu G, '
                              'Akcal O — J Asthma, 2025;62(4):725-736. Astımlı '
                              'çocuklarda 8 haftalık ev tabanlı solunum '
                              'egzersizi programı (randomize kontrollü çalışma).',
                          url: 'https://doi.org/10.1080/02770903.2025.2472352',
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Türkiye Klinik Kaynakları',
                      sources: [
                        _Source(
                          n: 10,
                          title: 'Stepwise Approach in Asthma Revisited 2023: '
                              'Expert Panel Opinion of Turkish Guideline of '
                              'Asthma Diagnosis and Management Group',
                          detail: 'Çelik GE ve ark. — Thoracic Research and '
                              'Practice, 2023;24(6):309-324. Türk klinisyenlerin '
                              'güncellenmiş astım yönetim önerileri.',
                          url: 'https://pubmed.ncbi.nlm.nih.gov/37909830/',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AppCard(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          'ÖNEMLİ UYARI: NefesAl tıbbi tavsiye, teşhis veya '
                          'tedavi yerine geçmez. Astım yönetimine ilişkin '
                          'tüm kararlar mutlaka hekiminiz ile birlikte '
                          'verilmelidir. Acil semptomlar yaşıyorsanız 112\'yi '
                          'arayın.',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.ink2,
                          ),
                        ),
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
