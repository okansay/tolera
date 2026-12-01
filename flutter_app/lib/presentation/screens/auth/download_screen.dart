import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';

/// /indir — bağlantı uygulama (web/PWA) içinde açılırsa da APK indirilebilsin.
class DownloadScreen extends StatelessWidget {
  const DownloadScreen({super.key});

  static const apkUrl = 'https://ait.turkpediatri.com/indir/aitakip.apk';
  static const altUrl = 'https://github.com/okansay/tolera/releases/download/android-latest/aitakip.apk';

  Future<void> _open(String url) => launchUrl(
        Uri.parse(url),
        mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );

  @override
  Widget build(BuildContext context) => AitPage(
        title: 'Uygulamayı indir',
        subtitle: 'Android test sürümü',
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Android', style: AppTextStyles.subtitle),
              const SizedBox(height: 10),
              AppButton(label: 'APK\'yı indir', full: true, onPressed: () => _open(apkUrl)),
              const SizedBox(height: 8),
              AppButton(
                label: 'Alternatif bağlantı (GitHub)',
                full: true,
                variant: AppButtonVariant.ghost,
                onPressed: () => _open(altUrl),
              ),
              const SizedBox(height: 12),
              Text(
                '1. İndirme bitince dosyaya dokun.\n'
                '2. "Bilinmeyen uygulamalar" uyarısında bu kaynağa izin ver.\n'
                '3. Play Protect uyarısında "Yine de yükle"yi seç.\n'
                '4. Yeni sürümü aynı bağlantıdan indirip üzerine kurabilirsin.',
                style: AppTextStyles.small,
              ),
            ]),
          ),
          const SizedBox(height: 12),
          const InfoBox(
            'iPhone için: Safari\'de ait.turkpediatri.com\'u aç, Paylaş → Ana Ekrana Ekle. '
            'iOS uygulaması TestFlight/App Store onayından sonra gelecek.',
            color: AppColors.brandSoft,
          ),
        ],
      );
}
