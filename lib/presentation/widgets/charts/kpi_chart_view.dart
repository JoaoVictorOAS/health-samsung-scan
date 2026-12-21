import 'package:health_samsung_scan/application/services/chart_data_resolver.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/theme/chart_palette.dart';
import 'package:material_ui/material_ui.dart';

class KpiChartView extends StatelessWidget {
  const KpiChartView({super.key, required this.data});

  final ResolvedChartData data;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final accent = ChartPaletteResolver.resolveSeriesColor(
      tokens: tokens,
      role: data.primarySeries.colorRole,
      explicitHex: data.primarySeries.explicitColorHex,
    );
    final points = data.primarySeries.points;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(
              child: Text(
                data.formattedHeadline,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                    letterSpacing: -0.9,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              data.unit,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: tokens.textSecondary,
              ),
            ),
            const Spacer(),
            if (data.deltaPercent != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      (data.deltaPercent! >= 0
                              ? tokens.activity
                              : tokens.heartRate)
                          .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${data.deltaPercent! >= 0 ? '+' : ''}${data.deltaPercent!.toStringAsFixed(1)}%',
                  style: AppTypography.tabular(
                    TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: data.deltaPercent! >= 0
                          ? tokens.activity
                          : tokens.heartRate,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (points.length >= 2) ...<Widget>[
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: CustomPaint(
              painter: _MiniSparklinePainter(
                values: points.map((p) => p.value).toList(),
                color: accent,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            if (data.minValue != null)
              Expanded(
                child: _KpiStatCell(
                  label: 'Mín',
                  value: ChartDataResolver.formatMetricValue(
                    data.minValue!,
                    data.unit,
                  ),
                  tokens: tokens,
                ),
              ),
            if (data.avgValue != null)
              Expanded(
                child: _KpiStatCell(
                  label: 'Méd',
                  value: ChartDataResolver.formatMetricValue(
                    data.avgValue!,
                    data.unit,
                  ),
                  tokens: tokens,
                ),
              ),
            if (data.maxValue != null)
              Expanded(
                child: _KpiStatCell(
                  label: 'Máx',
                  value: ChartDataResolver.formatMetricValue(
                    data.maxValue!,
                    data.unit,
                  ),
                  tokens: tokens,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _KpiStatCell extends StatelessWidget {
  const _KpiStatCell({
    required this.label,
    required this.value,
    required this.tokens,
  });

  final String label;
  final String value;
  final AppTelemetryColors tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 10, color: tokens.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.tabular(
              TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  const _MiniSparklinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      return;
    }
    var minVal = values.first;
    var maxVal = values.first;
    for (final v in values.skip(1)) {
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    final span = (maxVal - minVal).abs();
    final stepX = size.width / (values.length - 1);
    final linePath = Path();
    final fillPath = Path();

    for (var i = 0; i < values.length; i++) {
      final normalized = span < 0.01 ? 0.5 : (values[i] - minVal) / span;
      final x = stepX * i;
      final y = size.height - 4 - (normalized * (size.height - 8));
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

    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}
