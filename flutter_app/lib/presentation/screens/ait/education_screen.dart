import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/references.dart';
import '../../../domain/education/education_content.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';

/// Konu kodu → {url, title, source}; hekim panelinden atanır.
final educationVideosProvider = FutureProvider<Map<String, Map<String, dynamic>>>((ref) async {
  try {
    final r = await DioClient.instance.get('${ApiConstants.apiV1}/education/videos');
    return (r.data as Map).map((k, v) => MapEntry(k as String, (v as Map).cast<String, dynamic>()));
  } catch (_) {
    return const {};
  }
});

class EducationScreen extends ConsumerWidget {
  const EducationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videos = ref.watch(educationVideosProvider).valueOrNull ?? const {};
    return AitPage(
      title: 'Eğitim',
      subtitle: 'Kısa bilgiler, videolar ve acil eylem planları',
      refs: ScreenRefs.education,
      children: [
        for (final g in eduGroups.entries) ...[
          SectionLabel(g.value, top: g.key == 'plan' ? 4 : 18),
          for (final t in educationTopics.where((t) => t.group == g.key))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                background: t.urgent ? AppColors.redTint : null,
                onTap: () => context.push('/education/${t.code}'),
                child: Row(children: [
                  Icon(
                    t.urgent ? Icons.emergency_outlined : Icons.menu_book_outlined,
                    color: t.urgent ? AppColors.red : AppColors.brand,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title, style: AppTextStyles.bodyBold),
                      Text(t.summary, style: AppTextStyles.caption),
                    ]),
                  ),
                  if (videos.containsKey(t.code))
                    const Padding(
                      padding: EdgeInsets.only(left: 6),
                      child: Icon(Icons.play_circle_outline_rounded, color: AppColors.brand),
                    ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
                ]),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Text('Bu bilgiler genel eğitim amaçlıdır; hekiminin sana özel önerileri önceliklidir.',
            style: AppTextStyles.caption),
      ],
    );
  }
}

class EducationTopicScreen extends ConsumerWidget {
  const EducationTopicScreen({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = educationTopics.where((x) => x.code == code).firstOrNull;
    if (t == null) return const AitPage(title: 'Eğitim', children: [Text('Konu bulunamadı')]);
    final video = (ref.watch(educationVideosProvider).valueOrNull ?? const {})[code];
    return AitPage(
      title: t.title,
      subtitle: t.summary,
      refs: switch (t.code) {
        'plan_anaphylaxis' || 'anaphylaxis' || 'autoinjector' || 'warning_signs' => ScreenRefs.planAnaphylaxis,
        'plan_asthma' || 'asthma_attack' || 'inhaler' => ScreenRefs.planAsthma,
        'venom_prevention' => const ['eaaci_vit', 'eaaci_anaphylaxis'],
        'scit' || 'first_dose' => const ['eaaci_arc', 'eaaci_vit'],
        'slit' => const ['eaaci_arc', 'wao_slit_local', 'kiel_adherence'],
        'nasal_spray' || 'pollen' => const ['eaaci_arc', 'aria_ait'],
        _ => ScreenRefs.education,
      },
      bottom: t.urgent
          ? AppButton(
              label: '112\'yi ara',
              full: true,
              variant: AppButtonVariant.danger,
              onPressed: () => launchUrl(Uri.parse('tel:112')),
            )
          : null,
      children: [
        if (video != null)
          AppCard(
            onTap: () => launchUrl(Uri.parse(video['url'] as String), mode: LaunchMode.externalApplication),
            child: Row(children: [
              const Icon(Icons.play_circle_fill_rounded, color: AppColors.brand, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(video['title'] as String? ?? 'Videoyu izle', style: AppTextStyles.bodyBold),
                  if (video['source'] != null) Text(video['source'] as String, style: AppTextStyles.caption),
                ]),
              ),
            ]),
          ),
        for (final s in t.sections) ...[
          SectionLabel(s.heading),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final p in s.points)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!RegExp(r'^\d+\.').hasMatch(p))
                      const Padding(
                        padding: EdgeInsets.only(top: 7, right: 8),
                        child: Icon(Icons.circle, size: 5, color: AppColors.ink3),
                      ),
                    Expanded(child: Text(p, style: AppTextStyles.body)),
                  ]),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}
