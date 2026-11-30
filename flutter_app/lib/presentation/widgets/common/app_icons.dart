import 'package:flutter/material.dart';

/// Filled, chunky icons mirrored from `theme.jsx` `I.*` namespace.
/// Each icon is rendered via SVG path strings to keep parity with the prototype.
class AppIcons {
  AppIcons._();

  static Widget _path(String d, double size, Color color, {String? extra}) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _IconPainter(d, color, extra: extra)),
    );
  }

  static Widget home(double size, Color color) =>
      _path('M3,11.5L12,4l9,7.5V20a1,1 0,0 1-1,1h-4v-7H8v7H4a1,1 0,0 1-1-1v-8.5z', size, color);
  static Widget pill(double size, Color color) => _path(
      'M2,8 L22,8 A4,4 0 0 1 22,16 L2,16 A4,4 0 0 1 2,8 Z M11.2,8 L12.8,8 L12.8,16 L11.2,16 Z',
      size,
      color);
  static Widget lung(double size, Color color) => _path(
      'M12,3 L12,11 M9,6 C6,6 3,8 3,14 C3,17 5,20 8,20 C9.5,20 10,19 10,18 L10,9 C10,7.5 9.5,6 9,6 Z M15,6 C18,6 21,8 21,14 C21,17 19,20 16,20 C14.5,20 14,19 14,18 L14,9 C14,7.5 14.5,6 15,6 Z',
      size,
      color);
  static Widget chart(double size, Color color) => _path(
      'M3,13 H7 V21 H3 Z M10,8 H14 V21 H10 Z M17,3 H21 V21 H17 Z',
      size,
      color);
  static Widget more(double size, Color color) => _path(
      'M5,12 m-2,0 a2,2 0 1,1 4,0 a2,2 0 1,1 -4,0 M12,12 m-2,0 a2,2 0 1,1 4,0 a2,2 0 1,1 -4,0 M19,12 m-2,0 a2,2 0 1,1 4,0 a2,2 0 1,1 -4,0',
      size,
      color);
  static Widget back(double size, Color color) =>
      _path('M15,5 L8,12 L15,19', size, color, extra: 'stroke');
  static Widget close(double size, Color color) =>
      _path('M6,6 L18,18 M18,6 L6,18', size, color, extra: 'stroke');
  static Widget check(double size, Color color) =>
      _path('M5,12.5 L9.5,17 L19,7.5', size, color, extra: 'stroke');
  static Widget plus(double size, Color color) =>
      _path('M12,5 L12,19 M5,12 L19,12', size, color, extra: 'stroke');
  static Widget bell(double size, Color color) => _path(
      'M12,3 A6,6 0 0 0 6,9 L6,12 L4,15 L4,16 L20,16 L20,15 L18,12 L18,9 A6,6 0 0 0 12,3 Z M10,19 A2,2 0 0 0 14,19',
      size,
      color);
  static Widget cloud(double size, Color color) => _path(
      'M7,17 L17,17 A4,4 0 1 0 17,9 A6,6 0 0 0 5.5,10 A4,4 0 0 0 7,17 Z',
      size,
      color);
  static Widget drop(double size, Color color) =>
      _path('M12,3 L17,10 A6,6 0 1 1 7,10 Z', size, color);
  static Widget wind(double size, Color color) => _path(
      'M3,9 L15,9 A3,3 0 1 0 15,3 M3,15 L19,15 A3,3 0 1 1 19,21 M3,12 L11,12',
      size,
      color,
      extra: 'stroke');
  static Widget sun(double size, Color color) => _path(
      'M12,8 A4,4 0 1 1 12,16 A4,4 0 1 1 12,8 M12,2 L12,5 M12,19 L12,22 M2,12 L5,12 M19,12 L22,12',
      size,
      color);
  static Widget user(double size, Color color) => _path(
      'M12,8 m-4,0 a4,4 0 1,1 8,0 a4,4 0 1,1 -8,0 M4,21 C4,16.5 7.5,13 12,13 C16.5,13 20,16.5 20,21 Z',
      size,
      color);
  static Widget heart(double size, Color color) => _path(
      'M12,21 C12,21 4,16 4,10 A5,5 0 0 1 13,7 A5,5 0 0 1 22,10 C22,16 14,21 14,21 Z',
      size,
      color);
  static Widget send(double size, Color color) =>
      _path('M3,11 L21,3 L13,21 L11,13 L3,11 Z', size, color);
  static Widget alert(double size, Color color) =>
      _path('M12,3 L22,20 L2,20 L12,3 Z', size, color);
  static Widget calendar(double size, Color color) =>
      _path('M3,5 L21,5 L21,21 L3,21 Z M3,9 L21,9', size, color);
  static Widget clock(double size, Color color) => _path(
      'M12,12 m-9,0 a9,9 0 1,1 18,0 a9,9 0 1,1 -18,0 M12,7 L12,12 L15,14',
      size,
      color);
  static Widget settings(double size, Color color) =>
      _path('M12,8 a4,4 0 1 0 0,8 a4,4 0 1 0 0,-8', size, color);
  static Widget edit(double size, Color color) =>
      _path('M14,4 L20,10 L8,22 L2,22 L2,16 L14,4 Z', size, color);
  static Widget trash(double size, Color color) =>
      _path('M5,7 L19,7 L18,20 L6,20 L5,7 Z M9,4 L15,4 L15,7 L9,7 Z', size, color);
  static Widget trend(double size, Color color) => _path(
      'M3,17 L9,11 L13,15 L21,7 M21,7 L21,13 L15,13',
      size,
      color,
      extra: 'stroke');
  static Widget spark(double size, Color color) => _path(
      'M12,3 L14,9 L20,11 L14,13 L12,19 L10,13 L4,11 L10,9 L12,3 Z',
      size,
      color);
  static Widget flower(double size, Color color) => _path(
      'M12,6 m-3,0 a3,3 0 1,1 6,0 a3,3 0 1,1 -6,0',
      size,
      color);
  static Widget search(double size, Color color) =>
      _path('M11,11 m-6,0 a6,6 0 1,1 12,0 a6,6 0 1,1 -12,0 M16,16 L21,21', size, color, extra: 'stroke');
  static Widget chevron(double size, Color color) =>
      _path('M9,5 L16,12 L9,19', size, color, extra: 'stroke');
  static Widget book(double size, Color color) => _path(
      'M5,4 L11,4 L11,20 L5,20 Z M13,4 L19,4 L19,20 L13,20 Z M5,7 L11,7 M5,11 L11,11 M5,15 L11,15 M13,7 L19,7 M13,11 L19,11 M13,15 L19,15',
      size,
      color,
      extra: 'stroke');
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.d, this.color, {this.extra});
  final String d;
  final Color color;
  final String? extra;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    canvas.scale(scale, scale);
    final path = _parsePath(d);
    if (extra == 'stroke') {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, paint);
    } else {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, paint);
    }
  }

  Path _parsePath(String d) {
    // Minimal SVG path parser — supports M, L, A, Z, H, V, C with absolute coords.
    final path = Path();
    final tokens = RegExp(r'[a-zA-Z]|-?\d+(?:\.\d+)?').allMatches(d).map((m) => m.group(0)!).toList();
    var i = 0;
    double cx = 0, cy = 0;
    String? cmd;
    while (i < tokens.length) {
      final t = tokens[i];
      if (RegExp(r'[a-zA-Z]').hasMatch(t)) {
        cmd = t;
        i++;
        continue;
      }
      switch (cmd) {
        case 'M':
          cx = double.parse(tokens[i++]);
          cy = double.parse(tokens[i++]);
          path.moveTo(cx, cy);
          cmd = 'L';
          break;
        case 'L':
          cx = double.parse(tokens[i++]);
          cy = double.parse(tokens[i++]);
          path.lineTo(cx, cy);
          break;
        case 'H':
          cx = double.parse(tokens[i++]);
          path.lineTo(cx, cy);
          break;
        case 'V':
          cy = double.parse(tokens[i++]);
          path.lineTo(cx, cy);
          break;
        case 'A':
          final rx = double.parse(tokens[i++]);
          final ry = double.parse(tokens[i++]);
          i++; // x-axis-rotation
          final largeArc = tokens[i++] == '1';
          final sweep = tokens[i++] == '1';
          final ex = double.parse(tokens[i++]);
          final ey = double.parse(tokens[i++]);
          path.arcToPoint(
            Offset(ex, ey),
            radius: Radius.elliptical(rx, ry),
            largeArc: largeArc,
            clockwise: sweep,
          );
          cx = ex;
          cy = ey;
          break;
        case 'Z':
        case 'z':
          path.close();
          break;
        default:
          i++;
      }
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _IconPainter old) =>
      old.d != d || old.color != color || old.extra != extra;
}
