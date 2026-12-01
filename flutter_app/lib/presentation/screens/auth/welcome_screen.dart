import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/remembered_accounts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/brand_mark.dart';
import '../../widgets/common/demo_login_button.dart';

/// Welcome / device-roster screen.
///
/// First-time visitors see the brand mark, a friendly headline, and the two
/// primary CTAs (register / login). Returning users — even ones who logged
/// out — see a chip per remembered account; tapping a chip exchanges the
/// stored refresh token for a fresh session and drops them straight onto the
/// dashboard, no password prompt. Long-pressing a chip exposes "remove".
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  late Future<List<RememberedAccount>> _accountsFuture;

  @override
  void initState() {
    super.initState();
    _accountsFuture = RememberedAccounts.list();
  }

  void _refresh() {
    setState(() => _accountsFuture = RememberedAccounts.list());
  }

  Future<void> _enter(RememberedAccount acc) async {
    final ok = await ref.read(authProvider.notifier).loginWithRemembered(acc);
    if (!mounted) return;
    if (ok) {
      context.go('/home');
    } else {
      // Refresh-token expired or revoked — let user log in with password.
      _refresh();
      context.push('/login');
    }
  }

  Future<void> _remove(RememberedAccount acc) async {
    await RememberedAccounts.remove(acc.email);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: FutureBuilder<List<RememberedAccount>>(
            future: _accountsFuture,
            builder: (context, snap) {
              final accounts = snap.data ?? const <RememberedAccount>[];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _BrandMark(),
                  const SizedBox(height: 24),
                  if (accounts.isNotEmpty) ...[
                    Expanded(child: _ProfilePicker(
                      accounts: accounts,
                      onTap: _enter,
                      onRemove: _remove,
                    )),
                    AppButton(
                      label: 'Başka hesapla giriş',
                      variant: AppButtonVariant.ghost,
                      full: true,
                      size: AppButtonSize.lg,
                      onPressed: () => context.push('/login'),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => context.push('/register'),
                        child: const Text(
                          'Yeni hesap oluştur',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            color: AppColors.brand,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    Expanded(child: _FreshHero()),
                    AppButton(
                      label: 'Hesap Oluştur',
                      full: true,
                      size: AppButtonSize.lg,
                      onPressed: () => context.push('/register'),
                    ),
                    const SizedBox(height: 10),
                    AppButton(
                      label: 'Giriş Yap',
                      variant: AppButtonVariant.ghost,
                      full: true,
                      size: AppButtonSize.lg,
                      onPressed: () => context.push('/login'),
                    ),
                    const SizedBox(height: 6),
                    const Center(child: DemoLoginButton()),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Logo lockup shown at the top of every state of the welcome screen.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const BrandMark(size: 92),
        const SizedBox(height: 16),
        const BrandWordmark(size: 30),
        const SizedBox(height: 6),
        Text(
          'Hoş geldin — immünoterapi yolculuğunda yanındayız.',
          style: AppTextStyles.small.copyWith(color: AppColors.ink2),
        ),
      ],
    );
  }
}

/// First-time / no-remembered-accounts state.
class _FreshHero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 220,
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF14B8A6), Color(0xFF0F766E)],
              ),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.shield_moon_rounded, size: 96, color: Colors.white),
          ),
          const SizedBox(height: 28),
          const Text(
            'İmmünoterapini adım adım takip et.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              height: 1.18,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Dozlarını, belirtilerini, yan etkilerini ve hayat kaliteni kaydet. '
            'Raporunu hekimine tek dokunuşla gönder.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.ink2),
          ),
        ],
      ),
    );
  }
}

/// Returning-users state: show one chip per remembered account.
class _ProfilePicker extends StatelessWidget {
  const _ProfilePicker({
    required this.accounts,
    required this.onTap,
    required this.onRemove,
  });

  final List<RememberedAccount> accounts;
  final ValueChanged<RememberedAccount> onTap;
  final ValueChanged<RememberedAccount> onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            accounts.length == 1
                ? 'Devam etmek için dokun'
                : 'Bir hesap seç',
            style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink2),
            textAlign: TextAlign.center,
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: accounts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _AccountChip(
              account: accounts[i],
              onTap: () => onTap(accounts[i]),
              onRemove: () => onRemove(accounts[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({
    required this.account,
    required this.onTap,
    required this.onRemove,
  });

  final RememberedAccount account;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              // Initials avatar
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.brand, AppColors.lavender],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  account.initials,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      account.firstName.isEmpty
                          ? account.email.split('@').first
                          : account.firstName,
                      style: AppTextStyles.bodyBold.copyWith(fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      account.email,
                      style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: AppColors.ink3),
                tooltip: 'Hesap seçenekleri',
                onSelected: (v) {
                  if (v == 'remove') onRemove();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'remove',
                    child: Text('Hesabı kaldır'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
