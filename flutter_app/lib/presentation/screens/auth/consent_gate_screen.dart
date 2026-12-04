import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/offline.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/legal/consent_texts.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/consent_reader.dart';
import '../../widgets/common/delete_account.dart';

/// Daha önce kaydolmuş ya da metin güncellendikten sonra uygulamayı açan
/// kullanıcılardan bir kez onay alır. Geri tuşuyla atlanamaz.
class ConsentGateScreen extends ConsumerStatefulWidget {
  const ConsentGateScreen({super.key});

  @override
  ConsumerState<ConsentGateScreen> createState() => _ConsentGateScreenState();
}

class _ConsentGateScreenState extends ConsumerState<ConsentGateScreen> {
  bool _kvkk = false;
  bool _disclaimer = false;
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await DioClient.instance.post('${ApiConstants.apiV1}/profile/consent', data: {
        'kvkk': true,
        'disclaimer': true,
        'version': consentVersion,
      });
      ref.invalidate(profileProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (OfflineStore.isNetworkError(e)) {
        // İnternet yokken uygulamayı kilitleme; bağlantı gelince yeniden sorulur.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('İnternet yok. Onay, bağlantı gelince yeniden sorulacak.')));
          Navigator.of(context).pop(false);
        }
        return;
      }
      setState(() => _error = apiErrorMessage(e, fallback: 'Onay kaydedilemedi'));
    } catch (e) {
      setState(() => _error = apiErrorMessage(e, fallback: 'Onay kaydedilemedi'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
                  children: [
                    const Icon(Icons.privacy_tip_outlined, size: 44, color: AppColors.brand),
                    const SizedBox(height: 14),
                    const Text('Gizlilik ve bilgilendirme', style: AppTextStyles.headline),
                    const SizedBox(height: 8),
                    Text(
                      'KVKK aydınlatma metnimizi ve tıbbi bilgilendirmeyi güncelledik. Devam etmek için '
                      'iki metni de açıp sonuna kadar okuyun ve onaylayın.',
                      style: AppTextStyles.body.copyWith(color: AppColors.ink2, height: 1.5),
                    ),
                    const SizedBox(height: 22),
                    ConsentCheckRow(
                      doc: kvkkDoc,
                      accepted: _kvkk,
                      onChanged: (v) => setState(() => _kvkk = v),
                      label: 'KVKK aydınlatma metnini okudum; sağlık verilerimin işlenmesine açık rıza veriyorum.',
                    ),
                    const SizedBox(height: 12),
                    ConsentCheckRow(
                      doc: disclaimerDoc,
                      accepted: _disclaimer,
                      onChanged: (v) => setState(() => _disclaimer = v),
                      label: 'AiTakip\'in tıbbi tedavinin ve hekim önerisinin yerine geçmediğini kabul ediyorum.',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: AppTextStyles.small.copyWith(color: AppColors.danger)),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Onay vermek istemiyorsanız hesabınızı hemen silebilirsiniz.',
                      style: AppTextStyles.caption.copyWith(height: 1.5),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => showDeleteAccountFlow(context, ref),
                        child: const Text('Hesabımı sil', style: TextStyle(color: AppColors.danger)),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: AppButton(
                  label: _saving ? 'Kaydediliyor…' : 'Devam et',
                  full: true,
                  size: AppButtonSize.lg,
                  onPressed: _kvkk && _disclaimer && !_saving ? _submit : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
