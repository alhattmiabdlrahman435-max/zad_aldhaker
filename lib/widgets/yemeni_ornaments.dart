import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Paints a subtle Yemeni Qamariya (stained-glass arch) and 8-pointed star lattice pattern.
class QamariyaPatternPainter extends CustomPainter {
  final Color color;
  final double opacity;

  const QamariyaPatternPainter({
    this.color = AppColors.gold,
    this.opacity = 0.08,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    // 1. Concentric Qamariya semi-circular arches anchored on the side/bottom
    final center = Offset(size.width * 0.14, size.height * 0.85);
    for (int i = 1; i <= 4; i++) {
      final r = 34.0 * i;
      canvas.drawCircle(center, r, paint);
    }

    // Radiating Qamariya spokes
    const rayCount = 12;
    for (int i = 0; i < rayCount; i++) {
      final angle = -math.pi + (math.pi / rayCount) * i;
      final end = Offset(
        center.dx + 136 * math.cos(angle),
        center.dy + 136 * math.sin(angle),
      );
      canvas.drawLine(center, end, paint);
    }

    // 2. Eight-pointed Yemeni star (Rub el Hizb) on the opposite corner
    final starCenter = Offset(size.width * 0.88, size.height * 0.25);
    _drawEightPointedStar(canvas, starCenter, 26, paint);
    _drawEightPointedStar(canvas, starCenter, 16, paint);

    // 3. Subtle Sana'ani diamond frieze along top edge
    final step = 20.0;
    for (double x = 0; x < size.width; x += step) {
      final path = Path()
        ..moveTo(x + step / 2, 4)
        ..lineTo(x + step, 10)
        ..lineTo(x + step / 2, 16)
        ..lineTo(x, 10)
        ..close();
      canvas.drawPath(path, paint..color = color.withValues(alpha: opacity * 0.65));
    }
  }

  void _drawEightPointedStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final side = radius * math.sqrt(2);
    final rect = Rect.fromCenter(center: center, width: side, height: side);
    canvas.drawRect(rect, paint);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);
    final rotatedRect = Rect.fromCenter(center: Offset.zero, width: side, height: side);
    canvas.drawRect(rotatedRect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QamariyaPatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.opacity != opacity;
}

/// Convenience widget for rendering Qamariya background watermark cleanly inside clipped containers.
class YemeniQamariyaBackdrop extends StatelessWidget {
  final Color color;
  final double opacity;

  const YemeniQamariyaBackdrop({
    super.key,
    this.color = AppColors.gold,
    this.opacity = 0.09,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: QamariyaPatternPainter(color: color, opacity: opacity),
        ),
      ),
    );
  }
}

/// Paints an 8-pointed Yemeni Islamic star (Rub el Hizb) medallion.
class EightPointedStarPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;
  final double strokeWidth;

  const EightPointedStarPainter({
    required this.fillColor,
    required this.borderColor,
    this.strokeWidth = 1.4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final side = (math.min(size.width, size.height) * 0.68);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final rect = Rect.fromCenter(center: center, width: side, height: side);

    // Draw filled overlapping squares
    canvas.drawRect(rect, fillPaint);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);
    final rotRect = Rect.fromCenter(center: Offset.zero, width: side, height: side);
    canvas.drawRect(rotRect, fillPaint);
    canvas.restore();

    // Draw crisp borders
    canvas.drawRect(rect, borderPaint);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);
    canvas.drawRect(rotRect, borderPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant EightPointedStarPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// A compact 8-pointed star badge used for numbers, icons, or ornaments.
class YemeniStarBadge extends StatelessWidget {
  final double size;
  final Color fillColor;
  final Color borderColor;
  final Widget child;

  const YemeniStarBadge({
    super.key,
    this.size = 44,
    required this.fillColor,
    required this.borderColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: EightPointedStarPainter(
              fillColor: fillColor,
              borderColor: borderColor,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Delicate Sana'ani geometric frieze divider with a central 8-pointed star.
class SanaaniFriezeDivider extends StatelessWidget {
  final Color? color;
  final double horizontalPadding;

  const SanaaniFriezeDivider({
    super.key,
    this.color,
    this.horizontalPadding = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = color ?? (isDark ? AppColors.darkGold : AppColors.gold);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.0),
                    accent.withValues(alpha: 0.45),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: math.pi / 4,
                  child: Container(
                    width: 5,
                    height: 5,
                    color: accent.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(width: 6),
                CustomPaint(
                  size: const Size(16, 16),
                  painter: EightPointedStarPainter(
                    fillColor: accent.withValues(alpha: 0.18),
                    borderColor: accent.withValues(alpha: 0.75),
                    strokeWidth: 1.0,
                  ),
                ),
                const SizedBox(width: 6),
                Transform.rotate(
                  angle: math.pi / 4,
                  child: Container(
                    width: 5,
                    height: 5,
                    color: accent.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.45),
                    accent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints a Yemeni brass & emerald Tasbeeh medallion bezel with 33 bead ticks and progress arc.
class TasbeehBezelPainter extends CustomPainter {
  final double progress; // 0.0 to 1.0
  final Color primaryColor;
  final Color goldColor;
  final Color trackColor;
  final int beadCount;

  const TasbeehBezelPainter({
    required this.progress,
    required this.primaryColor,
    required this.goldColor,
    required this.trackColor,
    this.beadCount = 33,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 3;
    final strokeW = (outerRadius * 0.14).clamp(5.2, 8.5);
    final arcRadius = outerRadius - strokeW * 2.0;

    // 1. Soft illuminated inner medallion fill so the counter number stands out
    final innerFillRadius = (arcRadius - strokeW * 0.5).clamp(8.0, outerRadius);
    final innerFillPaint = Paint()
      ..color = primaryColor.withValues(alpha: progress > 0 ? 0.08 : 0.04)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, innerFillRadius, innerFillPaint);

    // 2. Crisp outer brass ring
    final outerRingPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, outerRadius, outerRingPaint);

    // 3. Tasbeeh bead ticks around the outer perimeter
    final activeBeads = (progress * beadCount).ceil();
    final beadOrbit = outerRadius - strokeW * 0.85;
    for (int i = 0; i < beadCount; i++) {
      final angle = -math.pi / 2 + (2 * math.pi / beadCount) * i;
      final beadPos = Offset(
        center.dx + beadOrbit * math.cos(angle),
        center.dy + beadOrbit * math.sin(angle),
      );
      final isLit = progress > 0 && i < activeBeads;
      final beadPaint = Paint()
        ..color = isLit ? goldColor : goldColor.withValues(alpha: 0.30)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(beadPos, isLit ? 2.5 : 1.7, beadPaint);
    }

    // 4. High-contrast background arc track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, arcRadius, trackPaint);

    // 5. Active progress arc with proper top-start SweepGradient & tip bead
    final clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0) {
      final sweep = 2 * math.pi * clamped;
      final progressPaint = Paint()
        ..shader = SweepGradient(
          colors: [primaryColor, goldColor],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(Rect.fromCircle(center: center, radius: arcRadius))
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW + 0.6
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: arcRadius),
        -math.pi / 2,
        sweep,
        false,
        progressPaint,
      );

      if (clamped < 1.0) {
        final tipAngle = -math.pi / 2 + sweep;
        final tip = Offset(
          center.dx + arcRadius * math.cos(tipAngle),
          center.dy + arcRadius * math.sin(tipAngle),
        );
        final haloPaint = Paint()
          ..color = goldColor.withValues(alpha: 0.35)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(tip, strokeW * 0.72, haloPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant TasbeehBezelPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.goldColor != goldColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.beadCount != beadCount;
}
