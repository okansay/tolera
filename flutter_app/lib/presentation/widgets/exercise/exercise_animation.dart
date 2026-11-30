import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/exercise_program.dart';
import 'kid_rig.dart';

/// Egzersiz animasyonu — oynatıcının zaman çizelgesiyle senkron.
///
/// [segment] o anki faz (nefes al / ver / kalk …), [t] faz içindeki
/// ilerleme (0..1), [clock] serbest akan saniye (alev titremesi, hafif
/// salınım gibi süsler için).
class ExerciseAnimation extends StatelessWidget {
  const ExerciseAnimation({
    super.key,
    required this.step,
    required this.segment,
    required this.t,
    required this.clock,
    this.look = KidLook.boy,
  });

  /// Kullanıcı kızsa kız, erkekse erkek karakter.
  final KidLook look;
  final ExerciseStep step;
  final TimelineSegment segment;
  final double t;
  final double clock;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: ExerciseScenePainter.w / ExerciseScenePainter.h,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: ExerciseScenePainter(
            stepKey: step.key,
            segment: segment,
            t: t,
            clock: clock,
            look: look,
          ),
        ),
      ),
    );
  }
}

class ExerciseScenePainter extends CustomPainter {
  ExerciseScenePainter({
    required this.stepKey,
    required this.segment,
    required this.t,
    required this.clock,
    this.look = KidLook.boy,
  });

  final KidLook look;
  static const w = 320.0;
  static const h = 250.0;
  static const floorY = 232.0;

  final String stepKey;
  final TimelineSegment segment;
  final double t;
  final double clock;

  int get _phase => segment.phaseIndex;
  bool get _rest => segment.isRest;
  ExercisePhase get _p => segment.phase;

  @override
  void paint(Canvas canvas, Size size) {
    KidColors.look = look;
    final s = math.min(size.width / w, size.height / h);
    canvas.save();
    canvas.translate((size.width - w * s) / 2, (size.height - h * s) / 2);
    canvas.scale(s);

    // Yumuşak zemin
    canvas.drawCircle(
      const Offset(w / 2, 128),
      112,
      Paint()..color = const Color(0xFFEFF4FF),
    );
    canvas.drawLine(
      const Offset(28, floorY),
      const Offset(w - 28, floorY),
      Paint()
        ..color = const Color(0xFFDCE3F0)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    switch (stepKey) {
      case 'pursed_lip_control':
        _pursedLip(canvas);
      case 'pursed_lip_diaphragmatic':
        _diaphragmatic(canvas);
      case 'acbt':
        _acbt(canvas);
      case 'lower_thoracic_expansion':
        _thoracic(canvas);
      case 'wall_pectoral_stretch':
        _wall(canvas);
      case 'sit_to_stand':
        _sitToStand(canvas);
      case 'bottle_shoulder_biceps':
        _bottles(canvas);
    }

    // Sayaç balonu
    if (!_rest && _p.count > 0) {
      final n = math.min(_p.count, (t * _p.count).floor() + 1);
      final pulse = 1 - frac(t * _p.count);
      countBubble(canvas, const Offset(w - 44, 40), '$n', pulse: pulse * pulse);
    }
    canvas.restore();
  }

  // 1) Büzük dudak solunumu — çiçeği kokla, mumu titret ─────────────────
  void _pursedLip(Canvas c) {
    final inhale = _p.kind == PhaseKind.inhale;
    final chest = inhale ? ease(t) : 1 - ease(t);
    final fig = SideFigure.standing(const Offset(122, 164), chest: chest);
    fig.mouth = inhale ? Mouth.closed : Mouth.pursed;
    fig.eyesClosed = inhale;
    fig.cheekPuff = inhale ? 0 : 0.7;

    // Mum sehpası (sağda)
    const base = Offset(236, 152);
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(214, 152, 258, 158), const Radius.circular(3)),
      Paint()..color = const Color(0xFFC9B8A6),
    );
    limb(c, const Offset(236, 158), const Offset(236, floorY), 5, const Color(0xFFC9B8A6));
    candle(c, base, inhale ? 0 : math.sin(t * math.pi) * 0.9 + 0.1, clock, 1);

    fig.paint(c);

    final noseP = fig.nose;
    if (inhale) {
      final fl = noseP + const Offset(36, -6);
      flower(c, fl, 0.95, math.min(1, t * 4));
      inflow(c, fl + const Offset(-6, 0), noseP + const Offset(3, 0), clock, strength: 1);
    } else {
      puffs(c, fig.mouthPos + const Offset(4, 0), const Offset(1, 0.08), clock,
          length: 72, strength: 0.6 + 0.4 * math.sin(t * math.pi));
    }
  }

  // 2) Diyafragmatik solunum — sırtüstü, karındaki balon ───────────────
  void _diaphragmatic(Canvas c) {
    final inhale = _p.kind == PhaseKind.inhale;
    final belly = inhale ? ease(t) : 1 - ease(t);

    // Minder + yastık
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(36, 214, 290, 226), const Radius.circular(6)),
      Paint()..color = const Color(0xFFB5E0CC),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(46, 200, 92, 214), const Radius.circular(7)),
      Paint()..color = const Color(0xFFDCEFE6),
    );

    // Yerel (ayakta) koordinatlarda kur, sonra -90° döndürerek yatır.
    const hipS = Offset(178, 198);
    const hip = Offset.zero;
    final shoulder = hip + up(0) * SideFigure.torso;
    final fig = SideFigure(
      hip: hip,
      shoulder: shoulder,
      elbowB: Offset.zero,
      handB: Offset.zero,
      elbowF: Offset.zero,
      handF: Offset.zero,
      kneeB: hip + down(-0.02) * SideFigure.thigh,
      ankleB: hip + down(-0.02) * (SideFigure.thigh + SideFigure.shin),
      kneeF: hip + down(0.0) * SideFigure.thigh,
      ankleF: hip + down(0.0) * (SideFigure.thigh + SideFigure.shin),
      torsoW: 30,
      belly: belly,
      mouth: inhale ? Mouth.closed : Mouth.pursed,
      eyesClosed: true,
      cheekPuff: inhale ? 0 : 0.6,
      armsOverBody: true,
    );
    final chestTarget = fig.frontAt(0.74, extra: 1);
    final bellyTarget = fig.frontAt(0.33, extra: belly * 7 + 2);
    // Yakın kol: üst kol gövdenin yanında uzanır, ön kol karındaki ele gider.
    // Uzak kol: gövdenin arkasında kalır, yalnızca göğüsteki eli görünür.
    fig
      ..elbowB = fig.frontAt(0.70, extra: -16)
      ..handB = chestTarget
      ..elbowF = shoulder + down(0.05) * SideFigure.upperArm
      ..handF = bellyTarget;

    c.save();
    c.translate(hipS.dx, hipS.dy);
    c.rotate(-math.pi / 2);
    fig.paint(c);
    c.restore();

    // Ekran koordinatına çevir: (x, y) → hipS + (y, -x)
    Offset toScreen(Offset p) => hipS + Offset(p.dy, -p.dx);
    final bellyS = toScreen(bellyTarget);
    final noseS = toScreen(fig.nose);
    final mouthS = toScreen(fig.mouthPos);
    if (inhale) {
      inflow(c, noseS + const Offset(18, -46), noseS + const Offset(0, -4), clock);
      arrow(c, bellyS + const Offset(14, -16), bellyS + const Offset(14, -44),
          color: const Color(0xFF4FB286));
    } else {
      puffs(c, mouthS + const Offset(0, -4), const Offset(0.25, -1), clock, length: 58);
      arrow(c, bellyS + const Offset(14, -44), bellyS + const Offset(14, -18),
          color: const Color(0xFF4FB286));
    }
  }

  // 3) Aktif solunum döngüsü — al, say, "Haaa", gerekirse öksür ────────
  void _acbt(Canvas c) {
    double chest;
    var lean = 0.03;
    switch (_p.kind) {
      case PhaseKind.inhale:
        chest = ease(t);
      case PhaseKind.hold:
        chest = 1;
      case PhaseKind.huff:
        chest = 1 - ease(t);
      default:
        chest = 0;
        lean = 0.03 + 0.2 * math.sin(math.min(1, t * 1.4) * math.pi);
    }
    final fig = SideFigure.standing(const Offset(130, 164), chest: chest, lean: lean);
    switch (_p.kind) {
      case PhaseKind.inhale:
        fig.mouth = Mouth.closed;
      case PhaseKind.hold:
        fig.mouth = Mouth.closed;
        fig.cheekPuff = 0.3;
      case PhaseKind.huff:
        fig.mouth = Mouth.open;
      default:
        fig.mouth = Mouth.small;
        fig.eyesClosed = true;
    }
    if (_p.kind == PhaseKind.cough) {
      // Ön el ağzın önüne
      final target = fig.mouthPos + const Offset(10, 6);
      final (e, hnd) = ik(fig.shoulder, target, SideFigure.upperArm, SideFigure.foreArm, bend: 1);
      fig
        ..elbowF = e
        ..handF = hnd;
    }
    fig.paint(c);

    switch (_p.kind) {
      case PhaseKind.inhale:
        inflow(c, fig.nose + const Offset(56, -12), fig.nose + const Offset(3, 0), clock);
      case PhaseKind.huff:
        _fog(c, fig.mouthPos + const Offset(6, 0), t);
      case PhaseKind.cough:
        if (t > 0.15 && t < 0.85) {
          text(c, 'öhö', fig.head + const Offset(58, -26), size: 15,
              color: const Color(0xFF7A7F8E), opacity: math.sin((t - 0.15) / 0.7 * math.pi));
        }
      default:
        break;
    }
  }

  void _fog(Canvas c, Offset from, double t) {
    final paint = Paint()..color = const Color(0xFFCFE3FF).withValues(alpha: 0.9 * (1 - t * 0.6));
    for (var i = 0; i < 4; i++) {
      final k = math.min(1.0, t * 1.5 - i * 0.12);
      if (k <= 0) continue;
      c.drawCircle(from + Offset(16 + i * 15 * k + 30 * k, -4 + math.sin(i * 1.7) * 6),
          6 + 8 * k, paint);
    }
    text(c, 'Haaa', from + Offset(66 + 20 * t, -36), size: 18,
        color: KidColors.accent, opacity: math.min(1, t * 3));
  }

  // 4) Alt torasik genişleme — kaburgalar akordeon gibi ───────────────
  void _thoracic(Canvas c) {
    final inhale = _p.kind == PhaseKind.inhale;
    final ribs = inhale ? ease(t) : 1 - ease(t);
    const cx = w / 2;
    final fig = FrontFigure(
      cx: cx,
      shoulderY: 96,
      floorY: floorY,
      elbowL: Offset.zero,
      handL: Offset.zero,
      elbowR: Offset.zero,
      handR: Offset.zero,
      chestW: 50 + ribs * 4,
      ribs: ribs,
      showRibs: true,
      mouth: inhale ? Mouth.closed : Mouth.pursed,
      cheekPuff: inhale ? 0 : 0.5,
    );
    final tl = Offset(cx - fig.ribHalf - 3, fig.ribY + 4);
    final tr = Offset(cx + fig.ribHalf + 3, fig.ribY + 4);
    final (eL, hL) = ik(fig.shoulderL, tl, 27, 25, bend: 1);
    final (eR, hR) = ik(fig.shoulderR, tr, 27, 25, bend: -1);
    fig
      ..elbowL = eL
      ..handL = hL
      ..elbowR = eR
      ..handR = hR;
    fig.paint(c);

    final y = fig.ribY + 4;
    const green = Color(0xFF4FB286);
    if (inhale) {
      arrow(c, Offset(hL.dx - 18, y), Offset(hL.dx - 42, y), color: green);
      arrow(c, Offset(hR.dx + 18, y), Offset(hR.dx + 42, y), color: green);
      inflow(c, fig.head + const Offset(40, -30), fig.head + const Offset(4, 6), clock);
    } else {
      arrow(c, Offset(hL.dx - 44, y), Offset(hL.dx - 18, y), color: green);
      arrow(c, Offset(hR.dx + 44, y), Offset(hR.dx + 18, y), color: green);
      puffs(c, fig.mouthPos + const Offset(20, -4), const Offset(1, -0.35), clock, length: 48);
    }
  }

  // 5) Köşede göğüs (pektoral) germe ───────────────────────────────────
  // Arkadan görünüm: çocuk oda köşesine dönük, kollar omuz hizasında
  // "kale direği" gibi bükülü, avuç ve ön kollar iki duvarda. Bir adım
  // köşeye doğru gidip göğsünü köşeye yaklaştırır, 5 sayar, geri çekilir.
  void _wall(Canvas c) {
    const corner = Offset(w / 2, 168); // köşenin zemindeki noktası
    const topY = 18.0;

    // Duvarlar ve zemin (arka plan dairesinin içinde)
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(w / 2, 128), radius: 112)));
    final floorL = Offset(corner.dx - 190, corner.dy + 110);
    final floorR = Offset(corner.dx + 190, corner.dy + 110);
    c.drawPath(
      Path()
        ..moveTo(corner.dx, topY - 40)
        ..lineTo(corner.dx, corner.dy)
        ..lineTo(floorL.dx, floorL.dy)
        ..lineTo(0, -40)
        ..close(),
      Paint()..color = const Color(0xFFE9EEF7),
    );
    c.drawPath(
      Path()
        ..moveTo(corner.dx, topY - 40)
        ..lineTo(corner.dx, corner.dy)
        ..lineTo(floorR.dx, floorR.dy)
        ..lineTo(w, -40)
        ..close(),
      Paint()..color = const Color(0xFFF4F7FC),
    );
    c.drawPath(
      Path()
        ..moveTo(corner.dx, corner.dy)
        ..lineTo(floorL.dx, floorL.dy)
        ..lineTo(floorR.dx, floorR.dy)
        ..close(),
      Paint()..color = const Color(0xFFE2E8F2),
    );
    final edge = Paint()
      ..color = const Color(0xFFC9D3E3)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(corner.dx, topY), corner, edge);
    c.drawLine(corner, floorL, edge);
    c.drawLine(corner, floorR, edge);
    c.restore();

    double k; // 0 = köşeden uzakta dik, 1 = göğüs köşeye yaklaşmış
    if (_rest) {
      k = 0;
    } else {
      switch (_phase) {
        case 0:
          k = ease(t);
        case 1:
          k = 1;
        default:
          k = 1 - ease(t);
      }
    }
    final breathe = !_rest && _phase == 1 ? math.sin(t * math.pi * 2) * 0.5 + 0.5 : 0.0;

    // Köşeye yaklaştıkça figür perspektifte küçülür ve köşeye doğru kayar.
    final sc = lerpD(1.0, 0.8, k);
    c.save();
    c.translate(corner.dx, corner.dy);
    c.scale(sc);
    c.translate(-corner.dx, -corner.dy);

    // Adım: köşeye doğru giderken bir ayak hafifçe kalkar
    final stepLift = !_rest && (_phase == 0 || _phase == 2) ? math.sin(t * math.pi) * 5 : 0.0;
    const cx = w / 2;
    const shoulderY = 112.0;
    // Kollar: dirsek omuz hizasında yana açık, ön kol dik, avuç duvarda.
    // Germe sırasında dirsekler hafifçe geride kalır (göğüs açılır).
    final open = k * 4;
    final elbowL = Offset(cx - 54 - open, shoulderY + 8 - open * 0.5);
    final elbowR = Offset(cx + 54 + open, shoulderY + 8 - open * 0.5);
    final handL = Offset(cx - 58 - open, shoulderY - 34);
    final handR = Offset(cx + 58 + open, shoulderY - 34);

    // Avuçların duvardaki gölgesi (temas)
    for (final hp in [handL, handR]) {
      c.drawOval(Rect.fromCenter(center: hp + const Offset(0, 2), width: 15, height: 18),
          Paint()..color = const Color(0x22000000));
    }
    final fig = FrontFigure(
      cx: cx,
      shoulderY: shoulderY - stepLift * 0.4,
      floorY: 228,
      elbowL: elbowL,
      handL: handL,
      elbowR: elbowR,
      handR: handR,
      chestW: 50 + breathe * 3,
      back: true,
    );
    fig.paint(c);
    c.restore();

    // Yön okları
    if (!_rest) {
      if (_phase == 0) {
        // Köşeye doğru bir adım
        arrow(c, const Offset(216, 240), const Offset(188, 216));
      } else if (_phase == 1) {
        // Dirsekler hafifçe geriye/yukarı — göğüs açılır
        final m = corner + (Offset(cx, shoulderY + 8) - corner) * sc;
        for (final sg in [-1.0, 1.0]) {
          final e = Offset(m.dx + sg * 64 * sc, m.dy);
          arrow(c, e + Offset(sg * 4, 6), e + Offset(sg * 16, -6), w: 3);
        }
      } else {
        arrow(c, const Offset(192, 214), const Offset(218, 238));
      }
    }
  }

  // 6) Roket otur-kalk ─────────────────────────────────────────────────
  void _sitToStand(Canvas c) {
    // Sandalye
    final chair = Paint()..color = const Color(0xFF2E3A59);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(96, 206, 158, 213), const Radius.circular(3)), chair);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(96, 140, 103, 213), const Radius.circular(3)), chair);
    limb(c, const Offset(101, 213), const Offset(99, floorY), 5, const Color(0xFF2E3A59));
    limb(c, const Offset(154, 213), const Offset(156, floorY), 5, const Color(0xFF2E3A59));

    const ankle = Offset(176, floorY - 6);
    const sitHip = Offset(143, 198);
    const standHip = Offset(174, 166);

    // u: 0 = oturuyor, 1 = ayakta ; kollar: 0 = dizde, 1 = önde
    double u;
    double arms;
    if (_rest) {
      u = 0;
      arms = 0;
    } else {
      switch (_phase) {
        case 0:
          u = t;
          arms = math.min(1, t * 3);
        case 1:
          u = 1;
          arms = 1;
        default:
          u = 1 - t;
          arms = t < 0.6 ? 1 : 1 - (t - 0.6) / 0.4;
      }
    }
    final ex = ease(u);
    final ey = ease(((u - 0.15) / 0.85).clamp(0, 1));
    final hip = Offset(lerpD(sitHip.dx, standHip.dx, ex), lerpD(sitHip.dy, standHip.dy, ey));
    // Kalkarken öne eğil (burun dizin üstüne)
    final lean = 0.1 + 0.55 * math.sin(u * math.pi) * (u < 1 ? 1 : 0) - 0.06 * u;
    final shoulder = hip + up(lean) * SideFigure.torso;
    final (kB, aB) = ik(hip, ankle + const Offset(-4, 0), SideFigure.thigh, SideFigure.shin, bend: -1);
    final (kF, aF) = ik(hip, ankle, SideFigure.thigh, SideFigure.shin, bend: -1);

    final restHand = hip + down(1.35) * 30 + const Offset(0, -4);
    final fwdHand = shoulder + const Offset(50, 4);
    final a = ease(arms);
    final (eB, hB) = ik(shoulder, lerpO(restHand, fwdHand, a) + const Offset(-2, -2),
        SideFigure.upperArm, SideFigure.foreArm, bend: 1);
    final (eF, hF) = ik(shoulder, lerpO(restHand, fwdHand, a), SideFigure.upperArm,
        SideFigure.foreArm, bend: 1);

    final fig = SideFigure(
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
      mouth: _rest ? Mouth.smile : (_phase == 2 ? Mouth.pursed : Mouth.smile),
      eyesClosed: _rest && frac(clock / 3) > 0.92,
    );
    fig.paint(c);

    if (!_rest && _phase == 0) {
      arrow(c, Offset(hip.dx - 24, hip.dy + 6), Offset(hip.dx - 24, hip.dy - 22));
    } else if (!_rest && _phase == 2) {
      arrow(c, Offset(hip.dx - 24, hip.dy - 22), Offset(hip.dx - 24, hip.dy + 4),
          color: const Color(0xFF4FB286));
      puffs(c, fig.mouthPos + const Offset(4, 0), const Offset(1, 0.1), clock,
          length: 40, strength: 0.6);
    }
  }

  // 7) Su şişesiyle omuz ve biseps ─────────────────────────────────────
  void _bottles(Canvas c) {
    const cx = w / 2;
    final fig = FrontFigure(
      cx: cx,
      shoulderY: 104,
      floorY: floorY,
      elbowL: Offset.zero,
      handL: Offset.zero,
      elbowR: Offset.zero,
      handR: Offset.zero,
    );
    // Anahtar pozlar (sol kol; sağ kol aynalanır): (dirsek, el) omza göre
    const downK = (Offset(-4, 26), Offset(-6, 50));
    const curlK = (Offset(-5, 26), Offset(-8, 2));
    const upK = (Offset(-6, -25), Offset(-7, -51));
    (Offset, Offset) mix((Offset, Offset) a, (Offset, Offset) b, double k) =>
        (lerpO(a.$1, b.$1, k), lerpO(a.$2, b.$2, k));

    var pose = downK;
    if (!_rest) {
      final k = ease(t);
      pose = switch (_phase) {
        0 => mix(downK, curlK, k),
        1 => mix(curlK, upK, k),
        2 => mix(upK, curlK, k),
        _ => mix(curlK, downK, k),
      };
    }
    final sL = fig.shoulderL;
    final sR = fig.shoulderR;
    fig
      ..elbowL = sL + pose.$1
      ..handL = sL + pose.$2
      ..elbowR = sR + Offset(-pose.$1.dx, pose.$1.dy)
      ..handR = sR + Offset(-pose.$2.dx, pose.$2.dy)
      ..mouth = Mouth.smile;
    fig.paint(c);

    for (final hand in [fig.handL, fig.handR]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: hand + const Offset(0, -2), width: 11, height: 26),
        const Radius.circular(4),
      );
      c.drawRRect(r, Paint()..color = const Color(0xFFA9D8FF));
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: hand + const Offset(0, -17), width: 7, height: 5),
          const Radius.circular(2),
        ),
        Paint()..color = KidColors.accent,
      );
      dot(c, hand, 6.5, KidColors.skin);
    }

    if (!_rest && (_phase == 1 || _phase == 2)) {
      final upward = _phase == 1;
      const x = cx + 70;
      arrow(
        c,
        Offset(x, upward ? 120 : 64),
        Offset(x, upward ? 64 : 120),
        color: upward ? KidColors.accent : const Color(0xFF4FB286),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ExerciseScenePainter old) =>
      old.t != t ||
      old.clock != clock ||
      old.stepKey != stepKey ||
      old.segment != segment ||
      old.look != look;
}
