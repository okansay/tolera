import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/providers/auth_provider.dart';

/// Uygulama içi hesap silme: tek onay penceresi → sunucuda kalıcı silme →
/// oturum kapanır. Şifre veya web sayfası gerekmez.
Future<void> showDeleteAccountFlow(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => const _ConfirmDialog(),
  );
  if (confirmed != true || !context.mounted) return;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  final err = await ref.read(authProvider.notifier).deleteAccount();
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();
  if (err != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Hesabınız ve tüm verileriniz silindi.')),
  );
  context.go('/welcome');
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog();
  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  bool _ack = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hesabımı sil'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hesabınız ve tüm verileriniz (çocuk profilleri, tedavi ve doz kayıtları, '
            'günlükler, yan etkiler, fotoğraflar, ölçekler, raporlar) kalıcı olarak silinir. '
            'Bu işlem geri alınamaz.',
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            key: const Key('delete-ack'),
            value: _ack,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (v) => setState(() => _ack = v ?? false),
            title: const Text('Anladım, hesabımı silmek istiyorum'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const Key('delete-confirm'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: _ack ? () => Navigator.pop(context, true) : null,
          child: const Text('Kalıcı olarak sil'),
        ),
      ],
    );
  }
}
