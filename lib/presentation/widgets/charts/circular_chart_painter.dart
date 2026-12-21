import 'dart:math' as math;

import 'package:health_samsung_scan/application/services/chart_data_resolver.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/theme/chart_palette.dart';
import 'package:material_ui/material_ui.dart';

class InteractiveCircularChart extends StatefulWidget {
  const InteractiveCircularChart({
    super.key,
    required this.data,
    required this.height,
  });

  final ResolvedChartData data;
  final double height;

  @override
  State<InteractiveCircularChart> createState() =>
      _InteractiveCircularChartState();
}

class _InteractiveCircularChartState extends State<InteractiveCircularChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant InteractiveCircularChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex != null &&
        _selectedIndex! >= widget.data.categories.length) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final slices = widget.data.categories;
    final isDonut = widget.data.spec.chartType == ChartVisualType.donut;
    final colors = <Color>[
      for (var i = 0; i < slices.length; i++)
        ChartPaletteResolver.resolveSliceColor(
          tokens: tokens,
          index: i,
          fallbackRole: widget.data.primarySeries.colorRole,
          semanticStatusKey: slices[i].semanticStatusKey,
          explicitHex: widget.data.spec.colorHex,
        ),
    ];

    final selectedSlice = _selectedIndex != null
        ? slices[_selectedIndex!]
        : null;
    final centerValue = selectedSlice != null
        ? '${selectedSlice.percentage.toStringAsFixed(0)}%'
        : widget.data.formattedHeadline;
    final centerLabel = selectedSlice != null
        ? selectedSlice.label
        : widget.data.unit;
    final diameter = math.min(widget.height, 164.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: diameter,
          height: diameter,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              CustomPaint(
                size: Size.square(diameter),
                painter: _CircularSlicesPainter(
                  slices: slices,
                  colors: colors,
                  isDonut: isDonut,
                  selectedIndex: _selectedIndex,
                  trackColor: tokens.surface,
                ),
              ),
              if (isDonut)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        centerValue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        centerLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: <Widget>[
            for (var i = 0; i < slices.length; i++)
              _SliceLegendChip(
                label: slices[i].label,
                valueText:
                    '${ChartDataResolver.formatMetricValue(slices[i].value, widget.data.unit)} · ${slices[i].percentage.toStringAsFixed(0)}%',
                color: colors[i],
                selected: _selectedIndex == i,
                tokens: tokens,
                onTap: () {
                  setState(() {
                    _selectedIndex = _selectedIndex == i ? null : i;
                  });
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _SliceLegendChip extends StatelessWidget {
  const _SliceLegendChip({
    required this.label,
    required this.valueText,
    required this.color,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final String label;
  final String valueText;
  final Color color;
  final bool selected;
  final AppTelemetryColors tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.14)
              : tokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? color : tokens.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              valueText,
              style: AppTypography.tabular(
                TextStyle(fontSize: 10.5, color: tokens.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircularSlicesPainter extends CustomPainter {
  const _CircularSlicesPainter({
    required this.slices,
    required this.colors,
    required this.isDonut,
    required this.selectedIndex,
    required this.trackColor,
  });

  final List<ChartCategorySlice> slices;
  final List<Color> colors;
  final bool isDonut;
  final int? selectedIndex;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (acc, s) => acc + s.value);
    if (total <= 0) {
      return;
    }

    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = (math.min(size.width, size.height) / 2) - 6;
    var startAngle = -math.pi / 2;

    for (var i = 0; i < slices.length; i++) {
      final sweep = (slices[i].value / total) * (2 * math.pi);
      final isSelected = selectedIndex == i;
      final radius = isSelected ? outerRadius + 4 : outerRadius;
      final paint = Paint()
        ..color = colors[i].withValues(
          alpha: selectedIndex == null || isSelected ? 1.0 : 0.45,
        )
        ..style = isDonut ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = isDonut ? (isSelected ? 24 : 20) : 0
        ..strokeCap = StrokeCap.butt;

      if (isDonut) {
        final adjustedRadius = radius - 12;
        final rect = Rect.fromCircle(center: center, radius: adjustedRadius);
        const gap = 0.03;
        final effectiveSweep = sweep > gap * 2 ? sweep - gap : sweep;
        canvas.drawArc(
          rect,
          startAngle + (sweep > gap * 2 ? gap / 2 : 0),
          effectiveSweep,
          false,
          paint,
        );
      } else {
        final rect = Rect.fromCircle(center: center, radius: radius);
        canvas.drawArc(rect, startAngle, sweep, true, paint);
        canvas.drawArc(
          rect,
          startAngle,
          sweep,
          true,
          Paint()
            ..color = trackColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }

      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CircularSlicesPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.colors != colors ||
        oldDelegate.isDonut != isDonut ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}

class RadialGaugeChart extends StatelessWidget {
  const RadialGaugeChart({super.key, required this.data, required this.height});

  final ResolvedChartData data;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final goal = data.goalValue ?? 100;
    final headline = data.headlineValue ?? 0;
    final progress = (goal > 0 ? headline / goal : 0).clamp(0.0, 1.0);
    final percentageText = '${(progress * 100).round()}%';

    final baseColor = ChartPaletteResolver.resolveSeriesColor(
      tokens: tokens,
      role: data.primarySeries.colorRole,
      explicitHex: data.spec.colorHex,
    );
    final activeColor = data.spec.colorHex != null
        ? baseColor
        : progress >= 0.85
        ? tokens.activity
        : progress >= 0.45
        ? baseColor
        : tokens.stress;

    final remaining = math.max(0.0, goal - headline);
    final gaugeSize = math.min(height, 152.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: gaugeSize,
          height: gaugeSize * 0.82,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              CustomPaint(
                size: Size(gaugeSize, gaugeSize * 0.82),
                painter: _GaugeArcPainter(
                  progress: progress.toDouble(),
                  activeColor: activeColor,
                  trackColor: tokens.surfaceSubtle,
                ),
              ),
              Positioned(
                top: gaugeSize * 0.28,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      data.formattedHeadline,
                      style: AppTypography.tabular(
                        TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    Text(
                      '$percentageText da meta',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: activeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                'Meta: ${ChartDataResolver.formatMetricValue(goal, data.unit)} ${data.unit}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.start,
                style: AppTypography.tabular(
                  TextStyle(fontSize: 11.5, color: tokens.textSecondary),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                remaining > 0
                    ? 'Faltam ${ChartDataResolver.formatMetricValue(remaining, data.unit)}'
                    : 'Meta atingida',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: remaining > 0
                        ? tokens.textSecondary
                        : tokens.activity,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GaugeArcPainter extends CustomPainter {
  const _GaugeArcPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const startAngle = math.pi * 0.83;
    const sweepTotal = math.pi * 1.34;
    final radius = (math.min(size.width, size.height) / 2) - 4;
    final center = Offset(size.width / 2, size.height * 0.56);
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      startAngle,
      sweepTotal,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );

    if (progress > 0) {
      canvas.drawArc(
        rect,
        startAngle,
        sweepTotal * progress,
        false,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GaugeArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}
