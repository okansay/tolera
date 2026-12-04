import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';

/// Ortak x ekseni (aylar) üzerinde üst üste küçük paneller:
/// AİT dozu · rinit skoru · ilaç skoru · astım kontrolü · kurtarıcı · FEV1 · FeNO · sistemik reaksiyon.
class TimelinePanels extends StatelessWidget {
  const TimelinePanels({super.key, required this.months});
  final List<TimelineMonth> months;

  static const _trMonths = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

  @override
  Widget build(BuildContext context) {
    final asthmaInst = months.map((m) => m.asthmaInstrument).whereType<String>().lastOrNull;
    final panels = <_Panel>[
      _Panel('AİT dozu', 'adet/ay', [for (final m in months) m.doses.toDouble()], true, AppColors.brand),
      _Panel('Rinit skoru (CSMS)', '0–6', [for (final m in months) m.csms], false, const Color(0xFF2563EB)),
      _Panel('İlaç skoru (dMS)', '0–3', [for (final m in months) m.dms], false, const Color(0xFFD97706)),
      _Panel('Astım kontrolü${asthmaInst != null ? ' ($asthmaInst)' : ''}', 'son değer',
          [for (final m in months) m.asthmaControl], false, const Color(0xFF7C3AED)),
      _Panel('Kurtarıcı kullanımı', 'puf/ay', [for (final m in months) m.relieverPuffs?.toDouble()], true, AppColors.red),
      _Panel('FEV1', '% beklenen', [for (final m in months) m.fev1Pct], false, const Color(0xFF059669)),
      _Panel('FeNO', 'ppb', [for (final m in months) m.feno], false, const Color(0xFF9333EA)),
      _Panel('Sistemik reaksiyon', 'adet', [for (final m in months) m.systemic.toDouble()], true, const Color(0xFFB91C1C)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final p in panels) _PanelRow(p),
      Padding(
        padding: const EdgeInsets.only(left: 96, top: 2),
        child: Row(children: [
          for (final (i, m) in months.indexed)
            Expanded(
              child: Text(
                (months.length > 8 && i.isOdd) ? '' : _label(m.month),
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(fontSize: 11),
              ),
            ),
        ]),
      ),
    ]);
  }

  static String _label(String ym) {
    final p = ym.split('-');
    final m = int.tryParse(p[1]) ?? 1;
    return m == 1 ? '${_trMonths[0]}\n${p[0].substring(2)}' : _trMonths[m - 1];
  }
}

class _Panel {
  _Panel(this.title, this.unit, this.values, this.bar, this.color);
  final String title;
  final String unit;
  final List<double?> values;
  final bool bar;
  final Color color;
}

class _PanelRow extends StatelessWidget {
  const _PanelRow(this.p);
  final _Panel p;
  @override
  Widget build(BuildContext context) {
    final nums = p.values.whereType<double>();
    final hasData = nums.any((v) => v > 0) || (!p.bar && nums.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(
          width: 96,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.title, style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink2), maxLines: 2),
            Text(p.unit, style: AppTextStyles.caption.copyWith(fontSize: 11)),
          ]),
        ),
        Expanded(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.card,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: hasData
                ? CustomPaint(painter: _PanelPainter(p))
                : Center(child: Text('veri yok', style: AppTextStyles.caption.copyWith(fontSize: 12))),
          ),
        ),
      ]),
    );
  }
}

class _PanelPainter extends CustomPainter {
  _PanelPainter(this.p);
  final _Panel p;

  @override
  void paint(Canvas canvas, Size size) {
    final n = p.values.length;
    if (n == 0) return;
    final nums = p.values.whereType<double>().toList();
    final hi = nums.isEmpty ? 1.0 : nums.reduce((a, b) => a > b ? a : b);
    final top = hi <= 0 ? 1.0 : hi;
    final step = size.width / n;
    final paint = Paint()..color = p.color;
    final tp = TextPainter(
      text: TextSpan(text: _fmt(top), style: const TextStyle(fontSize: 11, color: AppColors.ink3)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, const Offset(3, 1));
    Offset? prev;
    for (var i = 0; i < n; i++) {
      final v = p.values[i];
      final cx = step * (i + 0.5);
      if (v == null) {
        if (!p.bar) prev = null;
        continue;
      }
      final h = (v / top) * (size.height - 10);
      if (p.bar) {
        final w = (step * 0.55).clamp(2.0, 18.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(cx - w / 2, size.height - 3 - h, w, h < 1 && v > 0 ? 1 : h),
              const Radius.circular(2)),
          paint,
        );
      } else {
        final pt = Offset(cx, size.height - 4 - h);
        if (prev != null) {
          canvas.drawLine(prev, pt, paint..strokeWidth = 1.6);
        }
        canvas.drawCircle(pt, 2.4, paint);
        prev = pt;
      }
    }
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  @override
  bool shouldRepaint(covariant _PanelPainter old) => old.p != p;
}
