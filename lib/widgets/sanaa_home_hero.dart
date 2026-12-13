import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Clips the bottom edge of the Sana'a hero header into a gentle architectural arch curve.
class SanaaHeroArchClipper extends CustomClipper<Path> {
  final double archRise;

  const SanaaHeroArchClipper({this.archRise = 26});

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height)
      ..quadraticBezierTo(
        size.width * 0.14,
        size.height - archRise * 1.45,
        size.width * 0.36,
        size.height - archRise,
      )
      ..lineTo(size.width * 0.64, size.height - archRise)
      ..quadraticBezierTo(
        size.width * 0.86,
        size.height - archRise * 1.45,
        size.width,
        size.height,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant SanaaHeroArchClipper oldClipper) =>
      oldClipper.archRise != archRise;
}

/// Paints the full Sana'a twilight architectural hero scene:
/// deep emerald night sky, stars, luminous crescent moon, hanging lantern,
/// corner Sana'ani filigree, and Old Sana'a multi-story tower houses.
class SanaaHomeSkylinePainter extends CustomPainter {
  final bool isDark;

  const SanaaHomeSkylinePainter({this.isDark = false});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Deep Emerald Night Sky Gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? const [Color(0xFF071D17), Color(0xFF0E3329), Color(0xFF154739)]
            : const [Color(0xFF0A2A21), Color(0xFF134134), Color(0xFF1B5745)],
      ).createShader(rect);
    canvas.drawRect(rect, skyPaint);

    // Subtle radial moonlight glow behind crescent
    final moonPos = Offset(size.width * 0.50, size.height * 0.25);
    final moonGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.goldLight.withValues(alpha: 0.24),
          AppColors.goldLight.withValues(alpha: 0.06),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: moonPos, radius: size.width * 0.34));
    canvas.drawCircle(moonPos, size.width * 0.34, moonGlow);

    // 2. Soft twinkling night stars
    final starPaint = Paint()..color = AppColors.goldLight.withValues(alpha: 0.55);
    const starCoords = [
      Offset(0.18, 0.14),
      Offset(0.32, 0.11),
      Offset(0.62, 0.14),
      Offset(0.74, 0.10),
      Offset(0.84, 0.20),
      Offset(0.42, 0.20),
      Offset(0.24, 0.27),
      Offset(0.68, 0.26),
      Offset(0.90, 0.34),
      Offset(0.12, 0.34),
    ];
    for (int i = 0; i < starCoords.length; i++) {
      final p = Offset(
        size.width * starCoords[i].dx,
        size.height * starCoords[i].dy,
      );
      canvas.drawCircle(p, i.isEven ? 1.4 : 0.9, starPaint);
    }

    // 3. Corner Gold Geometric Filigree (Top Left & Top Right)
    _drawCornerFiligree(canvas, size, isLeft: true);
    _drawCornerFiligree(canvas, size, isLeft: false);

    // 4. Luminous Golden Crescent Moon
    _drawCrescentMoon(canvas, moonPos, 24);

    // 5. Hanging Lantern in Upper-Left Night Sky
    _drawHeroHangingLantern(
      canvas,
      Offset(size.width * 0.34, 0),
      chainLen: size.height * 0.21,
      lanternScale: 1.0,
    );

    // 6. Subtle Mosque Minaret Silhouette in Middle Background
    _drawBackgroundMinaret(canvas, size);

    // 7. Old Sana'a Multi-Story Tower Houses on Left Half
    _drawSanaaTowerHouses(canvas, size);

    // 8. Soft lush foreground trees/hills at base
    _drawBaseFoliage(canvas, size);
  }

  void _drawCornerFiligree(Canvas canvas, Size size, {required bool isLeft}) {
    final paint = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95;

    final corner = Offset(isLeft ? 0 : size.width, 0);
    for (int r = 1; r <= 4; r++) {
      final radius = 24.0 * r;
      canvas.drawCircle(corner, radius, paint);
    }

    const rayCount = 8;
    for (int i = 0; i <= rayCount; i++) {
      final baseAngle = isLeft ? 0.0 : math.pi / 2;
      final angle = baseAngle + (math.pi / 2 / rayCount) * i;
      final end = Offset(
        corner.dx + 96 * math.cos(angle),
        corner.dy + 96 * math.sin(angle),
      );
      canvas.drawLine(corner, end, paint);
    }
  }

  void _drawCrescentMoon(Canvas canvas, Offset center, double radius) {
    canvas.saveLayer(
      Rect.fromCircle(center: center, radius: radius * 1.5),
      Paint(),
    );
    final moonPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF5D1), Color(0xFFE2BE6B)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, moonPaint);

    final cutPaint = Paint()..blendMode = BlendMode.clear;
    canvas.drawCircle(
      Offset(center.dx - radius * 0.38, center.dy - radius * 0.16),
      radius * 0.88,
      cutPaint,
    );
    canvas.restore();
  }

  void _drawHeroHangingLantern(
    Canvas canvas,
    Offset anchor, {
    required double chainLen,
    required double lanternScale,
  }) {
    final chainPaint = Paint()
      ..color = AppColors.goldLight.withValues(alpha: 0.78)
      ..strokeWidth = 1.25;
    final top = Offset(anchor.dx, anchor.dy + chainLen);
    canvas.drawLine(anchor, top, chainPaint);

    final w = 22.0 * lanternScale;
    final h = 34.0 * lanternScale;

    // Soft warm glow
    canvas.drawCircle(
      Offset(top.dx, top.dy + h * 0.52),
      28 * lanternScale,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFDF8E).withValues(alpha: 0.42),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(top.dx, top.dy + h * 0.52),
            radius: 28 * lanternScale,
          ),
        ),
    );

    final framePaint = Paint()
      ..color = const Color(0xFFD6AE5A)
      ..style = PaintingStyle.fill;
    final glassPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF7CF), Color(0xFFF0BC54)],
      ).createShader(Rect.fromLTWH(top.dx - w / 2, top.dy, w, h));

    // Crown dome
    final dome = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(top.dx + w * 0.36, top.dy + 6, top.dx + w * 0.38, top.dy + 10)
      ..lineTo(top.dx - w * 0.38, top.dy + 10)
      ..quadraticBezierTo(top.dx - w * 0.36, top.dy + 6, top.dx, top.dy)
      ..close();
    canvas.drawPath(dome, framePaint);

    // Lantern glass body
    final body = Path()
      ..moveTo(top.dx - w * 0.34, top.dy + 10)
      ..lineTo(top.dx + w * 0.34, top.dy + 10)
      ..lineTo(top.dx + w * 0.24, top.dy + h - 6)
      ..lineTo(top.dx - w * 0.24, top.dy + h - 6)
      ..close();
    canvas.drawPath(body, glassPaint);

    // Frame rib outline
    final outline = Paint()
      ..color = const Color(0xFF9C7228)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawPath(body, outline);
    canvas.drawLine(
      Offset(top.dx, top.dy + 10),
      Offset(top.dx, top.dy + h - 6),
      outline,
    );

    // Finial base
    final base = Path()
      ..moveTo(top.dx - w * 0.24, top.dy + h - 6)
      ..lineTo(top.dx + w * 0.24, top.dy + h - 6)
      ..lineTo(top.dx, top.dy + h + 3)
      ..close();
    canvas.drawPath(base, framePaint);
  }

  void _drawBackgroundMinaret(Canvas canvas, Size size) {
    final minaretPaint = Paint()
      ..color = const Color(0xFF0A261E).withValues(alpha: 0.72);
    final mx = size.width * 0.48;
    final baseY = size.height * 0.90;
    final shaft = RRect.fromRectAndRadius(
      Rect.fromLTWH(mx - 7, baseY - 102, 14, 102),
      const Radius.circular(3),
    );
    canvas.drawRRect(shaft, minaretPaint);
    // Balcony & dome
    canvas.drawRect(Rect.fromLTWH(mx - 10, baseY - 76, 20, 4), minaretPaint);
    canvas.drawCircle(Offset(mx, baseY - 104), 7, minaretPaint);
    canvas.drawLine(
      Offset(mx, baseY - 116),
      Offset(mx, baseY - 104),
      Paint()
        ..color = AppColors.goldLight.withValues(alpha: 0.5)
        ..strokeWidth = 1.2,
    );
  }

  void _drawSanaaTowerHouses(Canvas canvas, Size size) {
    final baseY = size.height * 0.94;
    final leftMargin = -4.0;

    // Back row taller Sana'a tower houses (muted warm terracotta-brown)
    _drawSanaaHouse(
      canvas,
      Rect.fromLTWH(leftMargin + size.width * 0.22, baseY - 146, 52, 146),
      wallColor: const Color(0xFF6B4330),
      shadowColor: const Color(0xFF533223),
      floors: 5,
    );
    _drawSanaaHouse(
      canvas,
      Rect.fromLTWH(leftMargin + size.width * 0.09, baseY - 160, 58, 160),
      wallColor: const Color(0xFF7D4D36),
      shadowColor: const Color(0xFF5F3826),
      floors: 5,
    );

    // Front row rich detailed Sana'a houses
    _drawSanaaHouse(
      canvas,
      Rect.fromLTWH(leftMargin, baseY - 122, 62, 122),
      wallColor: const Color(0xFF8C583E),
      shadowColor: const Color(0xFF6A402C),
      floors: 4,
    );
    _drawSanaaHouse(
      canvas,
      Rect.fromLTWH(leftMargin + 56, baseY - 134, 68, 134),
      wallColor: const Color(0xFF986246),
      shadowColor: const Color(0xFF764831),
      floors: 4,
    );
    _drawSanaaHouse(
      canvas,
      Rect.fromLTWH(leftMargin + 120, baseY - 100, 54, 100),
      wallColor: const Color(0xFF774A34),
      shadowColor: const Color(0xFF5B3624),
      floors: 3,
    );
  }

  void _drawSanaaHouse(
    Canvas canvas,
    Rect bounds, {
    required Color wallColor,
    required Color shadowColor,
    required int floors,
  }) {
    // Mudbrick body
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [wallColor, shadowColor],
      ).createShader(bounds);
    canvas.drawRect(bounds, bodyPaint);

    // Traditional white gypsum roof parapet & decorative teeth
    final trimPaint = Paint()
      ..color = const Color(0xFFF3ECE0).withValues(alpha: 0.92);
    canvas.drawRect(Rect.fromLTWH(bounds.left - 1, bounds.top, bounds.width + 2, 4.5), trimPaint);

    // White gypsum floor belts & diamond friezes
    final floorH = bounds.height / floors;
    final warmWindow = Paint()..color = const Color(0xFFFFE29A).withValues(alpha: 0.88);
    final qamariyaArc = Paint()
      ..color = const Color(0xFFF6EFE3).withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    for (int f = 0; f < floors; f++) {
      final topY = bounds.top + f * floorH;
      // White decorative horizontal belt between floors
      canvas.drawRect(
        Rect.fromLTWH(bounds.left, topY + floorH - 3.5, bounds.width, 2.2),
        trimPaint,
      );

      // Draw 3 traditional arched Qamariya + rectangular casement windows per floor
      const winCount = 3;
      final slotW = bounds.width / winCount;
      for (int w = 0; w < winCount; w++) {
        final cx = bounds.left + slotW * (w + 0.5);
        final winW = slotW * 0.46;
        final winH = floorH * 0.40;
        final wy = topY + floorH * 0.30;

        // Warm lit window pane
        final winRect = Rect.fromCenter(center: Offset(cx, wy + winH / 2), width: winW, height: winH);
        canvas.drawRRect(RRect.fromRectAndRadius(winRect, const Radius.circular(1.5)), warmWindow);

        // White gypsum qamariya semi-circular arch above window
        final archCenter = Offset(cx, wy - 1.5);
        canvas.drawArc(
          Rect.fromCenter(center: archCenter, width: winW + 2, height: winW * 0.95),
          math.pi,
          math.pi,
          false,
          qamariyaArc,
        );
        // White frame border around window
        canvas.drawRect(winRect, Paint()
          ..color = const Color(0xFFF3ECE0).withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9);
      }
    }
  }

  void _drawBaseFoliage(Canvas canvas, Size size) {
    final treePaint = Paint()..color = const Color(0xFF0E3227);
    final highlightTree = Paint()..color = const Color(0xFF174A3B);

    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height - 28)
      ..quadraticBezierTo(30, size.height - 42, 65, size.height - 24)
      ..quadraticBezierTo(105, size.height - 46, 145, size.height - 22)
      ..quadraticBezierTo(190, size.height - 36, 230, size.height - 18)
      ..lineTo(size.width, size.height - 14)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, treePaint);

    // Subtle olive bushes on far left
    canvas.drawCircle(Offset(14, size.height - 16), 14, highlightTree);
    canvas.drawCircle(Offset(34, size.height - 14), 12, highlightTree);
  }

  @override
  bool shouldRepaint(covariant SanaaHomeSkylinePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Paints an ornate warm hanging lantern accent on the countdown card or Dua banner.
class SanaaMiniLanternPainter extends CustomPainter {
  final Color glowColor;
  final Color metalColor;

  const SanaaMiniLanternPainter({
    this.glowColor = const Color(0xFFFFDE8A),
    this.metalColor = const Color(0xFFC59B47),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final metalPaint = Paint()
      ..color = metalColor
      ..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..color = metalColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // Hanging chain
    canvas.drawLine(Offset(cx, 0), Offset(cx, size.height * 0.24), linePaint);

    // Lantern glow
    final bodyCenter = Offset(cx, size.height * 0.56);
    canvas.drawCircle(
      bodyCenter,
      size.width * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: 0.46),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: bodyCenter, radius: size.width * 0.45)),
    );

    // Dome cap
    final capTop = size.height * 0.24;
    final capBot = size.height * 0.36;
    final cap = Path()
      ..moveTo(cx, capTop)
      ..lineTo(cx + size.width * 0.24, capBot)
      ..lineTo(cx - size.width * 0.24, capBot)
      ..close();
    canvas.drawPath(cap, metalPaint);

    // Glowing glass body
    final bodyBot = size.height * 0.78;
    final glassRect = Path()
      ..moveTo(cx - size.width * 0.22, capBot)
      ..lineTo(cx + size.width * 0.22, capBot)
      ..lineTo(cx + size.width * 0.16, bodyBot)
      ..lineTo(cx - size.width * 0.16, bodyBot)
      ..close();
    canvas.drawPath(
      glassRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFFFFF8DC), glowColor],
        ).createShader(Rect.fromLTWH(0, capBot, size.width, bodyBot - capBot)),
    );
    canvas.drawPath(glassRect, linePaint);
    canvas.drawLine(Offset(cx, capBot), Offset(cx, bodyBot), linePaint);

    // Bottom finial
    final tip = Path()
      ..moveTo(cx - size.width * 0.16, bodyBot)
      ..lineTo(cx + size.width * 0.16, bodyBot)
      ..lineTo(cx, size.height * 0.90)
      ..close();
    canvas.drawPath(tip, metalPaint);
  }

  @override
  bool shouldRepaint(covariant SanaaMiniLanternPainter oldDelegate) =>
      oldDelegate.glowColor != glowColor || oldDelegate.metalColor != metalColor;
}

/// Paints soft muted Old Sana'a houses watermark on the left side of cards.
class SanaaCardSilhouettePainter extends CustomPainter {
  final Color wallColor;
  final Color trimColor;

  const SanaaCardSilhouettePainter({
    this.wallColor = const Color(0xFFB58C6B),
    this.trimColor = const Color(0xFFFDFBF6),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final houses = [
      Rect.fromLTWH(4, size.height - 96, 36, 96),
      Rect.fromLTWH(38, size.height - 112, 42, 112),
      Rect.fromLTWH(78, size.height - 84, 34, 84),
    ];

    for (final rect in houses) {
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            wallColor.withValues(alpha: 0.42),
            wallColor.withValues(alpha: 0.16),
          ],
        ).createShader(rect);
      canvas.drawRect(rect, paint);

      final tPaint = Paint()..color = trimColor.withValues(alpha: 0.55);
      final floors = 4;
      final fh = rect.height / floors;
      for (int f = 0; f < floors; f++) {
        final y = rect.top + f * fh;
        canvas.drawRect(Rect.fromLTWH(rect.left, y + 3, rect.width, 1.5), tPaint);
        for (int c = 0; c < 3; c++) {
          final wx = rect.left + (rect.width / 3) * (c + 0.5);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(wx, y + fh * 0.56), width: 4.5, height: fh * 0.36),
              const Radius.circular(1),
            ),
            tPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant SanaaCardSilhouettePainter oldDelegate) =>
      oldDelegate.wallColor != wallColor || oldDelegate.trimColor != trimColor;
}

/// Paints a smooth circular progress gauge ring matching the Sana'a Heritage design.
class SanaaProgressRingPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;

  const SanaaProgressRingPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    this.strokeWidth = 9.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (progress > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SanaaProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}
