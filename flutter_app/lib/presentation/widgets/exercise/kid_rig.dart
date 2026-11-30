import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Egzersiz animasyonları için basit, eklem tabanlı çocuk figürü.
///
/// Figür tamamen vektör (CustomPainter) — asset yok, her ekran boyutunda
/// net, uygulama boyutunu büyütmez. Pozlar eklem konumlarıyla tanımlanır;
/// sahneler bu konumları ileri kinematik ([down]/[up]) ya da iki kemikli
/// IK ([ik]) ile hesaplar.
enum KidLook { boy, girl }

class KidColors {
  KidColors._();

  /// Çizilecek karakter (profildeki cinsiyete göre). Sahne çizilmeden hemen
  /// önce ayarlanır; çizim eşzamanlı olduğu için güvenlidir.
  static KidLook look = KidLook.boy;
  static bool get girl => look == KidLook.girl;

  static const skin = Color(0xFFFFD9C2);
  static const skinShade = Color(0xFFF5BFA0);
  static Color get hair => girl ? const Color(0xFF7A4528) : const Color(0xFF4B3022);
  static Color get hairShine => girl ? const Color(0xFFA0613C) : const Color(0xFF6D4A36);
  static Color get shirt => girl ? const Color(0xFFFF8FB4) : const Color(0xFF5AA9FF);
  static Color get shirtShade => girl ? const Color(0xFFE8739C) : const Color(0xFF3F8CE0);
  static Color get collar => girl ? const Color(0xFFFFC2D6) : const Color(0xFFA9D3FF);
  static Color get pants => girl ? const Color(0xFF9B7FD6) : const Color(0xFF3F5B8C);
  static Color get pantsShade => girl ? const Color(0xFF8167BF) : const Color(0xFF324A73);
  static Color get shoe => girl ? const Color(0xFFFF5C8A) : const Color(0xFF2E3A59);
  static const bow = Color(0xFFFF4F8B);
  static const mouth = Color(0xFFD9506A);
  static const cheek = Color(0x99FF9A9A);
  static const iris = Color(0x8C6B4A8C);
  static const eye = Color(0xFF2B2440);
  static const air = Color(0xFF6FB0FF);
  static const ink = Color(0xFF1F2433);
  static const accent = Color(0xFF0B5FFF);
}

enum Mouth { smile, closed, pursed, open, small }

/// Aşağı yönden ölçülen açı (radyan, + = ileri/sağ) için birim vektör.
Offset down(double a) => Offset(math.sin(a), math.cos(a));

/// Yukarı yönden ölçülen açı (radyan, + = ileri/sağ) için birim vektör.
Offset up(double a) => Offset(math.sin(a), -math.cos(a));

double lerpD(double a, double b, double t) => a + (b - a) * t;
Offset lerpO(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;
double ease(double t) => Curves.easeInOut.transform(t.clamp(0.0, 1.0));
double frac(double x) => x - x.floorToDouble();

/// İki kemikli IK. [bend] işareti dirseğin/dizin S→P çizgisinin hangi
/// tarafında kalacağını seçer. Dönüş: (eklem, uç) — hedefe erişilemezse
/// uç, erişilebilen en yakın noktadır.
(Offset, Offset) ik(Offset s, Offset p, double a, double b, {double bend = 1}) {
  final d = p - s;
  var dist = d.distance;
  if (dist < 0.0001) return (s + Offset(0, a), s);
  final n = d / dist;
  dist = dist.clamp((a - b).abs() + 0.5, a + b - 0.05);
  final x = (a * a - b * b + dist * dist) / (2 * dist);
  final h = math.sqrt(math.max(0, a * a - x * x));
  final perp = Offset(-n.dy, n.dx) * bend;
  return (s + n * x + perp * h, s + n * dist);
}

void limb(Canvas c, Offset a, Offset b, double w, Color color) {
  c.drawLine(
    a,
    b,
    Paint()
      ..color = color
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round,
  );
}

void dot(Canvas c, Offset p, double r, Color color) {
  c.drawCircle(p, r, Paint()..color = color);
}

void text(
  Canvas c,
  String s,
  Offset center, {
  double size = 16,
  Color color = KidColors.ink,
  FontWeight weight = FontWeight.w800,
  double opacity = 1,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: size,
        fontWeight: weight,
        color: color.withValues(alpha: opacity.clamp(0.0, 1.0)),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
}

/// C tarzı iri, parlak göz: koyu oval, mor iris tonu, iki parlama.
/// [up] başın "yukarı" yönü (yan görünümde gövde eksenine göre döner).
void cuteEye(Canvas c, Offset e, double er, {Offset up = const Offset(0, -1), bool lashes = false, double lashSide = 1}) {
  final ang = math.atan2(up.dy, up.dx) + math.pi / 2;
  c.save();
  c.translate(e.dx, e.dy);
  c.rotate(ang);
  c.drawOval(Rect.fromCenter(center: Offset.zero, width: er * 1.7, height: er * 2.1),
      Paint()..color = KidColors.eye);
  c.drawOval(Rect.fromCenter(center: Offset(0, er * 0.25), width: er * 1.2, height: er * 1.1),
      Paint()..color = KidColors.iris);
  c.drawCircle(Offset(er * 0.3, -er * 0.45), er * 0.42, Paint()..color = Colors.white);
  c.drawCircle(Offset(-er * 0.35, er * 0.45), er * 0.18, Paint()..color = Colors.white);
  if (lashes) {
    final lp = Paint()
      ..color = KidColors.eye
      ..strokeWidth = er * 0.32
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 2; k++) {
      final a = Offset(lashSide * er * (0.6 + k * 0.25), -er * (0.85 - k * 0.25));
      c.drawLine(a, a + Offset(lashSide * er * 0.45, -er * 0.35), lp);
    }
  }
  c.restore();
}

/// Kapalı göz (gülümseyen yay).
void closedEye(Canvas c, Offset e, double er, {Offset up = const Offset(0, -1)}) {
  final ang = math.atan2(up.dy, up.dx) + math.pi / 2;
  c.save();
  c.translate(e.dx, e.dy);
  c.rotate(ang);
  c.drawArc(Rect.fromCenter(center: Offset.zero, width: er * 2.2, height: er * 1.4), 0.2, math.pi - 0.4, false,
      Paint()
        ..color = KidColors.eye
        ..style = PaintingStyle.stroke
        ..strokeWidth = er * 0.42
        ..strokeCap = StrokeCap.round);
  c.restore();
}

/// Dolgulu küçük gülümseme.
void cuteSmile(Canvas c, Offset m, double r, {Offset up = const Offset(0, -1)}) {
  final ang = math.atan2(up.dy, up.dx) + math.pi / 2;
  c.save();
  c.translate(m.dx, m.dy);
  c.rotate(ang);
  final mp = Path()
    ..moveTo(-r * 0.16, -r * 0.04)
    ..quadraticBezierTo(0, r * 0.2, r * 0.16, -r * 0.04)
    ..quadraticBezierTo(0, r * 0.04, -r * 0.16, -r * 0.04)
    ..close();
  c.drawPath(mp, Paint()..color = KidColors.mouth);
  c.restore();
}

// ── Yan görünüm figürü ────────────────────────────────────────────────

class SideFigure {
  SideFigure({
    required this.hip,
    required this.shoulder,
    required this.elbowB,
    required this.handB,
    required this.elbowF,
    required this.handF,
    required this.kneeB,
    required this.ankleB,
    required this.kneeF,
    required this.ankleF,
    this.torsoW = 30,
    this.belly = 0,
    this.mouth = Mouth.smile,
    this.eyesClosed = false,
    this.cheekPuff = 0,
    this.headTilt = 0,
    this.armsOverBody = false,
  });

  Offset hip, shoulder, elbowB, handB, elbowF, handF, kneeB, ankleB, kneeF, ankleF;
  double torsoW;

  /// 0..1 — karın balonu (diyafram nefesi).
  double belly;
  Mouth mouth;
  bool eyesClosed;
  double cheekPuff;
  double headTilt;

  /// Sırtüstü yatarken iki el de gövdenin üstünde görünsün.
  bool armsOverBody;

  static const headR = 26.0;
  static const upperArm = 27.0;
  static const foreArm = 25.0;
  static const thigh = 33.0;
  static const shin = 33.0;
  static const torso = 58.0;

  Offset get axis {
    final d = shoulder - hip;
    return d / d.distance;
  }

  /// Gövdenin "ön" normali (yüzün baktığı taraf).
  Offset get front => Offset(-axis.dy, axis.dx);

  Offset get head => shoulder + axis * (headR + 6);
  Offset get nose => head + front * (headR * 0.98) + axis * (-headR * 0.12);
  Offset get mouthPos =>
      head + front * (headR * 0.74) + axis * (-headR * 0.46);

  /// Gövde ön yüzeyinde, kalçadan [k] oranında yukarıdaki nokta.
  Offset frontAt(double k, {double extra = 0}) =>
      hip + (shoulder - hip) * k + front * (torsoW / 2 + extra);

  /// Ayakta duran, kolları yanda bir figür.
  factory SideFigure.standing(Offset hip, {double lean = 0.03, double chest = 0}) {
    final shoulder = hip + up(lean) * (torso + chest * 1.5);
    final eB = shoulder + down(0.10) * upperArm;
    final hB = eB + down(0.28) * foreArm;
    final eF = shoulder + down(0.06) * upperArm;
    final hF = eF + down(0.22) * foreArm;
    final kB = hip + down(-0.05) * thigh;
    final aB = kB + down(-0.02) * shin;
    final kF = hip + down(0.05) * thigh;
    final aF = kF + down(0.02) * shin;
    return SideFigure(
      hip: hip,
      shoulder: shoulder,
      elbowB: eB,
      handB: hB,
      elbowF: eF,
      handF: hF,
      kneeB: kB,
      ankleB: aB,
      kneeF: kF,
      ankleF: aF,
      torsoW: 30 + chest * 5,
    );
  }

  void paint(Canvas c) {
    void backArm() {
      limb(c, shoulder + front * -2, elbowB, 11, KidColors.shirtShade);
      limb(c, elbowB, handB, 9, KidColors.skinShade);
      dot(c, handB, 5.5, KidColors.skinShade);
    }

    // Yatarken uzak kol gövdenin arkasında kalır; yalnızca eli (aşağıda)
    // göğsün üzerinde görünür — iki kol aynı omuzdan çıkıyormuş gibi durmaz.
    backArm();
    // Arka bacak
    _leg(c, kneeB, ankleB, KidColors.pantsShade);
    // Gövde
    final pelvisTop = hip + axis * 10;
    limb(c, hip, pelvisTop, torsoW, KidColors.pants);
    limb(c, pelvisTop + axis * 4, shoulder, torsoW, KidColors.shirt);
    if (belly > 0.01) {
      final center = hip + (shoulder - hip) * 0.33 + front * (torsoW / 2 - 6 + belly * 7);
      c.save();
      c.translate(center.dx, center.dy);
      c.rotate(math.atan2(axis.dy, axis.dx) + math.pi / 2);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 16 + belly * 8, height: 28 + belly * 4),
        Paint()..color = KidColors.shirt,
      );
      c.restore();
    }
    // Yaka/boyun
    limb(c, shoulder, shoulder + axis * 8, 10, KidColors.skin);
    dot(c, shoulder + front * 2, 6, KidColors.collar);
    // Ön bacak
    _leg(c, kneeF, ankleF, KidColors.pants);
    if (armsOverBody) {
      final wrist = lerpO(elbowB, handB, 0.55);
      limb(c, wrist, handB, 9, KidColors.skinShade);
      dot(c, handB, 5.5, KidColors.skinShade);
    }
    // Baş
    _headSide(c);
    // Ön kol
    limb(c, shoulder, elbowF, 12, KidColors.shirt);
    limb(c, elbowF, handF, 10, KidColors.skin);
    dot(c, handF, 6, KidColors.skin);
  }

  void _leg(Canvas c, Offset knee, Offset ankle, Color color) {
    limb(c, hip, knee, 15, color);
    limb(c, knee, ankle, 13, color);
    final d = ankle - knee;
    final n = d / d.distance;
    final fdir = Offset(n.dy, -n.dx); // ayak ucu ileri
    limb(c, ankle - fdir * 2 + n * 3, ankle + fdir * 12 + n * 3, 9, KidColors.shoe);
  }

  void _headSide(Canvas c) {
    final h = head;
    const r = headR;
    final f = front;
    final u = axis; // baş için "yukarı"
    // Baş merkezine göre nokta: a → ileri (yüz yönü), b → yukarı
    Offset p(double a, double b) => h + f * (r * a) + u * (r * b);
    final hairPaint = Paint()..color = KidColors.hair;

    if (KidColors.girl) {
      // Sırta dökülen uzun saç (yüzün arkasında)
      final back = Path()
        ..moveTo(p(-0.25, 0.92).dx, p(-0.25, 0.92).dy)
        ..quadraticBezierTo(p(-1.15, 0.75).dx, p(-1.15, 0.75).dy, p(-1.05, -0.35).dx, p(-1.05, -0.35).dy)
        ..quadraticBezierTo(p(-1.0, -1.15).dx, p(-1.0, -1.15).dy, p(-0.55, -1.35).dx, p(-0.55, -1.35).dy)
        ..quadraticBezierTo(p(-0.3, -0.9).dx, p(-0.3, -0.9).dy, p(-0.15, -0.2).dx, p(-0.15, -0.2).dy)
        ..close();
      c.drawPath(back, hairPaint);
      // Topuzlar (biri tepe-arkada, diğeri yarı görünür)
      dot(c, p(-0.55, 1.0), r * 0.4, KidColors.hair);
      dot(c, p(0.05, 1.12), r * 0.34, KidColors.hair);
    }
    // Saç başlığı (arka-üst)
    dot(c, p(-0.12, 0.12), r * 1.06, KidColors.hair);
    // Yüz
    dot(c, p(0.08, -0.06), r * 0.93, KidColors.skin);
    // Perçem
    final fringe = Path();
    if (KidColors.girl) {
      // Yana taranmış yumuşak perçem
      fringe
        ..moveTo(p(-0.25, 1.0).dx, p(-0.25, 1.0).dy)
        ..quadraticBezierTo(p(0.75, 1.0).dx, p(0.75, 1.0).dy, p(0.95, 0.3).dx, p(0.95, 0.3).dy)
        ..quadraticBezierTo(p(0.5, 0.62).dx, p(0.5, 0.62).dy, p(-0.05, 0.58).dx, p(-0.05, 0.58).dy)
        ..close();
    } else {
      // Dalgalı, yumuşak perçem
      fringe
        ..moveTo(p(-0.3, 0.98).dx, p(-0.3, 0.98).dy)
        ..quadraticBezierTo(p(0.6, 1.12).dx, p(0.6, 1.12).dy, p(0.98, 0.45).dx, p(0.98, 0.45).dy)
        ..quadraticBezierTo(p(0.8, 0.5).dx, p(0.8, 0.5).dy, p(0.72, 0.36).dx, p(0.72, 0.36).dy)
        ..quadraticBezierTo(p(0.6, 0.55).dx, p(0.6, 0.55).dy, p(0.42, 0.4).dx, p(0.42, 0.4).dy)
        ..quadraticBezierTo(p(0.3, 0.6).dx, p(0.3, 0.6).dy, p(0.1, 0.48).dx, p(0.1, 0.48).dy)
        ..quadraticBezierTo(p(-0.05, 0.65).dx, p(-0.05, 0.65).dy, p(-0.3, 0.98).dx, p(-0.3, 0.98).dy)
        ..close();
      // Tepede kalkık tutam
      final tuft = Path()
        ..moveTo(p(-0.1, 1.05).dx, p(-0.1, 1.05).dy)
        ..quadraticBezierTo(p(0.0, 1.5).dx, p(0.0, 1.5).dy, p(0.35, 1.38).dx, p(0.35, 1.38).dy)
        ..quadraticBezierTo(p(0.18, 1.25).dx, p(0.18, 1.25).dy, p(0.15, 1.02).dx, p(0.15, 1.02).dy)
        ..close();
      c.drawPath(tuft, hairPaint);
    }
    c.drawPath(fringe, hairPaint);
    if (KidColors.girl) _bow(c, p(0.3, 1.0), r * 0.22, math.atan2(u.dy, u.dx) + math.pi / 2);
    // Saç parıltısı (başın arka-üstünde kısa bir çizgi)
    limb(c, p(-0.75, 0.55), p(-0.45, 0.8), 3, KidColors.hairShine);
    // Kulak
    dot(c, p(-0.28, -0.06), r * 0.17, KidColors.skinShade);
    // Göz (C tarzı: iri, parlak, yüzün alt yarısına yakın)
    final eye = p(0.5, -0.02);
    if (eyesClosed) {
      closedEye(c, eye, r * 0.145, up: u);
    } else {
      cuteEye(c, eye, r * 0.15, up: u, lashes: KidColors.girl, lashSide: 1);
    }
    // Allık (oval)
    final ck = p(0.4, -0.36);
    c.save();
    c.translate(ck.dx, ck.dy);
    c.rotate(math.atan2(u.dy, u.dx) + math.pi / 2);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: r * (0.36 + cheekPuff * 0.14), height: r * (0.2 + cheekPuff * 0.1)),
        Paint()..color = KidColors.cheek);
    c.restore();
    // Burun (çok küçük)
    dot(c, nose - f * (r * 0.06), r * 0.07, KidColors.skinShade);
    // Ağız
    final m = mouthPos;
    final stroke = Paint()
      ..color = KidColors.mouth
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    switch (mouth) {
      case Mouth.smile:
        cuteSmile(c, m + f * (r * 0.02), r * 0.9, up: u);
      case Mouth.closed:
        limb(c, m - f * (r * 0.14), m + f * (r * 0.05), 2.2, KidColors.mouth);
      case Mouth.pursed:
        c.drawCircle(m + f * (r * 0.1), r * 0.09, stroke..strokeWidth = 2.6);
      case Mouth.small:
        dot(c, m + f * (r * 0.06), r * 0.08, KidColors.mouth);
      case Mouth.open:
        c.drawOval(
          Rect.fromCenter(center: m + f * (r * 0.04), width: r * 0.3, height: r * 0.38),
          Paint()..color = KidColors.mouth,
        );
    }
  }
}

// ── Ön görünüm figürü ─────────────────────────────────────────────────

class FrontFigure {
  FrontFigure({
    required this.cx,
    required this.shoulderY,
    required this.floorY,
    required this.elbowL,
    required this.handL,
    required this.elbowR,
    required this.handR,
    this.chestW = 50,
    this.ribs = 0,
    this.showRibs = false,
    this.mouth = Mouth.smile,
    this.eyesClosed = false,
    this.cheekPuff = 0,
    this.back = false,
  });

  /// Arkadan görünüm (yüz yok, ense ve saç görünür) — köşe germesi gibi
  /// duvara dönük hareketler için.
  bool back;

  double cx, shoulderY, floorY;
  Offset elbowL, handL, elbowR, handR;
  double chestW;
  double ribs;
  bool showRibs;
  Mouth mouth;
  bool eyesClosed;
  double cheekPuff;

  static const headR = 28.0;

  double get hipY => shoulderY + 62;
  Offset get shoulderL => Offset(cx - chestW / 2 + 5, shoulderY + 6);
  Offset get shoulderR => Offset(cx + chestW / 2 - 5, shoulderY + 6);
  Offset get head => Offset(cx, shoulderY - headR - 5);
  Offset get mouthPos => head + const Offset(0, headR * 0.5);

  /// Alt kaburga hizasında gövde yarı genişliği.
  double get ribHalf => 19 + ribs * 6;
  double get ribY => shoulderY + 40;

  void paint(Canvas c) {
    // Bacaklar
    final ankleY = floorY - 7;
    for (final s in [-1.0, 1.0]) {
      limb(c, Offset(cx + s * 10, hipY + 4), Offset(cx + s * 11, ankleY), 15, KidColors.pants);
      c.drawOval(
        Rect.fromCenter(center: Offset(cx + s * 14, floorY - 4), width: 22, height: 10),
        Paint()..color = KidColors.shoe,
      );
    }
    // Pantolon
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(cx - 21, hipY - 8, cx + 21, hipY + 14),
        const Radius.circular(8),
      ),
      Paint()..color = KidColors.pants,
    );
    // Gövde (göğüs genişler, bel kaburgayla genişler)
    final waist = ribHalf;
    final body = Path()
      ..moveTo(cx - chestW / 2, shoulderY + 8)
      ..quadraticBezierTo(cx - chestW / 2, shoulderY, cx - chestW / 2 + 10, shoulderY)
      ..lineTo(cx + chestW / 2 - 10, shoulderY)
      ..quadraticBezierTo(cx + chestW / 2, shoulderY, cx + chestW / 2, shoulderY + 8)
      ..quadraticBezierTo(cx + waist + 2, ribY, cx + 20, hipY - 4)
      ..lineTo(cx - 20, hipY - 4)
      ..quadraticBezierTo(cx - waist - 2, ribY, cx - chestW / 2, shoulderY + 8)
      ..close();
    c.drawPath(body, Paint()..color = KidColors.shirt);
    if (KidColors.girl) {
      // Tunik eteği
      final skirt = Path()
        ..moveTo(cx - 22, hipY - 10)
        ..lineTo(cx + 22, hipY - 10)
        ..quadraticBezierTo(cx + 30, hipY + 6, cx + 26, hipY + 8)
        ..lineTo(cx - 26, hipY + 8)
        ..quadraticBezierTo(cx - 30, hipY + 6, cx - 22, hipY - 10)
        ..close();
      c.drawPath(skirt, Paint()..color = KidColors.shirt);
    }
    // Yaka
    c.drawOval(Rect.fromCenter(center: Offset(cx, shoulderY + 2), width: 22, height: 9),
        Paint()..color = back ? KidColors.shirtShade : KidColors.collar);
    if (back) {
      // Sırt çizgisi ve kürek kemiği gölgeleri
      final sh = Paint()
        ..color = KidColors.shirtShade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(cx, shoulderY + 10), Offset(cx, shoulderY + 44), sh);
      for (final sg in [-1.0, 1.0]) {
        c.drawPath(
            Path()
              ..moveTo(cx + sg * 6, shoulderY + 14)
              ..quadraticBezierTo(cx + sg * 18, shoulderY + 16, cx + sg * 15, shoulderY + 30),
            sh);
      }
    }
    if (!showRibs && !back) {
      final mc = Offset(cx, shoulderY + 26);
      if (KidColors.girl) {
        final heart = Path()
          ..moveTo(mc.dx, mc.dy + 5)
          ..cubicTo(mc.dx - 9, mc.dy - 1, mc.dx - 4, mc.dy - 8, mc.dx, mc.dy - 2.5)
          ..cubicTo(mc.dx + 4, mc.dy - 8, mc.dx + 9, mc.dy - 1, mc.dx, mc.dy + 5);
        c.drawPath(heart, Paint()..color = Colors.white.withValues(alpha: 0.92));
      } else {
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final rr = i.isEven ? 7.5 : 3.3;
          final pt = mc + Offset(math.cos(a), math.sin(a)) * rr;
          i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
        }
        star.close();
        c.drawPath(star, Paint()..color = const Color(0xFFFFD45C));
      }
    }
    if (showRibs) {
      final p = Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      limb(c, Offset(cx, shoulderY + 12), Offset(cx, shoulderY + 34),
          2.4, Colors.white.withValues(alpha: 0.75));
      for (var i = 0; i < 4; i++) {
        final y = shoulderY + 14 + i * 8.0;
        final half = 13 + i * 1.6 + ribs * (2 + i * 1.6);
        for (final s in [-1.0, 1.0]) {
          final path = Path()
            ..moveTo(cx + s * 2, y)
            ..quadraticBezierTo(cx + s * half, y - 3, cx + s * (half + 2), y + 6);
          c.drawPath(path, p);
        }
      }
    }
    // Boyun
    limb(c, Offset(cx, shoulderY + 2), Offset(cx, shoulderY - 8), 12, KidColors.skin);
    // Kollar
    _arm(c, shoulderL, elbowL, handL);
    _arm(c, shoulderR, elbowR, handR);
    back ? _headBack(c) : _headFront(c);
  }

  /// Başın arkası: kulaklar, ense, saç; kızda topuzlar, uzun saç, kurdele.
  void _headBack(Canvas c) {
    final h = head;
    const r = headR;
    Offset p(double x, double y) => h + Offset(x * r, y * r);
    final hairPaint = Paint()..color = KidColors.hair;
    final girl = KidColors.girl;
    // Kulaklar ve ense
    for (final sg in [-1.0, 1.0]) {
      dot(c, p(sg * 0.98, 0.12), r * 0.2, KidColors.skinShade);
    }
    c.drawOval(Rect.fromCenter(center: p(0, 0.05), width: r * 1.92, height: r * 1.84),
        Paint()..color = KidColors.skin);
    if (girl) {
      // Sırta dökülen uzun saç
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(h.dx - r * 1.04, h.dy - r * 0.6, h.dx + r * 1.04, h.dy + r * 1.25),
          Radius.circular(r * 0.6),
        ),
        hairPaint,
      );
      for (final sg in [-1.0, 1.0]) {
        dot(c, p(sg * 0.78, -0.82), r * 0.38, KidColors.hair);
      }
      c.drawOval(Rect.fromCenter(center: p(0, -0.15), width: r * 2.0, height: r * 1.9), hairPaint);
      _bow(c, p(0, -0.92), r * 0.3, 0);
    } else {
      // Kısa saç: başın arkasını tamamen örter; altta ince ense
      c.drawOval(Rect.fromCenter(center: p(0, 0.02), width: r * 2.0, height: r * 1.9), hairPaint);
      // Ensede küçük saç dalgaları
      final nape = Path()..moveTo(p(-0.62, 0.72).dx, p(-0.62, 0.72).dy);
      for (final x in [-0.31, 0.0, 0.31, 0.62]) {
        final ctrl = p(x - 0.155, 0.98);
        final end = p(x, 0.74);
        nape.quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
      }
      nape.close();
      c.drawPath(nape, hairPaint);
      final tuft = Path()
        ..moveTo(p(-0.05, -0.98).dx, p(-0.05, -0.98).dy)
        ..quadraticBezierTo(p(0.1, -1.45).dx, p(0.1, -1.45).dy, p(0.42, -1.3).dx, p(0.42, -1.3).dy)
        ..quadraticBezierTo(p(0.22, -1.18).dx, p(0.22, -1.18).dy, p(0.22, -0.96).dx, p(0.22, -0.96).dy)
        ..close();
      c.drawPath(tuft, hairPaint);
    }
    // Saç parıltısı
    c.drawArc(Rect.fromCircle(center: p(0, -0.1), radius: r * 0.8), -2.5, 0.8, false,
        Paint()
          ..color = KidColors.hairShine
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.09
          ..strokeCap = StrokeCap.round);
  }

  void _arm(Canvas c, Offset s, Offset e, Offset h) {
    limb(c, s, e, 12, KidColors.shirt);
    limb(c, e, h, 10, KidColors.skin);
    dot(c, h, 6.5, KidColors.skin);
  }

  void _headFront(Canvas c) {
    final h = head;
    const r = headR;
    Offset p(double x, double y) => h + Offset(x * r, y * r);
    final hairPaint = Paint()..color = KidColors.hair;
    final girl = KidColors.girl;

    if (girl) {
      // Omuzlara dökülen uzun saç (yüzün arkasında)
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(h.dx - r * 1.08, h.dy - r * 0.5, h.dx + r * 1.08, h.dy + r * 1.05),
          Radius.circular(r * 0.6),
        ),
        hairPaint,
      );
      // İki topuz
      for (final sg in [-1.0, 1.0]) {
        dot(c, p(sg * 0.78, -0.82), r * 0.38, KidColors.hair);
      }
    }
    // Kulaklar
    for (final sg in [-1.0, 1.0]) {
      dot(c, p(sg * 0.98, 0.1), r * 0.2, KidColors.skinShade);
    }
    // Yüz (bebeksi geniş oval)
    c.drawOval(Rect.fromCenter(center: p(0, 0.05), width: r * 1.92, height: r * 1.84),
        Paint()..color = KidColors.skin);
    // Saç üstü / perçem
    final cap = Path()
      ..moveTo(p(-0.98, 0.05).dx, p(-0.98, 0.05).dy)
      ..cubicTo(p(-1.05, -1.25).dx, p(-1.05, -1.25).dy, p(1.05, -1.25).dx, p(1.05, -1.25).dy,
          p(0.98, 0.05).dx, p(0.98, 0.05).dy);
    if (girl) {
      cap
        ..quadraticBezierTo(p(0.75, -0.42).dx, p(0.75, -0.42).dy, p(0.25, -0.38).dx, p(0.25, -0.38).dy)
        ..quadraticBezierTo(p(0.05, -0.62).dx, p(0.05, -0.62).dy, p(-0.2, -0.36).dx, p(-0.2, -0.36).dy)
        ..quadraticBezierTo(p(-0.75, -0.42).dx, p(-0.75, -0.42).dy, p(-0.98, 0.05).dx, p(-0.98, 0.05).dy);
    } else {
      const pts = [0.7, 0.4, 0.1, -0.2, -0.5, -0.8];
      for (var i = 0; i < pts.length; i++) {
        final x = pts[i];
        final ctrl = p(x + 0.15, i.isEven ? -0.25 : -0.4);
        final end = p(x, i.isEven ? -0.5 : -0.42);
        cap.quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
      }
      cap.quadraticBezierTo(p(-0.95, -0.35).dx, p(-0.95, -0.35).dy, p(-0.98, 0.05).dx, p(-0.98, 0.05).dy);
    }
    cap.close();
    c.drawPath(cap, hairPaint);
    // Saç parıltısı
    c.drawArc(Rect.fromCircle(center: p(-0.1, -0.05), radius: r * 0.82), -2.4, 0.7, false,
        Paint()
          ..color = KidColors.hairShine
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.09
          ..strokeCap = StrokeCap.round);
    if (!girl) {
      final tuft = Path()
        ..moveTo(p(-0.05, -0.98).dx, p(-0.05, -0.98).dy)
        ..quadraticBezierTo(p(0.1, -1.45).dx, p(0.1, -1.45).dy, p(0.42, -1.3).dx, p(0.42, -1.3).dy)
        ..quadraticBezierTo(p(0.22, -1.18).dx, p(0.22, -1.18).dy, p(0.22, -0.96).dx, p(0.22, -0.96).dy)
        ..close();
      c.drawPath(tuft, hairPaint);
    } else {
      _bow(c, p(0.62, -0.72), r * 0.3, 0);
    }
    // Gözler — iri, yüzün alt yarısına yakın, aralıklı
    final er = r * 0.148;
    for (final sg in [-1.0, 1.0]) {
      final e = p(sg * 0.38, 0.12);
      if (eyesClosed) {
        closedEye(c, e, er);
      } else {
        cuteEye(c, e, er, lashes: girl, lashSide: sg);
      }
      // Allık
      c.drawOval(
          Rect.fromCenter(center: p(sg * 0.58, 0.45), width: r * (0.36 + cheekPuff * 0.12), height: r * (0.2 + cheekPuff * 0.08)),
          Paint()..color = KidColors.cheek);
    }
    final m = mouthPos;
    final stroke = Paint()
      ..color = KidColors.mouth
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    switch (mouth) {
      case Mouth.smile:
        cuteSmile(c, m, r);
      case Mouth.closed:
        limb(c, m - const Offset(r * 0.12, 0), m + const Offset(r * 0.12, 0), 2.4, KidColors.mouth);
      case Mouth.pursed:
        c.drawCircle(m, r * 0.08, stroke..strokeWidth = 2.6);
      case Mouth.small:
        dot(c, m, r * 0.07, KidColors.mouth);
      case Mouth.open:
        c.drawOval(Rect.fromCenter(center: m, width: r * 0.32, height: r * 0.36),
            Paint()..color = KidColors.mouth);
    }
  }
}

/// Kurdele (kız karakterin saçında).
void _bow(Canvas c, Offset center, double size, double angle) {
  c.save();
  c.translate(center.dx, center.dy);
  c.rotate(angle);
  final paint = Paint()..color = KidColors.bow;
  for (final sg in [-1.0, 1.0]) {
    final wing = Path()
      ..moveTo(0, 0)
      ..lineTo(sg * size * 1.1, -size * 0.7)
      ..quadraticBezierTo(sg * size * 1.4, 0, sg * size * 1.1, size * 0.7)
      ..close();
    c.drawPath(wing, paint);
  }
  dot(c, Offset.zero, size * 0.38, const Color(0xFFE23673));
  c.restore();
}

// ── Efektler ──────────────────────────────────────────────────────────

/// Bir kaynaktan buruna akan hava noktacıkları (nefes alma).
void inflow(Canvas c, Offset from, Offset to, double t, {double strength = 1}) {
  for (var i = 0; i < 5; i++) {
    final p = frac(t * 1.6 + i / 5);
    final pos = lerpO(from, to, p) + Offset(0, math.sin((p + i) * math.pi * 2) * 3);
    final a = (math.sin(p * math.pi)) * 0.9 * strength;
    dot(c, pos, 2.6 + (1 - p) * 1.6, KidColors.air.withValues(alpha: a));
  }
}

/// Ağızdan çıkan dalgalı hava (büzük dudakla verme).
void puffs(Canvas c, Offset from, Offset dir, double t,
    {double length = 70, double strength = 1}) {
  final n = dir / dir.distance;
  final perp = Offset(-n.dy, n.dx);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.6;
  for (var i = 0; i < 4; i++) {
    final p = frac(t * 1.4 + i / 4);
    final base = from + n * (6 + p * length);
    final w = 5 + p * 7;
    final path = Path()
      ..moveTo((base - perp * w).dx, (base - perp * w).dy)
      ..quadraticBezierTo((base + n * 6).dx, (base + n * 6).dy, (base + perp * w).dx,
          (base + perp * w).dy);
    paint.color = KidColors.air.withValues(alpha: (1 - p) * 0.85 * strength);
    c.drawPath(path, paint);
  }
}

void arrow(Canvas c, Offset from, Offset to, {Color color = KidColors.accent, double w = 3.5}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  c.drawLine(from, to, paint);
  final d = to - from;
  final n = d / d.distance;
  final perp = Offset(-n.dy, n.dx);
  final head = Path()
    ..moveTo((to - n * 8 + perp * 6).dx, (to - n * 8 + perp * 6).dy)
    ..lineTo(to.dx, to.dy)
    ..lineTo((to - n * 8 - perp * 6).dx, (to - n * 8 - perp * 6).dy);
  c.drawPath(head, paint..strokeJoin = StrokeJoin.round);
}

/// Sağ üstte büyük sayaç balonu ("1", "2" …).
void countBubble(Canvas c, Offset center, String label, {double pulse = 0}) {
  final r = 22 + pulse * 3;
  dot(c, center, r, Colors.white);
  c.drawCircle(
    center,
    r,
    Paint()
      ..color = KidColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );
  text(c, label, center, size: 22, color: KidColors.accent);
}

void flower(Canvas c, Offset center, double scale, double opacity) {
  if (opacity <= 0.01) return;
  final petal = Paint()..color = const Color(0xFFFF7A6B).withValues(alpha: opacity);
  limb(c, center + Offset(0, 8 * scale), center + Offset(-4 * scale, 34 * scale), 3 * scale,
      const Color(0xFF4FB286).withValues(alpha: opacity));
  c.drawOval(
    Rect.fromCenter(center: center + Offset(-8 * scale, 24 * scale), width: 12 * scale, height: 6 * scale),
    Paint()..color = const Color(0xFF4FB286).withValues(alpha: opacity),
  );
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    c.drawCircle(center + Offset(math.cos(a), math.sin(a)) * 7 * scale, 5.5 * scale, petal);
  }
  dot(c, center, 4.5 * scale, const Color(0xFFFFC94D).withValues(alpha: opacity));
}

void candle(Canvas c, Offset base, double blow, double clock, double opacity) {
  if (opacity <= 0.01) return;
  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: base + const Offset(0, -14), width: 12, height: 28),
        const Radius.circular(3)),
    Paint()..color = const Color(0xFFFFE3EC).withValues(alpha: opacity),
  );
  limb(c, base + const Offset(0, -28), base + const Offset(0, -32), 1.6,
      KidColors.ink.withValues(alpha: opacity));
  // Alev — üflendikçe yana yatar ama sönmez
  final tip = base + Offset(blow * 9 + math.sin(clock * 9) * 1.2, -44 + blow * 4);
  final flame = Path()
    ..moveTo(base.dx - 4, base.dy - 33)
    ..quadraticBezierTo(base.dx - 5, base.dy - 39, tip.dx, tip.dy)
    ..quadraticBezierTo(base.dx + 5, base.dy - 39, base.dx + 4, base.dy - 33)
    ..close();
  c.drawPath(flame, Paint()..color = const Color(0xFFFFB13B).withValues(alpha: opacity));
}
