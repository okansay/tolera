import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../common/citation_footer.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart' show trDate;
import '../common/app_card.dart';
import '../common/app_top_bar.dart';

/// Alt sayfalar için ortak iskelet: üst çubuk + kaydırılabilir gövde + alt eylem.
class AitPage extends StatelessWidget {
  const AitPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.bottom,
    this.trailing,
    this.showBack = true,
    this.refs,
    this.extraRefs = const [],
  });

  /// Tıklanabilir kaynaklar (Apple 1.4.1) — references.dart anahtarları.
  final List<String>? refs;
  final List<(String, String)> extraRefs;

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? bottom;
  final Widget? trailing;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: title,
              subtitle: subtitle,
              trailing: trailing,
              onBack: showBack
                  ? () => context.canPop() ? context.pop() : context.go('/home/dashboard')
                  : null,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  ...children,
                  if (refs != null || extraRefs.isNotEmpty)
                    Citations(refs ?? const [], extra: extraRefs),
                ],
              ),
            ),
            if (bottom != null)
              Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: bottom),
          ],
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.top = 18});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 8),
        child: Text(text.toUpperCase(), style: AppTextStyles.sectionLabel),
      );
}

class InfoBox extends StatelessWidget {
  const InfoBox(this.text, {super.key, this.color = AppColors.brandSoft, this.icon = Icons.info_outline_rounded, this.fg = AppColors.ink2});
  final String text;
  final Color color;
  final Color fg;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppTextStyles.small.copyWith(color: fg))),
        ]),
      );
}

/// Tekli seçim çipleri
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in options.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: value == e.key,
              onSelected: (_) => onChanged(e.key),
              selectedColor: AppColors.brandSoft,
              labelStyle: AppTextStyles.small.copyWith(
                  color: value == e.key ? AppColors.brand : AppColors.ink2,
                  fontWeight: value == e.key ? FontWeight.w700 : FontWeight.w500),
              side: BorderSide(color: value == e.key ? AppColors.brand : AppColors.line),
              backgroundColor: AppColors.card,
              showCheckmark: false,
            ),
        ],
      );
}

/// Çoklu seçim çipleri
class MultiChoice extends StatelessWidget {
  const MultiChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.accent = AppColors.brand,
    this.accentSoft = AppColors.brandSoft,
  });
  final Map<String, String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final Color accent;
  final Color accentSoft;
  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in options.entries)
            FilterChip(
              label: Text(e.value),
              selected: selected.contains(e.key),
              onSelected: (on) {
                final s = {...selected};
                on ? s.add(e.key) : s.remove(e.key);
                onChanged(s);
              },
              selectedColor: accentSoft,
              checkmarkColor: accent,
              labelStyle: AppTextStyles.small.copyWith(
                  color: selected.contains(e.key) ? accent : AppColors.ink2),
              side: BorderSide(color: selected.contains(e.key) ? accent : AppColors.line),
              backgroundColor: AppColors.card,
            ),
        ],
      );
}

/// 0–3 belirti şiddeti seçici
class Severity03 extends StatelessWidget {
  const Severity03({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final int? value;
  final ValueChanged<int> onChanged;
  static const _labels = ['Yok', 'Hafif', 'Orta', 'Şiddetli'];
  static const _colors = [AppColors.green, Color(0xFF9CC46B), AppColors.yellow, AppColors.red];
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppTextStyles.bodyBold),
          const SizedBox(height: 6),
          Row(children: [
            for (var i = 0; i < 4; i++) ...[
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: value == i ? _colors[i].withValues(alpha: .18) : AppColors.card,
                      border: Border.all(color: value == i ? _colors[i] : AppColors.line, width: value == i ? 2 : 1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(children: [
                      Text('$i', style: AppTextStyles.bodyBold.copyWith(color: value == i ? _colors[i] : AppColors.ink3)),
                      Text(_labels[i], style: AppTextStyles.caption),
                    ]),
                  ),
                ),
              ),
              if (i < 3) const SizedBox(width: 6),
            ],
          ]),
        ]),
      );
}

/// 0–100 VAS kaydırıcısı
class VasSlider extends StatelessWidget {
  const VasSlider({super.key, required this.label, required this.value, required this.onChanged, this.left = 'Hiç rahatsız etmiyor', this.right = 'Çok rahatsız ediyor'});
  final String label;
  final int? value;
  final ValueChanged<int> onChanged;
  final String left;
  final String right;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: AppTextStyles.bodyBold)),
            Text(value == null ? '—' : '$value', style: AppTextStyles.bodyBold.copyWith(color: AppColors.brand)),
          ]),
          Slider(
            value: (value ?? 0).toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            onChanged: (v) => onChanged(v.round()),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(left, style: AppTextStyles.caption),
            Text(right, style: AppTextStyles.caption),
          ]),
        ]),
      );
}

class LoadingBox extends StatelessWidget {
  const LoadingBox({super.key});
  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
}

class ErrorBox extends StatelessWidget {
  const ErrorBox(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(apiErrorMessage(error, fallback: 'Veriler yüklenemedi.'), textAlign: TextAlign.center, style: AppTextStyles.body),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ]),
      );
}

void showSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: error ? AppColors.red : AppColors.ink,
    behavior: SnackBarBehavior.floating,
  ));
}

Future<DateTime?> pickDate(BuildContext context, DateTime initial, {DateTime? first, DateTime? last}) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first ?? DateTime(2015),
    lastDate: last ?? DateTime.now().add(const Duration(days: 365 * 6)),
    locale: const Locale('tr'),
  );
}

Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final d = await pickDate(context, initial, last: DateTime.now());
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

/// Tarih seçme satırı
class DateField extends StatelessWidget {
  const DateField({required this.label, required this.value, required this.onPick, this.hint, this.enabled = true});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final String? hint;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          padding: 14,
          onTap: enabled
              ? () async {
                  final d = await pickDate(context, value ?? DateTime.now());
                  if (d != null) onPick(d);
                }
              : null,
          child: Row(children: [
            Expanded(child: Text(label, style: AppTextStyles.body)),
            Text(value == null ? (hint ?? 'Seç') : trDate(value!),
                style: AppTextStyles.bodyBold.copyWith(color: value == null ? AppColors.ink3 : AppColors.ink)),
            if (enabled) const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
          ]),
        ),
      );
}
