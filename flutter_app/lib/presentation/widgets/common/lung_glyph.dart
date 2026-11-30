import 'package:flutter/material.dart';

/// Stylised lungs glyph drawn with [CustomPaint].
///
/// Material doesn't ship a clean "lungs" icon at the size + weight we want
/// for the welcome hero, so we draw one: a short trachea, a Y-shaped
/// bronchi bifurcation, and two symmetric leaf-like lobes. All strokes,
/// rounded caps, single colour — reads cleanly at any size from 24 (chip)
/// to 96 (hero).
class LungGlyph extends StatelessWidget {
  const LungGlyph({
    super.key,
    this.size = 72,
    this.color = Colors.white,
    this.strokeScale = 1.0,
  });

  final double size;
  final Color color;

  /// Multiplier on the stroke width — bump up for bolder marks at small sizes,
  /// drop below 1 if the glyph reads too heavy on a coloured background.
  final double strokeScale;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LungPainter(color: color, strokeScale: strokeScale),
      ),
    );
  }
}

class _LungPainter extends CustomPainter {
  _LungPainter({required this.color, required this.strokeScale});

  final Color color;
  final double strokeScale;

  @override
  void paint(Canvas canvas, Size size) {
    // Author the geometry on a 100×100 grid then scale; same trick the
    // BrandMark uses so the glyph is resolution-agnostic.
    final s = size.width / 100.0;
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 6 * strokeScale;
    final fill = Paint()..color = color.withValues(alpha: 0.18);

    // ── Trachea (vertical line at top centre) + Y bifurcation
    canvas.drawLine(const Offset(50, 12), const Offset(50, 38), stroke);
    canvas.drawLine(const Offset(50, 38), const Offset(35, 50), stroke);
    canvas.drawLine(const Offset(50, 38), const Offset(65, 50), stroke);

    // ── Left lobe — a "leaf" closed via two cubic curves.
    //
    // The lobe hugs the bronchus stem at top, balloons outward and downward,
    // and tucks back under so it reads as a lung, not a balloon.
    final leftLobe = Path()
      ..moveTo(35, 50)
      // Outer sweep: down-left then around the bottom
      ..cubicTo(18, 52, 12, 70, 18, 84)
      ..cubicTo(24, 94, 36, 92, 42, 82)
      // Inner edge back up to the bronchus tip
      ..cubicTo(44, 72, 42, 60, 38, 52)
      ..close();
    canvas.drawPath(leftLobe, fill);
    canvas.drawPath(leftLobe, stroke);

    // ── Right lobe — mirror of the left.
    final rightLobe = Path()
      ..moveTo(65, 50)
      ..cubicTo(82, 52, 88, 70, 82, 84)
      ..cubicTo(76, 94, 64, 92, 58, 82)
      ..cubicTo(56, 72, 58, 60, 62, 52)
      ..close();
    canvas.drawPath(rightLobe, fill);
    canvas.drawPath(rightLobe, stroke);
  }

  @override
  bool shouldRepaint(covariant _LungPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeScale != strokeScale;
}
