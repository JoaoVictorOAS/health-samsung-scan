import 'dart:math' as math;

import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class ActivityProgressRing extends StatelessWidget {
  const ActivityProgressRing({
    super.key,
    required this.steps,
    required this.goalSteps,
    this.size = 128,
  });

  final int steps;
  final int goalSteps;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final safeGoal = goalSteps <= 0 ? 1 : goalSteps;
    final progress = (steps / safeGoal).clamp(0.0, 1.0);
    final formattedSteps = NumberFormat.decimalPattern('pt_BR').format(steps);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ActivityRingPainter(
          progress: progress,
          trackColor: tokens.surfaceSubtle,
          progressColor: tokens.activity,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formattedSteps,
                    style: AppTypography.tabular(
                      TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'passos',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityRingPainter extends CustomPainter {
  const _ActivityRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 11.0;
    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    if (progress <= 0) {
      return;
    }

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      startAngle,
      sweepTotal * progress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ActivityRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
