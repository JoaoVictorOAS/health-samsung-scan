import 'package:health_samsung_scan/domain/entities/chart_spec.dart';

abstract interface class ChartSpecGenerator {
  Future<AiChartGenerationResult> generate({
    required String prompt,
    required List<ChartMetricDefinition> catalog,
    required Map<String, int> availableRecordCountsByMetric,
    required AiChartSettings settings,
  });
}
