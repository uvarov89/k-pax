import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Stroke icons drawn with [CustomPaint] so Android/Windows match the Orbit render.
/// Unicode glyphs (↗ ⏻ ⌂ …) render as emoji/fallback shapes on Android — avoid them.
abstract final class KpaxSpaceIcons {
  static const _fg = Color(0xFFF2F0E8);
  static const _secondary = Color(0xFF969BA3);
  static const _accent = Color(0xFF9CE7ED);

  static Widget power({
    double size = 40,
    Color color = _fg,
    double stroke = 1.8,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _PowerGlyphPainter(color: color, stroke: stroke),
      );

  static Widget arrowNe({
    double size = 16,
    Color color = _secondary,
    double stroke = 1.4,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _ArrowNePainter(color: color, stroke: stroke),
      );

  static Widget back({
    double size = 22,
    Color color = _fg,
    double stroke = 1.6,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _BackPainter(color: color, stroke: stroke),
      );

  static Widget menu({
    double size = 22,
    Color color = _fg,
    double stroke = 1.7,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _MenuPainter(color: color, stroke: stroke),
      );

  static Widget home({
    double size = 26,
    Color color = _secondary,
    double stroke = 1.5,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _HomePainter(color: color, stroke: stroke),
      );

  static Widget servers({
    double size = 26,
    Color color = _secondary,
    double stroke = 1.5,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _ServersPainter(color: color, stroke: stroke),
      );

  static Widget account({
    double size = 26,
    Color color = _secondary,
    double stroke = 1.5,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _AccountPainter(color: color, stroke: stroke),
      );

  static Widget autoSelect({
    double size = 22,
    Color color = _accent,
    double stroke = 1.5,
  }) =>
      _StrokeIcon(
        size: size,
        painter: _ServersPainter(color: color, stroke: stroke),
      );
}

class _StrokeIcon extends StatelessWidget {
  const _StrokeIcon({required this.size, required this.painter});
  final double size;
  final CustomPainter painter;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: painter),
      );
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

class _PowerGlyphPainter extends CustomPainter {
  _PowerGlyphPainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    // Match assets/kpax_space/icons/power.svg viewBox 0 0 24 24:
    //   M12 2v10  +  M6 5.5a9 9 0 1 0 12 0
    final s = size.shortestSide;
    final scale = s / 24.0;
    final p = _stroke(color, stroke);
    canvas.drawLine(
      Offset(12 * scale, 2 * scale),
      Offset(12 * scale, 12 * scale),
      p,
    );
    final arc = Path()
      ..moveTo(6 * scale, 5.5 * scale)
      ..arcToPoint(
        Offset(18 * scale, 5.5 * scale),
        radius: Radius.circular(9 * scale),
        largeArc: true,
        clockwise: false, // SVG sweep-flag 0
      );
    canvas.drawPath(arc, p);
  }

  @override
  bool shouldRepaint(covariant _PowerGlyphPainter old) =>
      old.color != color || old.stroke != stroke;
}

class _ArrowNePainter extends CustomPainter {
  _ArrowNePainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final inset = s * 0.18;
    final p = _stroke(color, stroke);
    final a = Offset(inset, s - inset);
    final b = Offset(s - inset, inset);
    canvas.drawLine(a, b, p);
    canvas.drawLine(b, Offset(b.dx - s * 0.38, b.dy), p);
    canvas.drawLine(b, Offset(b.dx, b.dy + s * 0.38), p);
  }

  @override
  bool shouldRepaint(covariant _ArrowNePainter old) =>
      old.color != color || old.stroke != stroke;
}

class _BackPainter extends CustomPainter {
  _BackPainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final mid = s / 2;
    final p = _stroke(color, stroke);
    canvas.drawLine(Offset(s * 0.72, mid), Offset(s * 0.22, mid), p);
    canvas.drawLine(
      Offset(s * 0.42, mid - s * 0.22),
      Offset(s * 0.22, mid),
      p,
    );
    canvas.drawLine(
      Offset(s * 0.42, mid + s * 0.22),
      Offset(s * 0.22, mid),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _BackPainter old) =>
      old.color != color || old.stroke != stroke;
}

class _MenuPainter extends CustomPainter {
  _MenuPainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final p = _stroke(color, stroke);
    final y1 = s * 0.28;
    final y2 = s * 0.50;
    final y3 = s * 0.72;
    // Uneven lengths — Orbit hamburger (not a flat ≡ block).
    canvas.drawLine(Offset(s * 0.18, y1), Offset(s * 0.82, y1), p);
    canvas.drawLine(Offset(s * 0.18, y2), Offset(s * 0.68, y2), p);
    canvas.drawLine(Offset(s * 0.18, y3), Offset(s * 0.52, y3), p);
  }

  @override
  bool shouldRepaint(covariant _MenuPainter old) =>
      old.color != color || old.stroke != stroke;
}

class _HomePainter extends CustomPainter {
  _HomePainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final p = _stroke(color, stroke);
    final path = Path()
      ..moveTo(s * 0.18, s * 0.48)
      ..lineTo(s * 0.50, s * 0.20)
      ..lineTo(s * 0.82, s * 0.48)
      ..moveTo(s * 0.28, s * 0.44)
      ..lineTo(s * 0.28, s * 0.80)
      ..lineTo(s * 0.72, s * 0.80)
      ..lineTo(s * 0.72, s * 0.44);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _HomePainter old) =>
      old.color != color || old.stroke != stroke;
}

class _ServersPainter extends CustomPainter {
  _ServersPainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(s / 2, s / 2);
    final p = _stroke(color, stroke);
    canvas.drawCircle(c, s * 0.34, p);
    canvas.drawCircle(c, s * 0.18, p);
    canvas.drawCircle(c, s * 0.045, p..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant _ServersPainter old) =>
      old.color != color || old.stroke != stroke;
}

class _AccountPainter extends CustomPainter {
  _AccountPainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final p = _stroke(color, stroke);
    canvas.drawCircle(Offset(s / 2, s * 0.34), s * 0.16, p);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(s / 2, s * 0.92),
        width: s * 0.62,
        height: s * 0.55,
      ),
      math.pi,
      math.pi,
      false,
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _AccountPainter old) =>
      old.color != color || old.stroke != stroke;
}
