import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/app_top_bar.dart';

/// Reached via the link in the password-reset email:
/// https://ait.turkpediatri.com/auth/reset-password?token=XXX
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.token});
  final String token;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pw = _new.text;
    if (pw.length < 8) {
      setState(() => _error = 'Şifre en az 8 karakter olmalı');
      return;
    }
    if (pw != _confirm.text) {
      setState(() => _error = 'Şifreler eşleşmiyor');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Dio(BaseOptions(baseUrl: DioClient.instance.options.baseUrl)).post(
        '/api/v1/auth/reset-password',
        data: {'token': widget.token, 'new_password': pw},
      );
      if (mounted) setState(() => _done = true);
    } on DioException catch (e) {
      final detail = (e.response?.data is Map ? e.response?.data['detail'] : null) as String?;
      if (mounted) {
        setState(() => _error = detail ?? 'Bağlantı geçersiz veya süresi dolmuş');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Şifre Sıfırla', onBack: () => context.go('/login')),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _done ? _buildDone(context) : _buildForm(),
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
        const Text('Yeni şifre belirle', style: AppTextStyles.headline),
        const SizedBox(height: 8),
        Text(
          'En az 8 karakter. Yeni şifrenle hemen giriş yapabilirsin.',
          style: AppTextStyles.small,
        ),
        const SizedBox(height: 24),
        AppTextField(label: 'Yeni şifre', controller: _new, obscure: true),
        const SizedBox(height: 14),
        AppTextField(label: 'Yeni şifre (tekrar)', controller: _confirm, obscure: true),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!,
                style: AppTextStyles.small.copyWith(color: AppColors.danger)),
          ),
        const SizedBox(height: 24),
        AppButton(
          label: _saving ? 'Kaydediliyor…' : 'Şifreyi güncelle',
          full: true,
          size: AppButtonSize.lg,
          onPressed: _saving ? null : _submit,
        ),
      ],
    );
  }

  Widget _buildDone(BuildContext context) {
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
            child: const Icon(Icons.check_circle_rounded, size: 48, color: AppColors.green),
          ),
          const SizedBox(height: 20),
          const Text('Şifre güncellendi', style: AppTextStyles.headline),
          const SizedBox(height: 12),
          Text(
            'Yeni şifrenle giriş yapabilirsin.',
            style: AppTextStyles.small,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          AppButton(
            label: 'Giriş Yap',
            full: true,
            size: AppButtonSize.lg,
            onPressed: () => context.go('/login'),
          ),
        ],
      ),
    );
  }
}
