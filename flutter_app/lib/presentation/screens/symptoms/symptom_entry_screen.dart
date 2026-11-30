import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/medication.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../../domain/providers/symptoms_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_segmented.dart';
import '../../widgets/common/app_stepper.dart';
import '../../widgets/common/app_toggle.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

const _allTriggers = [
  ('cold_air', 'Soğuk hava'),
  ('exercise', 'Egzersiz'),
  ('allergen', 'Alerjen'),
  ('smoke', 'Sigara dumanı'),
  ('perfume', 'Parfüm'),
  ('stress', 'Stres'),
  ('infection', 'Enfeksiyon'),
  ('food', 'Besin'),
  ('dust', 'Toz'),
  ('other', 'Diğer'),
];

class SymptomEntryScreen extends ConsumerStatefulWidget {
  const SymptomEntryScreen({super.key});

  @override
  ConsumerState<SymptomEntryScreen> createState() => _SymptomEntryScreenState();
}

class _SymptomEntryScreenState extends ConsumerState<SymptomEntryScreen> {
  int _cough = 1;
  int _wheeze = 0;
  int _dyspnea = 1;
  int _chest = 0;
  bool _nocturnal = false;
  int _nocturnalCount = 0;
  final Set<String> _triggers = {};
  int _relieverIdx = 0;
  int _relieverPuffs = 2;
  String? _relieverMedId; // stoktan düşülecek kurtarıcı inhaler
  int _feeling = 2;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await SymptomsRepo.create(
        cough: _cough,
        wheeze: _wheeze,
        dyspnea: _dyspnea,
        chestTightness: _chest,
        nocturnal: _nocturnal,
        nocturnalCount: _nocturnalCount,
        triggers: _triggers.toList(),
        relieverUsed: _relieverIdx == 1,
        relieverPuffs: _relieverIdx == 1 ? _relieverPuffs : null,
        overallFeeling: _feeling + 1,
      );
      // Kurtarıcı kullanımı ilacın stok takibine de yansısın
      if (_relieverIdx == 1 && _relieverMedId != null) {
        try {
          await MedicationsRepo.useReliever(_relieverMedId!, _relieverPuffs);
          ref.invalidate(medicationsProvider);
        } catch (_) {}
      }
      ref.invalidate(symptomsProvider);
      ref.invalidate(triggersProvider);
      // Ana sayfadaki "Bugün kaydedildi ✓" hemen güncellensin
      ref.invalidate(todaySymptomProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kaydedilemedi: $e')),
        );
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
            AppTopBar(
              title: 'Semptom Girişi',
              subtitle: _todayLabel(),
              onBack: () => context.pop(),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(0, 4, 0, 16),
                      child: Text(
                        'Bugün nasıl hissediyorsun?',
                        style: AppTextStyles.title,
                      ),
                    ),
                    _SymptomSlider(
                      icon: '🫁',
                      label: 'Öksürük',
                      value: _cough,
                      onChanged: (v) => setState(() => _cough = v),
                    ),
                    _SymptomSlider(
                      icon: '💨',
                      label: 'Hırıltı',
                      value: _wheeze,
                      onChanged: (v) => setState(() => _wheeze = v),
                    ),
                    _SymptomSlider(
                      icon: '🌬',
                      label: 'Nefes darlığı',
                      value: _dyspnea,
                      onChanged: (v) => setState(() => _dyspnea = v),
                    ),
                    _SymptomSlider(
                      icon: '🫀',
                      label: 'Göğüs sıkışması',
                      value: _chest,
                      onChanged: (v) => setState(() => _chest = v),
                    ),
                    const SizedBox(height: 8),
                    const AppSectionHeader(title: 'Gece'),
                    AppCard(
                      padding: 14,
                      radius: 16,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Gece semptom nedeniyle uyandım',
                                  style: AppTextStyles.body,
                                ),
                              ),
                              AppToggle(value: _nocturnal, onChanged: (v) => setState(() {
                                    _nocturnal = v;
                                    if (!v) _nocturnalCount = 0;
                                  })),
                            ],
                          ),
                          if (_nocturnal) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Expanded(child: Text('Kaç kez?', style: AppTextStyles.small)),
                                AppStepper(
                                  value: _nocturnalCount,
                                  onChanged: (v) => setState(() => _nocturnalCount = v),
                                  max: 10,
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const AppSectionHeader(title: 'Tetikleyici'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (id, label) in _allTriggers)
                          GestureDetector(
                            onTap: () => setState(() {
                              if (_triggers.contains(id)) {
                                _triggers.remove(id);
                              } else {
                                _triggers.add(id);
                              }
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: _triggers.contains(id) ? AppColors.brand : AppColors.card,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _triggers.contains(id) ? AppColors.brand : AppColors.line,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _triggers.contains(id) ? Colors.white : AppColors.ink2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const AppSectionHeader(title: 'Kurtarıcı ilaç'),
                    AppCard(
                      padding: 14,
                      radius: 16,
                      child: Column(
                        children: [
                          AppSegmented(
                            options: const ['Hayır', 'Evet'],
                            selected: _relieverIdx,
                            onChanged: (i) => setState(() => _relieverIdx = i),
                          ),
                          if (_relieverIdx == 1) ...[
                            ..._relieverChoice(ref.watch(medicationsProvider).valueOrNull ?? const []),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Expanded(child: Text('Kaç puf?', style: AppTextStyles.small)),
                                AppStepper(
                                  value: _relieverPuffs,
                                  onChanged: (v) => setState(() => _relieverPuffs = v),
                                  max: 10,
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const AppSectionHeader(title: 'Genel his'),
                    AppCard(
                      padding: 14,
                      radius: 16,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < 5; i++)
                            GestureDetector(
                              onTap: () => setState(() => _feeling = i),
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: i == _feeling ? AppColors.brand : AppColors.bgAlt,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: i == _feeling ? AppColors.brand : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  ['😣', '😕', '😐', '🙂', '😊'][i],
                                  style: const TextStyle(fontSize: 28),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: AppButton(
                label: _saving ? 'Kaydediliyor…' : 'Kaydet',
                full: true,
                size: AppButtonSize.lg,
                onPressed: _saving ? null : _save,
              ),
            ),
            const CitationFooter(
              label: 'GINA 2026 Strategy Report — semptom takibi önerileri',
              url: 'https://ginasthma.org/reports/',
            ),
          ],
        ),
      ),
    );
  }

  String _todayLabel() {
    final now = DateTime.now();
    const months = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    return 'Bugün — ${now.day} ${months[now.month - 1]}';
  }
  /// Kurtarıcı olarak kullanılan inhalerlerden seçim (tek ise otomatik).
  List<Widget> _relieverChoice(List<Medication> meds) {
    final rel = meds.where((m) => m.isReliever).toList();
    if (rel.isEmpty) return const [];
    if (_relieverMedId == null || !rel.any((m) => m.id == _relieverMedId)) {
      _relieverMedId = rel.first.id;
    }
    return [
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final m in rel)
              ChoiceChip(
                label: Text(m.name),
                selected: _relieverMedId == m.id,
                onSelected: (_) => setState(() => _relieverMedId = m.id),
              ),
          ],
        ),
      ),
    ];
  }

}

class _SymptomSlider extends StatelessWidget {
  const _SymptomSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String icon;
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  static const _levels = ['Yok', 'Hafif', 'Orta', 'Şiddetli'];
  static const _colors = [AppColors.line, AppColors.green, AppColors.yellow, AppColors.red];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: 14,
        radius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: AppTextStyles.bodyBold)),
                AppPill(
                  text: _levels[value],
                  background: _colors[value].withValues(alpha: 0.18),
                  color: value == 0 ? AppColors.ink3 : _colors[value],
                  size: PillSize.sm,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < _levels.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onChanged(i),
                      child: Container(
                        margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: i == value ? _colors[i] : AppColors.bgAlt,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _levels[i],
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: i == value
                                ? (i == 0 ? AppColors.ink2 : Colors.white)
                                : AppColors.ink3,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

}
