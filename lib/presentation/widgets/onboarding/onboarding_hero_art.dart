import 'dart:math' as math;

import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

enum OnboardingChapter { welcome, healthConnect, googleDrive, aiCharts, ready }

extension OnboardingChapterAccent on OnboardingChapter {
  Color accentColor(AppTelemetryColors tokens) {
    switch (this) {
      case OnboardingChapter.welcome:
        return tokens.accent;
      case OnboardingChapter.healthConnect:
        return tokens.heartRate;
      case OnboardingChapter.googleDrive:
        return tokens.oxygen;
      case OnboardingChapter.aiCharts:
        return tokens.sleep;
      case OnboardingChapter.ready:
        return tokens.activity;
    }
  }

  String get badgeLabel {
    switch (this) {
      case OnboardingChapter.welcome:
        return 'Etapa 1 de 5';
      case OnboardingChapter.healthConnect:
        return 'Etapa 2 de 5';
      case OnboardingChapter.googleDrive:
        return 'Etapa 3 de 5';
      case OnboardingChapter.aiCharts:
        return 'Etapa 4 de 5';
      case OnboardingChapter.ready:
        return 'Etapa 5 de 5';
    }
  }
}

class OnboardingHeroStage extends StatelessWidget {
  const OnboardingHeroStage({
    super.key,
    required this.chapter,
    this.height = 188,
  });

  final OnboardingChapter chapter;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = chapter.accentColor(tokens);

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.16),
        ),
        gradient: RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: <Color>[
            accent.withValues(alpha: isDark ? 0.24 : 0.16),
            tokens.surface,
          ],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: TweenAnimationBuilder<double>(
        key: ValueKey<OnboardingChapter>(chapter),
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) {
          return CustomPaint(
            painter: _OnboardingHeroPainter(
              chapter: chapter,
              progress: progress,
              accent: accent,
              tokens: tokens,
              isDark: isDark,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _OnboardingHeroPainter extends CustomPainter {
  const _OnboardingHeroPainter({
    required this.chapter,
    required this.progress,
    required this.accent,
    required this.tokens,
    required this.isDark,
  });

  final OnboardingChapter chapter;
  final double progress;
  final Color accent;
  final AppTelemetryColors tokens;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    switch (chapter) {
      case OnboardingChapter.welcome:
        _paintWelcome(canvas, size, center);
      case OnboardingChapter.healthConnect:
        _paintHealthConnect(canvas, size, center);
      case OnboardingChapter.googleDrive:
        _paintGoogleDrive(canvas, size, center);
      case OnboardingChapter.aiCharts:
        _paintAiCharts(canvas, size, center);
      case OnboardingChapter.ready:
        _paintReady(canvas, size, center);
    }
  }

  void _paintWelcome(Canvas canvas, Size size, Offset center) {
    final lift = (1.0 - progress) * 18.0;

    // Concentric soft orbital rings
    for (var i = 0; i < 3; i++) {
      final radius = (48.0 + i * 26.0) * (0.85 + 0.15 * progress);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = accent.withValues(alpha: (0.18 - i * 0.05) * progress)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // Wearable watch band
    final watchCenter = Offset(center.dx, center.dy - lift * 0.4);
    final bandRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: watchCenter, width: 40, height: 118),
      const Radius.circular(18),
    );
    canvas.drawRRect(
      bandRect,
      Paint()
        ..color = isDark ? const Color(0xFF252932) : const Color(0xFFE4E7EC),
    );

    // Sleek watch body
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: watchCenter, width: 72, height: 84),
      const Radius.circular(24),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = isDark ? const Color(0xFF09090B) : const Color(0xFF101828),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // ECG pulse line across screen
    final wavePath = Path()
      ..moveTo(watchCenter.dx - 24, watchCenter.dy + 2)
      ..lineTo(watchCenter.dx - 14, watchCenter.dy + 2)
      ..lineTo(watchCenter.dx - 8, watchCenter.dy - 14)
      ..lineTo(watchCenter.dx - 1, watchCenter.dy + 15)
      ..lineTo(watchCenter.dx + 7, watchCenter.dy - 6)
      ..lineTo(watchCenter.dx + 12, watchCenter.dy + 2)
      ..lineTo(watchCenter.dx + 24, watchCenter.dy + 2);
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = tokens.activity.withValues(alpha: progress)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Floating mini metric pills
    _drawMiniPill(
      canvas,
      Offset(center.dx - 88 - (1 - progress) * 14, center.dy - 28),
      '72 bpm',
      tokens.heartRate,
    );
    _drawMiniPill(
      canvas,
      Offset(center.dx + 88 + (1 - progress) * 14, center.dy + 22),
      '8,4k',
      tokens.activity,
    );
  }

  void _paintHealthConnect(Canvas canvas, Size size, Offset center) {
    final leftCenter = Offset(center.dx - 66, center.dy);
    final rightCenter = Offset(center.dx + 66, center.dy);

    // Connecting glowing bridge arc
    final bridgePath = Path()
      ..moveTo(leftCenter.dx + 26, center.dy)
      ..quadraticBezierTo(
        center.dx,
        center.dy - 36 * progress,
        rightCenter.dx - 26,
        center.dy,
      );
    canvas.drawPath(
      bridgePath,
      Paint()
        ..color = accent.withValues(alpha: 0.45 * progress)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    // Animated dots traveling along bridge
    for (var i = 0; i < 3; i++) {
      final t = (0.2 + i * 0.3) * progress;
      final bx = _lerp(leftCenter.dx + 26, rightCenter.dx - 26, t);
      final by = center.dy - math.sin(t * math.pi) * 18 * progress;
      canvas.drawCircle(
        Offset(bx, by),
        4.2,
        Paint()..color = accent.withValues(alpha: progress),
      );
    }

    // Left capsule: Samsung Health band
    _drawSoftOrb(
      canvas,
      leftCenter,
      34,
      tokens.activity.withValues(alpha: 0.16),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: leftCenter, width: 28, height: 42),
        const Radius.circular(11),
      ),
      Paint()..color = tokens.activity,
    );
    canvas.drawCircle(leftCenter, 5, Paint()..color = Colors.white);

    // Right capsule: Health Connect heart shield
    _drawSoftOrb(canvas, rightCenter, 34, accent.withValues(alpha: 0.18));
    final heartScale = 0.85 + 0.15 * progress;
    _drawHeart(canvas, rightCenter, 19 * heartScale, accent);
  }

  void _paintGoogleDrive(Canvas canvas, Size size, Offset center) {
    final lift = (1.0 - progress) * 16.0;

    // Soft rounded cloud silhouette
    final cloudPaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.32 : 0.22);
    final cloudCenter = Offset(center.dx, center.dy - 14 - lift * 0.2);
    canvas.drawCircle(cloudCenter + const Offset(-32, 8), 26, cloudPaint);
    canvas.drawCircle(cloudCenter + const Offset(2, -10), 34, cloudPaint);
    canvas.drawCircle(cloudCenter + const Offset(34, 8), 24, cloudPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: cloudCenter + const Offset(0, 18),
          width: 96,
          height: 36,
        ),
        const Radius.circular(18),
      ),
      cloudPaint,
    );

    // Floating JSON & CSV rounded cards
    _drawFileBadge(
      canvas,
      Offset(center.dx - 42, center.dy + 26 + lift),
      'JSON',
      tokens.accent,
      -0.08,
    );
    _drawFileBadge(
      canvas,
      Offset(center.dx + 40, center.dy + 22 + lift * 1.2),
      'CSV',
      tokens.activity,
      0.08,
    );

    // Emerald verified dot
    final checkCenter = Offset(center.dx + 48, center.dy - 36 - lift * 0.3);
    canvas.drawCircle(
      checkCenter,
      14 * progress,
      Paint()..color = tokens.activity,
    );
    _drawCheckmark(canvas, checkCenter, 7 * progress, Colors.white);
  }

  void _paintAiCharts(Canvas canvas, Size size, Offset center) {
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx - 6, center.dy + 6),
        width: 174,
        height: 112,
      ),
      const Radius.circular(24),
    );
    canvas.drawRRect(cardRect, Paint()..color = tokens.surface);
    canvas.drawRRect(
      cardRect,
      Paint()
        ..color = tokens.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Growing rounded bars
    final heights = <double>[28, 46, 36, 62, 50];
    final colors = <Color>[
      tokens.oxygen,
      accent,
      tokens.activity,
      tokens.accent,
      tokens.stress,
    ];
    const barWidth = 16.0;
    const gap = 12.0;
    final startX =
        center.dx -
        6 -
        ((heights.length * barWidth + (heights.length - 1) * gap) / 2);
    final baseY = center.dy + 44;

    for (var i = 0; i < heights.length; i++) {
      final h = heights[i] * progress;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(startX + i * (barWidth + gap), baseY - h, barWidth, h),
        const Radius.circular(8),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = colors[i].withValues(alpha: 0.88),
      );
    }

    // Smooth overlay curve
    final curve = Path()
      ..moveTo(startX + 8, baseY - 24 * progress)
      ..quadraticBezierTo(
        center.dx - 16,
        baseY - 68 * progress,
        startX + 4 * (barWidth + gap) + 8,
        baseY - 54 * progress,
      );
    canvas.drawPath(
      curve,
      Paint()
        ..color = tokens.heartRate.withValues(alpha: progress)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    // 4-point Gemini sparkle badge
    _drawSparkle(
      canvas,
      Offset(center.dx + 80, center.dy - 42),
      18 * (0.6 + 0.4 * progress),
      tokens.accent,
    );
    _drawSparkle(
      canvas,
      Offset(center.dx + 58, center.dy - 58),
      8 * progress,
      accent,
    );
  }

  void _paintReady(Canvas canvas, Size size, Offset center) {
    const radius = 52.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = tokens.surfaceSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );

    // Animated completion ring
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );

    // Inner soft disc & checkmark
    canvas.drawCircle(
      center,
      36 * (0.7 + 0.3 * progress),
      Paint()..color = accent.withValues(alpha: 0.16),
    );
    _drawCheckmark(canvas, center, 20 * progress, accent);

    // Subtle celebratory orbiting dots
    final dotColors = <Color>[
      tokens.accent,
      tokens.heartRate,
      tokens.oxygen,
      tokens.sleep,
      tokens.stress,
    ];
    for (var i = 0; i < dotColors.length; i++) {
      final angle =
          -math.pi / 2 + (i * math.pi * 2 / dotColors.length) + 0.4 * progress;
      final dist = 70.0 + (i.isEven ? 8.0 : 0.0) * progress;
      final dotCenter = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      canvas.drawCircle(
        dotCenter,
        (i.isEven ? 5.5 : 4.0) * progress,
        Paint()..color = dotColors[i].withValues(alpha: 0.85),
      );
    }
  }

  void _drawMiniPill(Canvas canvas, Offset center, String text, Color color) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 64, height: 26),
      const Radius.circular(13),
    );
    canvas.drawRRect(rect, Paint()..color = tokens.surface);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = tokens.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    canvas.drawCircle(
      Offset(center.dx - 18, center.dy),
      3.5,
      Paint()..color = color,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - 10, center.dy - tp.height / 2));
  }

  void _drawSoftOrb(Canvas canvas, Offset center, double radius, Color color) {
    canvas.drawCircle(center, radius, Paint()..color = color);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawHeart(Canvas canvas, Offset center, double size, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy + size * 0.65)
      ..cubicTo(
        center.dx - size * 1.1,
        center.dy + size * 0.05,
        center.dx - size * 1.0,
        center.dy - size * 0.85,
        center.dx,
        center.dy - size * 0.25,
      )
      ..cubicTo(
        center.dx + size * 1.0,
        center.dy - size * 0.85,
        center.dx + size * 1.1,
        center.dy + size * 0.05,
        center.dx,
        center.dy + size * 0.65,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawFileBadge(
    Canvas canvas,
    Offset center,
    String label,
    Color color,
    double angle,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 62, height: 38),
      const Radius.circular(14),
    );
    canvas.drawRRect(rect, Paint()..color = tokens.surface);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = color.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final inner = radius * 0.28;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner,
        center.dy - inner,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner,
        center.dy + inner,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner,
        center.dy + inner,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner,
        center.dy - inner,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawCheckmark(Canvas canvas, Offset center, double size, Color color) {
    final path = Path()
      ..moveTo(center.dx - size * 0.7, center.dy)
      ..lineTo(center.dx - size * 0.15, center.dy + size * 0.55)
      ..lineTo(center.dx + size * 0.8, center.dy - size * 0.45);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.4, size * 0.26)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRepaint(covariant _OnboardingHeroPainter oldDelegate) {
    return oldDelegate.chapter != chapter ||
        oldDelegate.progress != progress ||
        oldDelegate.accent != accent ||
        oldDelegate.isDark != isDark;
  }
}
