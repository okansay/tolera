import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_top_bar.dart';

const _prefConsent = ExerciseProgressStore.consentKey;

/// Hekim onayı verilmiş mi? (sunucudaki profil ya da yerel kayıt)
Future<bool> hasExerciseConsent(WidgetRef ref) async {
  final p = await ref.read(profileProvider.future);
  if (p?.exerciseConsentAt != null) return true;
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefConsent) != null;
  } catch (_) {
    return false;
  }
}

/// Programı ilk kez açarken gösterilen tek seferlik onay ekranı.
/// Onaylanırsa `true` ile kapanır.
class ExerciseConsentScreen extends ConsumerStatefulWidget {
  const ExerciseConsentScreen({super.key});

  @override
  ConsumerState<ExerciseConsentScreen> createState() => _ExerciseConsentScreenState();
}

class _ExerciseConsentScreenState extends ConsumerState<ExerciseConsentScreen> {
  bool _doctor = false;
  bool _supervision = false;
  bool _stopRule = false;
  bool _saving = false;

  bool get _ok => _doctor && _supervision && _stopRule;

  Future<void> _accept() async {
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefConsent, DateTime.now().toUtc().toIso8601String());
    } catch (_) {}
    try {
      await DioClient.instance.post('${ApiConstants.apiV1}/exercise/consent');
      ref.invalidate(profileProvider);
    } catch (_) {
      // Çevrimdışı: yerel kayıt yeterli; bir sonraki onay denemesinde gider.
    }
    if (mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Başlamadan önce', onBack: () => context.pop(false)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  AppCard(
                    background: AppColors.yellowTint,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🩺 Hekimine danışmadan başlama',
                            style: AppTextStyles.subtitle.copyWith(fontSize: 17)),
                        const SizedBox(height: 8),
                        Text(
                          'Bu solunum ve göğüs mobilitesi programı, astımlı çocuklar için '
                          'ev egzersizi olarak hazırlanmıştır. Her çocuğun durumu farklıdır; '
                          'egzersizleri hekimine ya da fizyoterapistine danışmadan ve '
                          'onayını almadan yapma.',
                          style: AppTextStyles.body.copyWith(color: AppColors.ink2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Check(
                    value: _doctor,
                    onChanged: (v) => setState(() => _doctor = v),
                    text: 'Hekimim ya da fizyoterapistim bu egzersiz programını yapmamı '
                        'önerdi / onay verdi.',
                  ),
                  _Check(
                    value: _supervision,
                    onChanged: (v) => setState(() => _supervision = v),
                    text: 'Egzersizler bir yetişkin (ebeveyn) gözetiminde yapılacak.',
                  ),
                  _Check(
                    value: _stopRule,
                    onChanged: (v) => setState(() => _stopRule = v),
                    text: 'Hışıltı, nefes darlığı, göğüs ağrısı ya da baş dönmesi olursa '
                        'egzersizi bırakıp aksiyon planına uyacağımı biliyorum.',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Her gün egzersize başlamadan önce kısa bir güvenlik kontrolü '
                    'yapılır. Onay tarihin hekim raporunda yer alır.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: AppButton(
                label: 'Onaylıyorum, devam et',
                full: true,
                size: AppButtonSize.lg,
                onPressed: _ok && !_saving ? _accept : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.value, required this.onChanged, required this.text});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String text;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: value ? AppColors.brand : Colors.transparent,
                border: Border.all(color: value ? AppColors.brand : AppColors.ink4, width: 2),
                borderRadius: BorderRadius.circular(7),
              ),
              child: value ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: AppTextStyles.body)),
          ],
        ),
      ),
    );
  }
}
