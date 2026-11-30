import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/children_provider.dart';
import '../common/app_icons.dart';

/// Horizontal chip strip shown on the dashboard when the user has at least
/// one child profile. Tapping a chip switches the selected profile; the Dio
/// interceptor picks it up via `DioClient.selectedProfileId` and forwards
/// `X-Profile-Id` on every subsequent request.
class ProfilePicker extends ConsumerWidget {
  const ProfilePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider);
    final selected = ref.watch(selectedProfileProvider);

    return children.when(
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _Chip(
                label: 'Ben',
                emoji: '👤',
                selected: selected == null,
                onTap: () {
                  DioClient.selectedProfileId = null;
                  ref.read(selectedProfileProvider.notifier).select(null);
                  ref.invalidate(childrenProvider);
                },
              ),
              for (final c in list)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _Chip(
                    label: c.firstName,
                    emoji: '🧒',
                    selected: selected == c.userId,
                    onTap: () {
                      DioClient.selectedProfileId = c.userId;
                      ref.read(selectedProfileProvider.notifier).select(c.userId);
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: _Chip(
                  label: 'Ekle',
                  emoji: '+',
                  selected: false,
                  onTap: () => _AddChildSheet.show(context, ref),
                  ghost: true,
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox(height: 44),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.emoji,
    required this.selected,
    required this.onTap,
    this.ghost = false,
  });

  final String label;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.brand
              : (ghost ? Colors.transparent : AppColors.card),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.brand
                : (ghost ? AppColors.line : AppColors.line),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddChildSheet extends StatefulWidget {
  static Future<void> show(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: const _AddChildSheet(),
      ),
    ).then((_) => ref.invalidate(childrenProvider));
  }

  const _AddChildSheet();

  @override
  State<_AddChildSheet> createState() => _AddChildSheetState();
}

class _AddChildSheetState extends State<_AddChildSheet> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  DateTime? _birthDate;
  bool _saving = false;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_firstName.text.trim().isEmpty || _birthDate == null) return;
    setState(() => _saving = true);
    try {
      await ChildrenRepo.create(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        birthDate: _birthDate!,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Çocuk profili ekle', style: AppTextStyles.title),
          const SizedBox(height: 4),
          Text(
            'Çocuğunuzun immünoterapi takibini kendi telefonunuzdan yapacaksınız. Tüm bildirimler size gelir.',
            style: AppTextStyles.small,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _firstName,
                  decoration: const InputDecoration(labelText: 'Ad'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _lastName,
                  decoration: const InputDecoration(labelText: 'Soyad'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _birthDate ?? DateTime(2015),
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) setState(() => _birthDate = picked);
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.card,
                border: Border.all(color: AppColors.line, width: 1.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  AppIcons.calendar(20, AppColors.ink3),
                  const SizedBox(width: 10),
                  Text(
                    _birthDate == null
                        ? 'Doğum tarihi seç'
                        : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                    style: AppTextStyles.body,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Ekleniyor…' : 'Ekle'),
          ),
        ],
      ),
    );
  }
}
