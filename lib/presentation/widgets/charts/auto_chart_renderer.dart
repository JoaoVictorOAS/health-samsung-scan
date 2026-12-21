import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/cartesian_chart_painter.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/circular_chart_painter.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/kpi_chart_view.dart';
import 'package:material_ui/material_ui.dart';

class AutoChartRenderer extends StatelessWidget {
  const AutoChartRenderer({super.key, required this.data, this.height = 190});

  final ResolvedChartData data;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return _ChartEmptyState(
        message:
            data.emptyReason ??
            'Ainda não há dados disponíveis para exibir este gráfico.',
        height: height,
      );
    }

    switch (data.spec.chartType) {
      case ChartVisualType.bar:
      case ChartVisualType.line:
      case ChartVisualType.area:
        return InteractiveCartesianChart(data: data, height: height);
      case ChartVisualType.donut:
      case ChartVisualType.pie:
        return InteractiveCircularChart(data: data, height: height);
      case ChartVisualType.radialGauge:
        return RadialGaugeChart(data: data, height: height);
      case ChartVisualType.kpi:
        return KpiChartView(data: data);
    }
  }
}

class _ChartEmptyState extends StatelessWidget {
  const _ChartEmptyState({required this.message, required this.height});

  final String message;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: height * 0.65),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.insert_chart_outlined_rounded,
            size: 28,
            color: tokens.textSecondary,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
