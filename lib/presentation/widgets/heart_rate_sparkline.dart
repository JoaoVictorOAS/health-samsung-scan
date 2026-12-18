import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class HeartRateSparkline extends StatelessWidget {
  const HeartRateSparkline({
    super.key,
    required this.samples,
    this.height = 72,
  });

  final List<double> samples;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    if (samples.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Sem série de batimentos no período',
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          samples: samples,
          lineColor: tokens.heartRate,
          gridColor: tokens.hairline,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.samples,
    required this.lineColor,
    required this.gridColor,
  });

  final List<double> samples;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final midY = size.height * 0.5;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), gridPaint);

    if (samples.length == 1) {
      final dotPaint = Paint()..color = lineColor;
      final center = Offset(size.width / 2, midY);
      canvas.drawLine(
        Offset(0, midY),
        Offset(size.width, midY),
        Paint()
          ..color = lineColor.withValues(alpha: 0.35)
          ..strokeWidth = 2,
      );
      canvas.drawCircle(center, 5, dotPaint);
      return;
    }

    var minVal = samples.first;
    var maxVal = samples.first;
    for (final sample in samples.skip(1)) {
      if (sample < minVal) {
        minVal = sample;
      }
      if (sample > maxVal) {
        maxVal = sample;
      }
    }

    final span = (maxVal - minVal).abs();
    const verticalPad = 8.0;
    final usableHeight = size.height - (verticalPad * 2);
    final stepX = size.width / (samples.length - 1);

    final linePath = Path();
    final fillPath = Path();

    for (var i = 0; i < samples.length; i++) {
      final x = stepX * i;
      final normalized = span < 0.01 ? 0.5 : (samples[i] - minVal) / span;
      final y = size.height - verticalPad - (normalized * usableHeight);

      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          lineColor.withValues(alpha: 0.24),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    final lastNormalized = span < 0.01 ? 0.5 : (samples.last - minVal) / span;
    final lastY = size.height - verticalPad - (lastNormalized * usableHeight);
    canvas.drawCircle(Offset(size.width, lastY), 4, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor;
  }
}
