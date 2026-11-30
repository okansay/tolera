import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_icons.dart';

class SendSuccessScreen extends StatelessWidget {
  const SendSuccessScreen({super.key, this.email, this.range});
  final String? email;
  final String? range;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: AppColors.greenSoft,
                shape: BoxShape.circle,
              ),
              child: AppIcons.check(56, AppColors.green),
            ),
            const SizedBox(height: 24),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Rapor gönderildi',
                style: AppTextStyles.headline,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Text(
                [
                  if (email != null) '$email adresine e-postayla iletildi.' else 'Hekiminize e-postayla iletildi.',
                  if (range != null) 'Dönem: $range',
                  'Birkaç dakika içinde ulaşmazsa hekiminiz gereksiz (spam) klasörüne bakabilir.',
                ].join('\n'),
                textAlign: TextAlign.center,
                style: AppTextStyles.small,
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: AppButton(
                label: 'Tamam',
                full: true,
                size: AppButtonSize.lg,
                onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
