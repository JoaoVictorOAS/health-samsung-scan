import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';

void main() {
  const registry = HealthChartMetricRegistry();

  test('catalog exposes 17 unique metrics with valid defaults', () {
    expect(registry.all.length, 17);
    expect(registry.allKeys.toSet().length, 17);
    for (final metric in registry.all) {
      expect(
        metric.supportedChartTypes,
        contains(metric.defaultChartType),
        reason: '${metric.key} default chart must be supported',
      );
      expect(metric.requiredHealthMetrics, isNotEmpty);
    }
  });

  test('validateAndNormalize rejects empty title or unknown metric', () {
    const emptyTitle = ChartWidgetSpec(
      id: 'w1',
      title: '   ',
      chartType: ChartVisualType.bar,
      metricKey: 'steps',
      timeRange: ChartTimeRange.last7Days,
      aggregation: ChartAggregation.sum,
      granularity: ChartGranularity.daily,
    );
    expect(
      () => registry.validateAndNormalize(emptyTitle),
      throwsA(isA<ChartSpecValidationException>()),
    );

    const unknownMetric = ChartWidgetSpec(
      id: 'w2',
      title: 'Desconhecido',
      chartType: ChartVisualType.bar,
      metricKey: 'not_a_metric',
      timeRange: ChartTimeRange.last7Days,
      aggregation: ChartAggregation.sum,
      granularity: ChartGranularity.daily,
    );
    expect(
      () => registry.validateAndNormalize(unknownMetric),
      throwsA(isA<ChartSpecValidationException>()),
    );
  });

  test(
    'validateAndNormalize normalizes incompatible type, color, and goal',
    () {
      const raw = ChartWidgetSpec(
        id: 'w3',
        title: '  Zonas de Estresse  ',
        chartType: ChartVisualType.area,
        metricKey: 'stress_zones',
        secondaryMetricKey: 'steps',
        timeRange: ChartTimeRange.last30Days,
        aggregation: ChartAggregation.count,
        granularity: ChartGranularity.daily,
        colorHex: 'invalid',
      );
      final normalized = registry.validateAndNormalize(raw);
      expect(normalized.title, 'Zonas de Estresse');
      expect(normalized.chartType, ChartVisualType.donut);
      expect(normalized.granularity, ChartGranularity.category);
      expect(normalized.secondaryMetricKey, isNull);
      expect(normalized.colorHex, isNull);

      const gaugeWithoutGoal = ChartWidgetSpec(
        id: 'w4',
        title: 'Meta passos',
        chartType: ChartVisualType.radialGauge,
        metricKey: 'steps',
        timeRange: ChartTimeRange.last24Hours,
        aggregation: ChartAggregation.sum,
        granularity: ChartGranularity.hourly,
        colorHex: '#0f62fe',
      );
      final normalizedGauge = registry.validateAndNormalize(gaugeWithoutGoal);
      expect(normalizedGauge.goalValue, 10000);
      expect(normalizedGauge.colorHex, '#0F62FE');
    },
  );

  test('requiredHealthMetricsFor maps derived and secondary metrics', () {
    const bmiSpec = ChartWidgetSpec(
      id: 'bmi',
      title: 'IMC',
      chartType: ChartVisualType.line,
      metricKey: 'bmi',
      secondaryMetricKey: 'calories',
      timeRange: ChartTimeRange.last30Days,
      aggregation: ChartAggregation.latest,
      granularity: ChartGranularity.daily,
    );
    expect(
      registry.requiredHealthMetricsFor(bmiSpec),
      containsAll(<HealthMetricType>[
        HealthMetricType.weight,
        HealthMetricType.height,
        HealthMetricType.calories,
      ]),
    );
  });

  test('countAvailableRecordsByMetric counts finite records accurately', () {
    final now = DateTime.utc(2026, 12, 21, 12);
    final records = <HealthRecord>[
      HealthRecord(
        id: '1',
        metricType: HealthMetricType.heartRate,
        value: 72,
        unit: 'bpm',
        startTime: now,
        endTime: now,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '2',
        metricType: HealthMetricType.heartRate,
        value: double.nan,
        unit: 'bpm',
        startTime: now,
        endTime: now,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '3',
        metricType: HealthMetricType.weight,
        value: 74.5,
        unit: 'kg',
        startTime: now,
        endTime: now,
        source: HealthDataSourceType.healthConnect,
      ),
    ];

    final counts = registry.countAvailableRecordsByMetric(records);
    expect(counts['heart_rate'], 1);
    expect(counts['hr_zones'], 1);
    expect(counts['bmi'], 1);
    expect(counts['steps'], 0);

    final catalogJson = jsonDecode(registry.exportCatalogPromptJson()) as List;
    expect(catalogJson.length, 17);
  });
}
