// Ekip seçimi için karakter tarzı örnekleri (yalnızca önizleme; uygulamaya girmez).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const skin = Color(0xFFFFD9C2);
const skinShade = Color(0xFFF5BFA0);
const blush = Color(0x99FF9A9A);
const eyeC = Color(0xFF2B2440);
const mouthC = Color(0xFFD9506A);

class Style {
  const Style({
    required this.name,
    required this.headR,
    required this.bodyH,
    required this.eyeR,
    required this.eyeY,
    required this.eyeGap,
    this.outline = false,
    this.hoodie = false,
  });
  final String name;
  final double headR, bodyH, eyeR, eyeY, eyeGap;
  final bool outline, hoodie;
}

void fill(Canvas c, Path p, Color col, {bool outline = false, double w = 3}) {
  c.drawPath(p, Paint()..color = col);
  if (outline) {
    c.drawPath(p, Paint()
      ..color = const Color(0xFF4A3B4F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round);
  }
}

Path circle(Offset c, double r) => Path()..addOval(Rect.fromCircle(center: c, radius: r));
Path oval(Offset c, double w, double h) => Path()..addOval(Rect.fromCenter(center: c, width: w, height: h));
Path rrect(Rect r, double rad) => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)));

void drawKid(Canvas c, Offset base, Style s, bool girl, {String mood = 'smile', double breath = 0}) {
  final o = s.outline;
  final shirt = girl ? const Color(0xFFFF8FB4) : const Color(0xFF5AA9FF);
  final shirt2 = girl ? const Color(0xFFFFC2D6) : const Color(0xFFA9D3FF);
  final pants = girl ? const Color(0xFF9B7FD6) : const Color(0xFF3F5B8C);
  final hair = girl ? const Color(0xFF7A4528) : const Color(0xFF4B3022);
  final hairHi = girl ? const Color(0xFFA0613C) : const Color(0xFF6D4A36);
  final r = s.headR;
  final bodyW = r * 1.25 + breath * 6;
  final hipY = base.dy - r * 0.95;
  final shoulderY = hipY - s.bodyH;
  final head = Offset(base.dx, shoulderY - r * 0.82);

  // Bacaklar + ayakkabı
  for (final sg in [-1.0, 1.0]) {
    final leg = rrect(Rect.fromCenter(center: Offset(base.dx + sg * r * 0.3, hipY + r * 0.42),
        width: r * 0.42, height: r * 0.9), r * 0.2);
    fill(c, leg, pants, outline: o);
    fill(c, oval(Offset(base.dx + sg * r * 0.36, base.dy - r * 0.06), r * 0.62, r * 0.32),
        girl ? const Color(0xFFFF5C8A) : const Color(0xFF2E3A59), outline: o);
  }
  // Kollar (arkada)
  for (final sg in [-1.0, 1.0]) {
    final sx = base.dx + sg * bodyW * 0.48;
    final arm = Path()
      ..moveTo(sx, shoulderY + r * 0.15)
      ..quadraticBezierTo(sx + sg * r * 0.45, shoulderY + s.bodyH * 0.45, sx + sg * r * 0.3, shoulderY + s.bodyH * 0.8);
    c.drawPath(arm, Paint()
      ..color = shirt
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.3
      ..strokeCap = StrokeCap.round);
    fill(c, circle(Offset(sx + sg * r * 0.3, shoulderY + s.bodyH * 0.84), r * 0.17), skin, outline: o, w: 2.4);
  }
  // Gövde (armut biçimli, yumuşak)
  final body = Path()
    ..moveTo(base.dx - bodyW * 0.42, shoulderY + r * 0.1)
    ..quadraticBezierTo(base.dx, shoulderY - r * 0.12, base.dx + bodyW * 0.42, shoulderY + r * 0.1)
    ..quadraticBezierTo(base.dx + bodyW * 0.62, hipY, base.dx + bodyW * 0.5, hipY + r * 0.12)
    ..lineTo(base.dx - bodyW * 0.5, hipY + r * 0.12)
    ..quadraticBezierTo(base.dx - bodyW * 0.62, hipY, base.dx - bodyW * 0.42, shoulderY + r * 0.1)
    ..close();
  fill(c, body, shirt, outline: o);
  if (girl) {
    // Etek / tunik ucu
    final skirt = Path()
      ..moveTo(base.dx - bodyW * 0.55, hipY - r * 0.1)
      ..lineTo(base.dx + bodyW * 0.55, hipY - r * 0.1)
      ..quadraticBezierTo(base.dx + bodyW * 0.72, hipY + r * 0.3, base.dx + bodyW * 0.6, hipY + r * 0.34)
      ..lineTo(base.dx - bodyW * 0.6, hipY + r * 0.34)
      ..quadraticBezierTo(base.dx - bodyW * 0.72, hipY + r * 0.3, base.dx - bodyW * 0.55, hipY - r * 0.1)
      ..close();
    fill(c, skirt, shirt, outline: o);
    // Kalp
    final hc = Offset(base.dx, shoulderY + s.bodyH * 0.42);
    final heart = Path()
      ..moveTo(hc.dx, hc.dy + r * 0.12)
      ..cubicTo(hc.dx - r * 0.22, hc.dy - r * 0.02, hc.dx - r * 0.1, hc.dy - r * 0.2, hc.dx, hc.dy - r * 0.06)
      ..cubicTo(hc.dx + r * 0.1, hc.dy - r * 0.2, hc.dx + r * 0.22, hc.dy - r * 0.02, hc.dx, hc.dy + r * 0.12);
    fill(c, heart, Colors.white.withValues(alpha: 0.9));
  } else {
    // Yıldız
    final sc = Offset(base.dx, shoulderY + s.bodyH * 0.42);
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r * 0.18 : r * 0.08;
      final p = sc + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    fill(c, star, const Color(0xFFFFD45C));
  }
  // Yaka
  fill(c, oval(Offset(base.dx, shoulderY + r * 0.05), r * 0.5, r * 0.22), shirt2);

  // ── Baş ──
  if (s.hoodie) {
    // Kapüşon (arkada) + kulaklar
    final hood = girl ? const Color(0xFFFFB3CC) : const Color(0xFFB9DBFF);
    if (girl) {
      for (final sg in [-1.0, 1.0]) {
        fill(c, oval(head + Offset(sg * r * 0.45, -r * 1.25), r * 0.42, r * 1.0), hood, outline: o);
        fill(c, oval(head + Offset(sg * r * 0.45, -r * 1.22), r * 0.2, r * 0.7), const Color(0xFFFF8FB4));
      }
    } else {
      for (final sg in [-1.0, 1.0]) {
        fill(c, circle(head + Offset(sg * r * 0.78, -r * 0.82), r * 0.32), hood, outline: o);
        fill(c, circle(head + Offset(sg * r * 0.78, -r * 0.82), r * 0.16), const Color(0xFF8CC2FF));
      }
    }
    fill(c, circle(head, r * 1.12), hood, outline: o);
  } else if (girl) {
    // Uzun saç arkada
    fill(c, rrect(Rect.fromLTRB(head.dx - r * 1.08, head.dy - r * 0.5, head.dx + r * 1.08, head.dy + r * 1.05), r * 0.6), hair, outline: o);
  }
  if (!s.hoodie && girl && s.name.contains('Topuz')) {
    for (final sg in [-1.0, 1.0]) {
      fill(c, circle(head + Offset(sg * r * 0.78, -r * 0.82), r * 0.38), hair, outline: o);
    }
  }
  // Kulaklar
  if (!s.hoodie) {
    for (final sg in [-1.0, 1.0]) {
      fill(c, circle(head + Offset(sg * r * 0.98, r * 0.1), r * 0.2), skinShade, outline: o, w: 2.4);
    }
  }
  // Yüz (alt kısmı biraz geniş — bebeksi yanaklar)
  final face = Path()
    ..addOval(Rect.fromCenter(center: head + Offset(0, r * 0.05), width: r * 1.92, height: r * 1.84));
  fill(c, face, skin, outline: o);

  // Saç üstü / perçem
  if (!s.hoodie) {
    final cap = Path()
      ..moveTo(head.dx - r * 0.98, head.dy + r * 0.05)
      ..cubicTo(head.dx - r * 1.05, head.dy - r * 1.25, head.dx + r * 1.05, head.dy - r * 1.25, head.dx + r * 0.98, head.dy + r * 0.05);
    if (girl) {
      cap
        ..quadraticBezierTo(head.dx + r * 0.75, head.dy - r * 0.42, head.dx + r * 0.25, head.dy - r * 0.38)
        ..quadraticBezierTo(head.dx + r * 0.05, head.dy - r * 0.62, head.dx - r * 0.2, head.dy - r * 0.36)
        ..quadraticBezierTo(head.dx - r * 0.75, head.dy - r * 0.42, head.dx - r * 0.98, head.dy + r * 0.05);
    } else {
      final pts = [0.7, 0.4, 0.1, -0.2, -0.5, -0.8];
      for (var i = 0; i < pts.length; i++) {
        final x = pts[i];
        cap.quadraticBezierTo(head.dx + r * (x + 0.15), head.dy - r * (i.isEven ? 0.25 : 0.4),
            head.dx + r * x, head.dy - r * (i.isEven ? 0.5 : 0.42));
      }
      cap.quadraticBezierTo(head.dx - r * 0.95, head.dy - r * 0.35, head.dx - r * 0.98, head.dy + r * 0.05);
    }
    cap.close();
    fill(c, cap, hair, outline: o);
    // Parıltı
    c.drawArc(Rect.fromCircle(center: head + Offset(-r * 0.1, -r * 0.05), radius: r * 0.82), -2.4, 0.7, false,
        Paint()
          ..color = hairHi
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.09
          ..strokeCap = StrokeCap.round);
    if (!girl) {
      final tuft = Path()
        ..moveTo(head.dx - r * 0.05, head.dy - r * 0.98)
        ..quadraticBezierTo(head.dx + r * 0.1, head.dy - r * 1.45, head.dx + r * 0.42, head.dy - r * 1.3)
        ..quadraticBezierTo(head.dx + r * 0.22, head.dy - r * 1.18, head.dx + r * 0.22, head.dy - r * 0.96)
        ..close();
      fill(c, tuft, hair, outline: o);
    }
    if (girl) {
      // Kurdele / toka
      final bc = head + Offset(r * 0.62, -r * 0.72);
      for (final sg in [-1.0, 1.0]) {
        final w = Path()
          ..moveTo(bc.dx, bc.dy)
          ..lineTo(bc.dx + sg * r * 0.34, bc.dy - r * 0.2)
          ..quadraticBezierTo(bc.dx + sg * r * 0.42, bc.dy, bc.dx + sg * r * 0.34, bc.dy + r * 0.2)
          ..close();
        fill(c, w, const Color(0xFFFF4F8B), outline: o, w: 2.2);
      }
      fill(c, circle(bc, r * 0.1), const Color(0xFFE23673));
    }
  } else {
    // Kapüşondan taşan perçem
    final fr = Path()
      ..moveTo(head.dx - r * 0.75, head.dy - r * 0.35)
      ..quadraticBezierTo(head.dx, head.dy - r * 0.95, head.dx + r * 0.75, head.dy - r * 0.35)
      ..quadraticBezierTo(head.dx + r * 0.35, head.dy - r * 0.48, head.dx, head.dy - r * 0.36)
      ..quadraticBezierTo(head.dx - r * 0.35, head.dy - r * 0.48, head.dx - r * 0.75, head.dy - r * 0.35)
      ..close();
    fill(c, fr, hair);
  }

  // Gözler — iri, yüzün alt yarısına yakın, aralıklı
  for (final sg in [-1.0, 1.0]) {
    final e = head + Offset(sg * r * s.eyeGap, r * s.eyeY);
    if (mood == 'closed') {
      c.drawArc(Rect.fromCenter(center: e, width: s.eyeR * 2.2, height: s.eyeR * 1.4), 0.2, math.pi - 0.4, false,
          Paint()
            ..color = eyeC
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.07
            ..strokeCap = StrokeCap.round);
    } else {
      fill(c, oval(e, s.eyeR * 1.7, s.eyeR * 2.1), eyeC);
      // İris rengi halkası
      fill(c, oval(e + Offset(0, s.eyeR * 0.25), s.eyeR * 1.2, s.eyeR * 1.1), const Color(0xFF6B4A8C).withValues(alpha: 0.55));
      fill(c, circle(e + Offset(s.eyeR * 0.3, -s.eyeR * 0.45), s.eyeR * 0.42), Colors.white);
      fill(c, circle(e + Offset(-s.eyeR * 0.35, s.eyeR * 0.45), s.eyeR * 0.18), Colors.white);
      if (girl) {
        for (var k = 0; k < 2; k++) {
          final a = e + Offset(sg * s.eyeR * (0.6 + k * 0.25), -s.eyeR * (0.85 - k * 0.25));
          c.drawLine(a, a + Offset(sg * s.eyeR * 0.45, -s.eyeR * 0.35), Paint()
            ..color = eyeC
            ..strokeWidth = r * 0.055
            ..strokeCap = StrokeCap.round);
        }
      }
    }
    // Allık
    fill(c, oval(head + Offset(sg * r * (s.eyeGap + 0.2), r * (s.eyeY + 0.33)), r * 0.36, r * 0.2), blush);
  }
  // Ağız
  final m = head + Offset(0, r * (s.eyeY + 0.38));
  if (mood == 'smile' || mood == 'closed') {
    final mp = Path()
      ..moveTo(m.dx - r * 0.16, m.dy - r * 0.04)
      ..quadraticBezierTo(m.dx, m.dy + r * 0.2, m.dx + r * 0.16, m.dy - r * 0.04)
      ..quadraticBezierTo(m.dx, m.dy + r * 0.04, m.dx - r * 0.16, m.dy - r * 0.04)
      ..close();
    fill(c, mp, mouthC);
  } else if (mood == 'pursed') {
    c.drawCircle(m, r * 0.07, Paint()
      ..color = mouthC
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.06);
  }
}

void main() {
  test('tarz örnekleri', () async {
    final out = Platform.environment['STYLE_OUT'];
    if (out == null) return;
    const styles = [
      Style(name: 'A_Sevimli_Iri_Bas', headR: 46, bodyH: 46, eyeR: 7.5, eyeY: 0.18, eyeGap: 0.4),
      Style(name: 'B_Cizgili_Cikartma', headR: 44, bodyH: 50, eyeR: 7, eyeY: 0.15, eyeGap: 0.42, outline: true),
      Style(name: 'C_Topuz_Minik', headR: 42, bodyH: 54, eyeR: 6.2, eyeY: 0.12, eyeGap: 0.38),
      Style(name: 'D_Kapusonlu_Hayvan', headR: 45, bodyH: 48, eyeR: 7.2, eyeY: 0.15, eyeGap: 0.4, hoodie: true),
    ];
    for (final s in styles) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      const w = 1200.0, h = 420.0;
      c.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
      for (var i = 0; i < 4; i++) {
        c.drawCircle(Offset(150 + i * 300.0, 210), 135, Paint()..color = const Color(0xFFEFF4FF));
      }
      final moods = ['smile', 'closed'];
      var i = 0;
      for (final girl in [true, false]) {
        for (final mood in moods) {
          drawKid(c, Offset(150 + i * 300.0, 360), s, girl, mood: mood, breath: mood == 'closed' ? 1 : 0);
          i++;
        }
      }
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/${s.name}.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
}
