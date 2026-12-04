import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:package_info_plus/package_info_plus.dart';

import '../../../domain/legal/consent_texts.dart';
import '../../widgets/common/consent_reader.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/delete_account.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Theme picker temporarily removed — the app ships light-only until
    // widget colors get theme-aware. Leaving the toggle in would let
    // users pick "Koyu" and see a broken half-styled screen.

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Ayarlar', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppSectionHeader(title: 'Hakkında'),
                    AppCard(
                      child: Column(
                        children: [
                          FutureBuilder<PackageInfo>(
                            future: PackageInfo.fromPlatform(),
                            builder: (_, snap) => _Row(label: 'Sürüm', value: snap.data?.version ?? '—'),
                          ),
                          _Row(
                            label: 'Bilimsel Kaynaklar',
                            value: 'Aç',
                            onTap: () => context.push('/references'),
                          ),
                          _Row(
                            label: 'KVKK Aydınlatma Metni',
                            value: 'Oku',
                            onTap: () => openConsentReader(context, kvkkDoc, readOnly: true),
                          ),
                          _Row(
                            label: 'Tıbbi Bilgilendirme',
                            value: 'Oku',
                            onTap: () => openConsentReader(context, disclaimerDoc, readOnly: true),
                          ),
                          _Row(
                            label: 'Gizlilik Politikası (web)',
                            value: 'Aç',
                            onTap: () => _open('https://ait.turkpediatri.com/privacy.html'),
                          ),
                          _Row(
                            label: 'Kullanım Koşulları',
                            value: 'Aç',
                            onTap: () => _open('https://ait.turkpediatri.com/terms.html'),
                          ),

                          _Row(
                            label: 'Lisanslar',
                            value: 'Aç',
                            last: true,
                            onTap: () async {
                              final info = await PackageInfo.fromPlatform();
                              if (!context.mounted) return;
                              showLicensePage(
                                context: context,
                                applicationName: 'AiTakip',
                                applicationVersion: info.version,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const AppSectionHeader(title: 'Hesap'),
                    AppCard(
                      child: Column(
                        children: [
                          _Row(
                            label: 'Hesabımı Sil',
                            value: 'Sil',
                            last: true,
                            danger: true,
                            onTap: () => showDeleteAccountFlow(context, ref),
                          ),
                        ],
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

Future<void> _open(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.last = false,
    this.danger = false,
    this.onTap,
  });
  final String label;
  final String value;
  final bool last;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: last ? BorderSide.none : const BorderSide(color: AppColors.lineSoft),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: danger
                  ? AppTextStyles.body.copyWith(color: AppColors.danger)
                  : AppTextStyles.body,
            ),
          ),
          Text(value, style: AppTextStyles.small),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}
