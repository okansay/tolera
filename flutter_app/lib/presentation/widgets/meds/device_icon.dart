import 'package:flutter/material.dart';

/// İlaç cihazı simgeleri — cihazın genel şekli (marka görseli değil).
///
/// 48×48 tasarım ızgarasında çizilir, istenen boyuta ölçeklenir. Tek renk:
/// açık dolgu + kontur, seçili/seçisiz durumda yalnızca renk değişir.
/// `kind`: medDevices anahtarları (pmdi, diskus, …) ya da hazne seçenekleri
/// (spacer_mask, spacer_mouthpiece, spacer_none).
class DeviceIcon extends StatelessWidget {
  const DeviceIcon(this.kind, {super.key, this.size = 40, this.color = const Color(0xFF0B5FFF)});

  final String kind;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DevicePainter(kind, color)),
    );
  }
}

class _DevicePainter extends CustomPainter {
  _DevicePainter(this.kind, this.color);

  final String kind;
  final Color color;

  late Paint _stroke;
  late Paint _fill;
  late Paint _solid;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48.0;
    canvas.scale(s, s);
    _stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    _fill = Paint()..color = color.withValues(alpha: 0.14);
    _solid = Paint()..color = color;

    switch (kind) {
      case 'pmdi':
      case 'MDI':
        _pmdi(canvas, const Offset(0, 0));
      case 'diskus':
        _diskus(canvas);
      case 'turbuhaler':
        _turbuhaler(canvas);
      case 'capsule':
        _capsuleInhaler(canvas);
      case 'ellipta':
        _ellipta(canvas);
      case 'dpi':
      case 'DPI':
        _genericDpi(canvas);
      case 'respimat':
        _respimat(canvas);
      case 'nebulizer':
        _nebulizer(canvas);
      case 'tablet':
      case 'oral':
        _tablets(canvas);
      case 'syrup':
        _syrup(canvas);
      case 'injection':
        _syringe(canvas);
      case 'nasal':
        _nasal(canvas);
      case 'spacer_mask':
        _spacer(canvas, mask: true);
      case 'spacer_mouthpiece':
        _spacer(canvas, mask: false);
      case 'spacer_none':
        _pmdi(canvas, const Offset(6, 0));
      default:
        _tablets(canvas);
    }
  }

  void _shape(Canvas c, Path p) {
    c.drawPath(p, _fill);
    c.drawPath(p, _stroke);
  }

  RRect _rr(double l, double t, double w, double h, double r) =>
      RRect.fromLTRBR(l, t, l + w, t + h, Radius.circular(r));

  // Basınçlı sprey: dik kutu (kanister) + L gövde + ağızlık.
  void _pmdi(Canvas c, Offset o) {
    c.save();
    c.translate(o.dx, o.dy);
    _shape(c, Path()..addRRect(_rr(20, 4, 10, 18, 3))); // kanister
    final body = Path()
      ..moveTo(18, 14)
      ..lineTo(32, 14)
      ..lineTo(32, 40)
      ..quadraticBezierTo(32, 43, 29, 43)
      ..lineTo(10, 43)
      ..quadraticBezierTo(7, 43, 7, 40)
      ..lineTo(7, 33)
      ..quadraticBezierTo(7, 30, 10, 30)
      ..lineTo(18, 30)
      ..close();
    _shape(c, body);
    c.drawLine(const Offset(7, 36.5), const Offset(3, 36.5), _stroke); // ağızlık ucu
    c.restore();
  }

  // Diskus: yuvarlak disk, sağda kol, solda ağızlık.
  void _diskus(Canvas c) {
    _shape(c, Path()..addOval(Rect.fromCircle(center: const Offset(25, 25), radius: 17)));
    c.drawCircle(const Offset(25, 25), 9, _stroke);
    _shape(c, Path()..addRRect(_rr(4, 21, 7, 8, 2))); // ağızlık
    c.drawLine(const Offset(33, 13), const Offset(38, 9), _stroke); // kol
    c.drawCircle(const Offset(25, 25), 2.2, _solid);
  }

  // Turbuhaler: uzun silindir, üstte ağızlık, altta tırtıklı döner taban.
  void _turbuhaler(Canvas c) {
    _shape(c, Path()..addRRect(_rr(17, 4, 14, 8, 3))); // ağızlık
    _shape(c, Path()..addRRect(_rr(15, 11, 18, 22, 3))); // gövde
    _shape(c, Path()..addRRect(_rr(13, 33, 22, 11, 3))); // döner taban
    for (var x = 17.0; x <= 31; x += 4.5) {
      c.drawLine(Offset(x, 35.5), Offset(x, 41.5), _stroke);
    }
  }

  // Kapsüllü inhaler: oval gövde içinde kapsül, üstte ağızlık.
  void _capsuleInhaler(Canvas c) {
    _shape(c, Path()..addRRect(_rr(18, 4, 12, 9, 3)));
    _shape(c, Path()..addRRect(_rr(10, 12, 28, 32, 11)));
    final cap = _rr(17, 24, 14, 7, 3.5);
    c.drawRRect(cap, _stroke);
    c.drawLine(const Offset(24, 24), const Offset(24, 31), _stroke);
  }

  // Ellipta: yassı, yuvarlatılmış gövde + yarım daire kapak.
  void _ellipta(Canvas c) {
    _shape(c, Path()..addRRect(_rr(6, 14, 36, 24, 12)));
    final cover = Path()
      ..moveTo(6, 26)
      ..arcToPoint(const Offset(30, 26), radius: const Radius.circular(12), clockwise: true);
    c.drawPath(cover, _stroke);
    _shape(c, Path()..addRRect(_rr(36, 21, 7, 10, 2.5))); // ağızlık
  }

  // Diğer toz inhaler: yuvarlatılmış dikdörtgen + ağızlık + sayaç penceresi.
  void _genericDpi(Canvas c) {
    _shape(c, Path()..addRRect(_rr(18, 4, 12, 8, 3)));
    _shape(c, Path()..addRRect(_rr(12, 11, 24, 33, 7)));
    c.drawRRect(_rr(19, 26, 10, 7, 2), _stroke);
  }

  // Respimat: gövde + şeffaf alt hazne + üstte kapak.
  void _respimat(Canvas c) {
    _shape(c, Path()..addRRect(_rr(16, 4, 16, 9, 4))); // kapak
    _shape(c, Path()..addRRect(_rr(14, 12, 20, 18, 4)));
    c.drawRRect(_rr(15, 30, 18, 14, 4), _stroke); // şeffaf taban
    c.drawLine(const Offset(19, 35), const Offset(29, 35), _stroke);
  }

  // Nebülizatör: maske + hazne + hortum.
  void _nebulizer(Canvas c) {
    final mask = Path()
      ..moveTo(10, 6)
      ..quadraticBezierTo(24, 2, 38, 6)
      ..quadraticBezierTo(42, 18, 32, 26)
      ..lineTo(16, 26)
      ..quadraticBezierTo(6, 18, 10, 6)
      ..close();
    _shape(c, mask);
    _shape(c, Path()..addRRect(_rr(18, 26, 12, 12, 3))); // ilaç haznesi
    final hose = Path()
      ..moveTo(24, 38)
      ..quadraticBezierTo(24, 46, 34, 45)
      ..lineTo(44, 45);
    c.drawPath(hose, _stroke);
  }

  void _tablets(Canvas c) {
    _shape(c, Path()..addOval(Rect.fromCircle(center: const Offset(17, 29), radius: 11)));
    c.drawLine(const Offset(9, 29), const Offset(25, 29), _stroke);
    c.save();
    c.translate(32, 17);
    c.rotate(-0.7);
    final cap = _rr(-6, -12, 12, 24, 6);
    _shape(c, Path()..addRRect(cap));
    c.drawLine(const Offset(-6, 0), const Offset(6, 0), _stroke);
    c.restore();
  }

  void _syrup(Canvas c) {
    _shape(c, Path()..addRRect(_rr(18, 4, 12, 7, 2))); // kapak
    final bottle = Path()
      ..moveTo(19, 11)
      ..lineTo(29, 11)
      ..lineTo(29, 15)
      ..quadraticBezierTo(37, 18, 37, 26)
      ..lineTo(37, 41)
      ..quadraticBezierTo(37, 44, 34, 44)
      ..lineTo(14, 44)
      ..quadraticBezierTo(11, 44, 11, 41)
      ..lineTo(11, 26)
      ..quadraticBezierTo(11, 18, 19, 15)
      ..close();
    _shape(c, bottle);
    c.drawRRect(_rr(15, 27, 18, 10, 2), _stroke); // etiket
  }

  void _syringe(Canvas c) {
    c.save();
    c.translate(24, 24);
    c.rotate(-0.785);
    _shape(c, Path()..addRRect(_rr(-5, -12, 10, 24, 2))); // gövde
    c.drawLine(const Offset(0, 12), const Offset(0, 20), _stroke); // iğne
    c.drawLine(const Offset(0, -12), const Offset(0, -18), _stroke); // piston
    c.drawLine(const Offset(-5, -19), const Offset(5, -19), _stroke);
    c.drawLine(const Offset(-8, -12), const Offset(8, -12), _stroke);
    for (var y = -6.0; y <= 6; y += 4) {
      c.drawLine(Offset(-5, y), Offset(-1, y), _stroke);
    }
    c.restore();
  }

  void _nasal(Canvas c) {
    final tip = Path()
      ..moveTo(22, 4)
      ..lineTo(26, 4)
      ..lineTo(28, 16)
      ..lineTo(20, 16)
      ..close();
    _shape(c, tip);
    _shape(c, Path()..addRRect(_rr(15, 16, 18, 5, 2))); // omuz
    _shape(c, Path()..addRRect(_rr(16, 21, 16, 23, 4))); // şişe
  }

  // Aracı hazne: basınçlı sprey + tüp + maske/ağızlık.
  void _spacer(Canvas c, {required bool mask}) {
    // Sağda küçük basınçlı sprey
    _shape(c, Path()..addRRect(_rr(39, 12, 6, 11, 2)));
    _shape(c, Path()..addRRect(_rr(36, 20, 9, 12, 2)));
    // Tüp
    _shape(c, Path()..addRRect(_rr(13, 18, 24, 16, 7)));
    if (mask) {
      final m = Path()
        ..moveTo(13, 20)
        ..quadraticBezierTo(4, 18, 3, 26)
        ..quadraticBezierTo(4, 34, 13, 32)
        ..close();
      _shape(c, m);
    } else {
      _shape(c, Path()..addRRect(_rr(5, 22, 9, 8, 2.5)));
    }
  }

  @override
  bool shouldRepaint(covariant _DevicePainter old) => old.kind != kind || old.color != color;
}
