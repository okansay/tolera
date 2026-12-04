import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/app_top_bar.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'E-posta gir');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // Plain Dio (no auth header) — public endpoint
      await Dio(BaseOptions(baseUrl: DioClient.instance.options.baseUrl)).post(
        '/api/v1/auth/forgot-password',
        data: {'email': _email.text.trim()},
      );
      if (mounted) setState(() => _sent = true);
    } on DioException catch (e) {
      final detail = (e.response?.data is Map ? e.response?.data['detail'] : null) as String?;
      if (mounted) {
        setState(() => _error = detail ?? 'Bir hata oluştu, tekrar dene');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Şifremi Unuttum', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _sent ? _SuccessView(email: _email.text.trim()) : _buildForm(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Şifreni sıfırlayalım',
          style: AppTextStyles.headline,
        ),
        const SizedBox(height: 8),
        Text(
          'Kayıtlı e-postanı gir; sıfırlama bağlantısı sana gönderilecek. '
          'Bağlantı 1 saat geçerlidir.',
          style: AppTextStyles.small,
        ),
        const SizedBox(height: 24),
        AppTextField(
          label: 'E-posta',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          hint: 'ornek@email.com',
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!,
                style: AppTextStyles.small.copyWith(color: AppColors.danger)),
          ),
        const SizedBox(height: 24),
        AppButton(
          label: _sending ? 'Gönderiliyor…' : 'Sıfırlama bağlantısı gönder',
          full: true,
          size: AppButtonSize.lg,
          onPressed: _sending ? null : _submit,
        ),
      ],
    );
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.email});
  final String email;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: AppColors.greenSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.mark_email_read_rounded,
              size: 44,
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Bağlantı yolda',
            style: AppTextStyles.headline,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            'Eğer bu e-posta kayıtlıysa, sıfırlama bağlantısını sana gönderdik:',
            style: AppTextStyles.small,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            email,
            style: AppTextStyles.bodyBold,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('İpuçları', style: AppTextStyles.bodyBold),
                const SizedBox(height: 8),
                Text(
                  '• Mail gelmediyse spam/junk klasörünü kontrol et\n'
                  '• Bağlantı 1 saat geçerli — daha sonra yeniden talep edebilirsin\n'
                  '• Yanlış adres yazdıysan tekrar dene',
                  style: AppTextStyles.small.copyWith(height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Giriş ekranına dön'),
          ),
        ],
      ),
    );
  }
}
