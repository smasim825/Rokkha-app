import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Crisp 4-color Google "G" logo rendered with CustomPainter.
class GoogleLogoIcon extends StatelessWidget {
  const GoogleLogoIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = s * 0.20;
    final radius = (s - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red (top-right to top-left)
    canvas.drawArc(
      rect,
      -0.14 * math.pi,
      -0.68 * math.pi,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    // Yellow (top-left to bottom-left)
    canvas.drawArc(
      rect,
      0.82 * math.pi,
      0.36 * math.pi,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    // Green (bottom-left to bottom-right)
    canvas.drawArc(
      rect,
      0.18 * math.pi,
      0.64 * math.pi,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    // Blue (right arc)
    canvas.drawArc(
      rect,
      -0.02 * math.pi,
      0.22 * math.pi,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    // Blue horizontal bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final barHeight = stroke;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - barHeight / 2,
        radius + stroke / 2,
        barHeight,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
