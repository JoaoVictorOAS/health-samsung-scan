import 'dart:math' as math;

import 'package:health_samsung_scan/application/services/chart_data_resolver.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/theme/chart_palette.dart';
import 'package:material_ui/material_ui.dart';

class InteractiveCartesianChart extends StatefulWidget {
  const InteractiveCartesianChart({
    super.key,
    required this.data,
    required this.height,
  });

  final ResolvedChartData data;
  final double height;

  @override
  State<InteractiveCartesianChart> createState() =>
      _InteractiveCartesianChartState();
}

class _InteractiveCartesianChartState extends State<InteractiveCartesianChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant InteractiveCartesianChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final length = widget.data.primarySeries.points.length;
    if (_selectedIndex != null && _selectedIndex! >= length) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final primary = widget.data.primarySeries;
    final secondary = widget.data.secondarySeries;
    final primaryColor = ChartPaletteResolver.resolveSeriesColor(
      tokens: tokens,
      role: primary.colorRole,
      explicitHex: primary.explicitColorHex,
    );
    final secondaryColor = secondary == null
        ? null
        : ChartPaletteResolver.resolveSeriesColor(
            tokens: tokens,
            role: secondary.colorRole,
            explicitHex: secondary.explicitColorHex,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _CartesianInspectorBar(
          data: widget.data,
          selectedIndex: _selectedIndex,
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          tokens: tokens,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => _selectFromDx(
                  details.localPosition.dx,
                  constraints.maxWidth,
                ),
                onHorizontalDragStart: (details) => _selectFromDx(
                  details.localPosition.dx,
                  constraints.maxWidth,
                ),
                onHorizontalDragUpdate: (details) => _selectFromDx(
                  details.localPosition.dx,
                  constraints.maxWidth,
                ),
                onDoubleTap: () => setState(() => _selectedIndex = null),
                child: CustomPaint(
                  painter: _CartesianPainter(
                    chartType: widget.data.spec.chartType,
                    primarySeries: primary,
                    secondarySeries: secondary,
                    primaryColor: primaryColor,
                    secondaryColor: secondaryColor,
                    goalValue: widget.data.goalValue,
                    selectedIndex: _selectedIndex,
                    gridColor: tokens.hairline,
                    labelColor: tokens.textSecondary,
                    surfaceColor: tokens.surface,
                  ),
                ),
              );
            },
          ),
        ),
        if (secondary != null) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: <Widget>[
              _LegendDot(
                color: primaryColor,
                label: primary.name,
                textColor: tokens.textSecondary,
              ),
              _LegendDot(
                color: secondaryColor!,
                label: secondary.name,
                textColor: tokens.textSecondary,
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _selectFromDx(double dx, double width) {
    final points = widget.data.primarySeries.points;
    if (points.isEmpty) {
      return;
    }
    const leftPad = _CartesianPainter.leftPadding;
    const rightPad = _CartesianPainter.rightPadding;
    final plotWidth = math.max(1.0, width - leftPad - rightPad);
    final relative = ((dx - leftPad) / plotWidth).clamp(0.0, 1.0);
    final index = (relative * (points.length - 1)).round().clamp(
      0,
      points.length - 1,
    );
    if (_selectedIndex != index) {
      setState(() => _selectedIndex = index);
    }
  }
}

class _CartesianInspectorBar extends StatelessWidget {
  const _CartesianInspectorBar({
    required this.data,
    required this.selectedIndex,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tokens,
  });

  final ResolvedChartData data;
  final int? selectedIndex;
  final Color primaryColor;
  final Color? secondaryColor;
  final AppTelemetryColors tokens;

  @override
  Widget build(BuildContext context) {
    final points = data.primarySeries.points;
    if (selectedIndex == null || selectedIndex! >= points.length) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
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
          const SizedBox(width: 6),
          Text(
            data.unit,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const Spacer(),
          if (data.deltaPercent != null)
            _DeltaBadge(deltaPercent: data.deltaPercent!, tokens: tokens),
        ],
      );
    }

    final point = points[selectedIndex!];
    final formattedPrimary = ChartDataResolver.formatMetricValue(
      point.value,
      data.primarySeries.unit,
    );
    final secondaryPoint =
        data.secondarySeries != null &&
            selectedIndex! < data.secondarySeries!.points.length
        ? data.secondarySeries!.points[selectedIndex!]
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        children: <Widget>[
          Text(
            point.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: primaryColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$formattedPrimary ${data.primarySeries.unit}',
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tabular(
                TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
            ),
          ),
          if (secondaryPoint != null && secondaryColor != null) ...<Widget>[
            const SizedBox(width: 10),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: secondaryColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${ChartDataResolver.formatMetricValue(secondaryPoint.value, data.secondarySeries!.unit)} ${data.secondarySeries!.unit}',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.deltaPercent, required this.tokens});

  final double deltaPercent;
  final AppTelemetryColors tokens;

  @override
  Widget build(BuildContext context) {
    final isPositive = deltaPercent >= 0;
    final color = isPositive ? tokens.activity : tokens.heartRate;
    final sign = isPositive ? '+' : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$sign${deltaPercent.toStringAsFixed(1)}%',
        style: AppTypography.tabular(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    required this.textColor,
  });

  final Color color;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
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
            color: textColor,
          ),
        ),
      ],
    );
  }
}

class _CartesianPainter extends CustomPainter {
  const _CartesianPainter({
    required this.chartType,
    required this.primarySeries,
    required this.secondarySeries,
    required this.primaryColor,
    required this.secondaryColor,
    required this.goalValue,
    required this.selectedIndex,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
  });

  static const double leftPadding = 40;
  static const double rightPadding = 12;
  static const double topPadding = 14;
  static const double bottomPadding = 26;

  final ChartVisualType chartType;
  final ChartSeries primarySeries;
  final ChartSeries? secondarySeries;
  final Color primaryColor;
  final Color? secondaryColor;
  final double? goalValue;
  final int? selectedIndex;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    final points = primarySeries.points;
    if (points.isEmpty) {
      return;
    }

    final plotWidth = math.max(1.0, size.width - leftPadding - rightPadding);
    final plotHeight = math.max(1.0, size.height - topPadding - bottomPadding);
    final plotRect = Rect.fromLTWH(
      leftPadding,
      topPadding,
      plotWidth,
      plotHeight,
    );

    final bounds = _computeYBounds();
    final minY = bounds.$1;
    final maxY = bounds.$2;
    final spanY = math.max(0.001, maxY - minY);

    double yFor(double value) {
      final normalized = ((value - minY) / spanY).clamp(0.0, 1.0);
      return plotRect.bottom - (normalized * plotRect.height);
    }

    _drawHorizontalGridAndYLabels(canvas, plotRect, minY, maxY);

    if (goalValue != null && goalValue! >= minY && goalValue! <= maxY) {
      _drawGoalLine(canvas, plotRect, yFor(goalValue!), goalValue!);
    }

    if (chartType == ChartVisualType.bar) {
      _drawBars(canvas, plotRect, yFor);
    } else {
      _drawLineSeries(
        canvas: canvas,
        plotRect: plotRect,
        points: points,
        color: primaryColor,
        fillArea: chartType == ChartVisualType.area,
        yFor: yFor,
      );
      if (secondarySeries != null && secondaryColor != null) {
        _drawLineSeries(
          canvas: canvas,
          plotRect: plotRect,
          points: secondarySeries!.points,
          color: secondaryColor!,
          fillArea: false,
          yFor: yFor,
        );
      }
    }

    _drawXAxisLabels(canvas, plotRect, points);

    if (selectedIndex != null && selectedIndex! < points.length) {
      _drawSelectionCrosshair(canvas, plotRect, yFor);
    }
  }

  (double, double) _computeYBounds() {
    var minVal = double.infinity;
    var maxVal = double.negativeInfinity;
    for (final p in primarySeries.points) {
      if (p.value < minVal) minVal = p.value;
      if (p.value > maxVal) maxVal = p.value;
    }
    if (secondarySeries != null) {
      for (final p in secondarySeries!.points) {
        if (p.value < minVal) minVal = p.value;
        if (p.value > maxVal) maxVal = p.value;
      }
    }
    if (goalValue != null && goalValue!.isFinite) {
      if (goalValue! > maxVal) maxVal = goalValue!;
    }
    if (!minVal.isFinite || !maxVal.isFinite) {
      return (0, 10);
    }
    if (chartType == ChartVisualType.bar) {
      final top = maxVal <= 0 ? 10.0 : maxVal * 1.15;
      return (0, top);
    }
    final pad = (maxVal - minVal).abs() * 0.14;
    final effectivePad = pad < 0.5 ? math.max(1.0, maxVal.abs() * 0.1) : pad;
    final lower = math.max(0.0, minVal - effectivePad);
    final upper = maxVal + effectivePad;
    return (lower, upper <= lower ? lower + 10 : upper);
  }

  void _drawHorizontalGridAndYLabels(
    Canvas canvas,
    Rect plotRect,
    double minY,
    double maxY,
  ) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    const steps = 3;
    for (var i = 0; i <= steps; i++) {
      final ratio = i / steps;
      final y = plotRect.bottom - (ratio * plotRect.height);
      canvas.drawLine(
        Offset(plotRect.left, y),
        Offset(plotRect.right, y),
        gridPaint,
      );
      final value = minY + (ratio * (maxY - minY));
      final text = _compactAxisLabel(value);
      final tp = _makeTextPainter(text, labelColor, 10);
      tp.paint(canvas, Offset(plotRect.left - tp.width - 6, y - tp.height / 2));
    }
  }

  void _drawGoalLine(
    Canvas canvas,
    Rect plotRect,
    double y,
    double targetValue,
  ) {
    final dashPaint = Paint()
      ..color = labelColor.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    const dashWidth = 5.0;
    const gap = 4.0;
    var x = plotRect.left;
    while (x < plotRect.right) {
      final end = math.min(x + dashWidth, plotRect.right);
      canvas.drawLine(Offset(x, y), Offset(end, y), dashPaint);
      x += dashWidth + gap;
    }

    final tag = 'Meta ${_compactAxisLabel(targetValue)}';
    final tp = _makeTextPainter(tag, labelColor, 9.5, bold: true);
    tp.paint(canvas, Offset(plotRect.right - tp.width - 2, y - tp.height - 2));
  }

  void _drawBars(
    Canvas canvas,
    Rect plotRect,
    double Function(double value) yFor,
  ) {
    final primaryPoints = primarySeries.points;
    final count = primaryPoints.length;
    final hasSecondary = secondarySeries != null && secondaryColor != null;
    final slotWidth = plotRect.width / count;
    final groupWidth = slotWidth * 0.68;
    final singleBarWidth = hasSecondary
        ? math.max(3.0, (groupWidth - 3.0) / 2)
        : math.max(4.0, math.min(28.0, groupWidth));

    for (var i = 0; i < count; i++) {
      final centerX = plotRect.left + (slotWidth * i) + (slotWidth / 2);
      final isSelected = selectedIndex == i;
      final primaryValue = primaryPoints[i].value;
      final topY = yFor(primaryValue);
      final rect = hasSecondary
          ? Rect.fromLTRB(
              centerX - singleBarWidth - 1.5,
              topY,
              centerX - 1.5,
              plotRect.bottom,
            )
          : Rect.fromLTRB(
              centerX - singleBarWidth / 2,
              topY,
              centerX + singleBarWidth / 2,
              plotRect.bottom,
            );
      final radius = Radius.circular(math.min(6, singleBarWidth / 2));
      canvas.drawRRect(
        RRect.fromRectAndCorners(rect, topLeft: radius, topRight: radius),
        Paint()
          ..color = primaryColor.withValues(
            alpha: selectedIndex == null || isSelected ? 0.92 : 0.45,
          ),
      );

      if (hasSecondary && i < secondarySeries!.points.length) {
        final secTopY = yFor(secondarySeries!.points[i].value);
        final secRect = Rect.fromLTRB(
          centerX + 1.5,
          secTopY,
          centerX + 1.5 + singleBarWidth,
          plotRect.bottom,
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(secRect, topLeft: radius, topRight: radius),
          Paint()
            ..color = secondaryColor!.withValues(
              alpha: selectedIndex == null || isSelected ? 0.88 : 0.42,
            ),
        );
      }
    }
  }

  void _drawLineSeries({
    required Canvas canvas,
    required Rect plotRect,
    required List<ChartSeriesPoint> points,
    required Color color,
    required bool fillArea,
    required double Function(double value) yFor,
  }) {
    if (points.isEmpty) {
      return;
    }

    final offsets = <Offset>[];
    if (points.length == 1) {
      final singleY = yFor(points.first.value);
      offsets.add(Offset(plotRect.center.dx, singleY));
    } else {
      final stepX = plotRect.width / (points.length - 1);
      for (var i = 0; i < points.length; i++) {
        offsets.add(Offset(plotRect.left + stepX * i, yFor(points[i].value)));
      }
    }

    if (offsets.length == 1) {
      canvas.drawCircle(offsets.first, 5, Paint()..color = color);
      return;
    }

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 0; i < offsets.length - 1; i++) {
      final current = offsets[i];
      final next = offsets[i + 1];
      final controlX = (current.dx + next.dx) / 2;
      linePath.cubicTo(
        controlX,
        current.dy,
        controlX,
        next.dy,
        next.dx,
        next.dy,
      );
    }

    if (fillArea) {
      final fillPath = Path.from(linePath)
        ..lineTo(offsets.last.dx, plotRect.bottom)
        ..lineTo(offsets.first.dx, plotRect.bottom)
        ..close();
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          color.withValues(alpha: 0.28),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(plotRect);
      canvas.drawPath(fillPath, Paint()..shader = gradient);
    }

    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (offsets.length <= 16) {
      for (final offset in offsets) {
        canvas.drawCircle(offset, 3.2, Paint()..color = surfaceColor);
        canvas.drawCircle(offset, 2.2, Paint()..color = color);
      }
    }
  }

  void _drawXAxisLabels(
    Canvas canvas,
    Rect plotRect,
    List<ChartSeriesPoint> points,
  ) {
    final maxLabels = math.max(2, (plotRect.width / 52).floor());
    final step = points.length <= maxLabels
        ? 1
        : (points.length / (maxLabels - 1)).ceil();

    for (var i = 0; i < points.length; i++) {
      final isFirst = i == 0;
      final isLast = i == points.length - 1;
      if (!isFirst && !isLast && i % step != 0) {
        continue;
      }
      final x = _xForIndex(plotRect, i, points.length);
      final tp = _makeTextPainter(points[i].label, labelColor, 10);
      final dx = (x - tp.width / 2).clamp(
        plotRect.left,
        math.max(plotRect.left, plotRect.right - tp.width),
      );
      tp.paint(canvas, Offset(dx.toDouble(), plotRect.bottom + 8));
    }
  }

  void _drawSelectionCrosshair(
    Canvas canvas,
    Rect plotRect,
    double Function(double value) yFor,
  ) {
    final index = selectedIndex!;
    final points = primarySeries.points;
    final x = _xForIndex(plotRect, index, points.length);
    canvas.drawLine(
      Offset(x, plotRect.top),
      Offset(x, plotRect.bottom),
      Paint()
        ..color = primaryColor.withValues(alpha: 0.45)
        ..strokeWidth = 1.2,
    );

    final y = yFor(points[index].value);
    canvas.drawCircle(Offset(x, y), 6, Paint()..color = surfaceColor);
    canvas.drawCircle(Offset(x, y), 4.2, Paint()..color = primaryColor);

    if (secondarySeries != null &&
        secondaryColor != null &&
        index < secondarySeries!.points.length) {
      final secY = yFor(secondarySeries!.points[index].value);
      canvas.drawCircle(Offset(x, secY), 5.5, Paint()..color = surfaceColor);
      canvas.drawCircle(Offset(x, secY), 3.8, Paint()..color = secondaryColor!);
    }
  }

  double _xForIndex(Rect plotRect, int index, int count) {
    if (chartType == ChartVisualType.bar) {
      final slot = plotRect.width / count;
      return plotRect.left + (slot * index) + (slot / 2);
    }
    if (count <= 1) {
      return plotRect.center.dx;
    }
    return plotRect.left + (plotRect.width / (count - 1)) * index;
  }

  String _compactAxisLabel(double value) {
    final abs = value.abs();
    if (abs >= 10000) {
      return '${(value / 1000).toStringAsFixed(0)}k';
    }
    if (abs >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    if (abs >= 100 || value == value.roundToDouble()) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1);
  }

  TextPainter _makeTextPainter(
    String text,
    Color color,
    double fontSize, {
    bool bold = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return painter;
  }

  @override
  bool shouldRepaint(covariant _CartesianPainter oldDelegate) {
    return oldDelegate.chartType != chartType ||
        oldDelegate.primarySeries != primarySeries ||
        oldDelegate.secondarySeries != secondarySeries ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.goalValue != goalValue ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.surfaceColor != surfaceColor;
  }
}
