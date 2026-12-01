import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../domain/references.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Klinik ekranların altındaki kaynak dipnotu: "Kaynak: … ↗".
///
/// Apple 1.4.1 tıbbi bilgilerde kaynağa bağlantı ister; bağlantı korunur
/// ama sayfanın asıl içeriğiyle yarışmayan, küçük ve sakin bir satırdır.
/// Dokunma alanı yazıdan büyüktür (≥ 40 px yükseklik).
class CitationFooter extends StatelessWidget {
  const CitationFooter({
    super.key,
    required this.label,
    required this.url,
  });

  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: InkWell(
        onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.menu_book_outlined, size: 14, color: AppColors.ink3),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: 'Kaynak: ',
                        style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
                      ),
                      TextSpan(
                        text: label,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: EdgeInsets.only(left: 3),
                          child: Icon(Icons.north_east_rounded, size: 11, color: AppColors.brand),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hesaplanan değerin tanı olmadığını hatırlatan tek satırlık not.
class MedicalDisclaimer extends StatelessWidget {
  const MedicalDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline_rounded, size: 14, color: AppColors.ink3),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Bu bir tıbbi teşhis değildir. Tedavi kararları için hekiminize başvurun.',
              style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ekran altındaki tıklanabilir kaynak listesi (Apple 1.4.1). [refKeys]
/// `lib/domain/references.dart` içindeki anahtarlardır. Son satır tüm kaynak
/// listesine götürür.
class Citations extends StatelessWidget {
  const Citations(this.refKeys, {super.key, this.extra = const [], this.showAllLink = true});

  final List<String> refKeys;

  /// Kayıt dışı ek kaynaklar (ör. ölçeğin kendi makalesi): (etiket, url)
  final List<(String, String)> extra;
  final bool showAllLink;

  @override
  Widget build(BuildContext context) {
    final refs = refKeys.map((k) => kMedRefByKey[k]).whereType<MedRef>().toList();
    final items = <(String, String)>[
      ...extra,
      for (final r in refs) (r.short, r.url),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('citations'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 2),
            child: Row(
              children: [
                const Icon(Icons.menu_book_outlined, size: 14, color: AppColors.ink3),
                const SizedBox(width: 6),
                Text('Kaynaklar', style: AppTextStyles.caption.copyWith(color: AppColors.ink3, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          for (final (label, url) in items) _CiteLink(label: label, url: url),
          if (showAllLink)
            _CiteLink(
              label: 'Tüm bilimsel kaynaklar',
              onTap: () => GoRouter.of(context).push('/references'),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Text(
              'Bu bilgiler genel bilgilendirme amaçlıdır; tanı ve tedavi kararları için hekiminize başvurun.',
              style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

class _CiteLink extends StatelessWidget {
  const _CiteLink({required this.label, this.url, this.onTap});
  final String label;
  final String? url;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap ??
          () => launchUrl(Uri.parse(url!), mode: LaunchMode.externalApplication),
      borderRadius: BorderRadius.circular(6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: label,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.brand,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.brand.withValues(alpha: 0.4),
                ),
              ),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Icon(
                    url != null ? Icons.north_east_rounded : Icons.chevron_right_rounded,
                    size: 12,
                    color: AppColors.brand,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
