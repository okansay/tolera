import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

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
