import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/demo_login_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    // If the user landed here from Welcome after a hung
    // loginWithRemembered() call, the auth notifier is still stuck at
    // isLoading=true and the button reads "Giriş yapılıyor…" from the
    // moment the screen appears. Reset it — the user is clearly opting
    // to type credentials manually.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(authProvider.notifier).resetLoading();
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final ok = await ref
        .read(authProvider.notifier)
        .login(_email.text.trim(), _password.text);
    if (ok && mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(0, 0, 0, 16),
                      child: Text(
                        'Tekrar hoş geldin.',
                        style: AppTextStyles.headline,
                      ),
                    ),
                    Text(
                      'İmmünoterapi yolculuğunda yanındayız — devam edelim.',
                      style: AppTextStyles.small.copyWith(color: AppColors.ink3),
                    ),
                    const SizedBox(height: 24),
                    AppTextField(
                      label: 'E-posta',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Şifre',
                      controller: _password,
                      obscure: true,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        onTap: () => context.push('/forgot-password'),
                        behavior: HitTestBehavior.opaque,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            'Şifremi unuttum',
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              color: AppColors.brand,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (auth.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          auth.error!,
                          style: AppTextStyles.small.copyWith(color: AppColors.danger),
                        ),
                      ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: auth.isLoading ? 'Giriş yapılıyor…' : 'Giriş Yap',
                      full: true,
                      size: AppButtonSize.lg,
                      onPressed: auth.isLoading ? null : _login,
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: GestureDetector(
                        onTap: () => context.push('/register'),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text.rich(
                            const TextSpan(
                              children: [
                                TextSpan(text: 'Hesabın yok mu? '),
                                TextSpan(
                                  text: 'Kayıt ol',
                                  style: TextStyle(
                                      color: AppColors.brand,
                                      fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            style: AppTextStyles.small,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Center(child: DemoLoginButton()),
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
