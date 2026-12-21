import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/chart_data_resolver.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';

void main() {
  const resolver = ChartDataResolver();
  final now = DateTime.utc(2026, 12, 21, 18, 0);

  HealthRecord rec(
    String id,
    HealthMetricType type,
    double value,
    String unit,
    Duration ago, {
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    final ts = now.subtract(ago);
    return HealthRecord(
      id: id,
      metricType: type,
      value: value,
      unit: unit,
      startTime: ts,
      endTime: ts,
      source: HealthDataSourceType.healthConnect,
      metadata: metadata,
    );
  }

  test('resolves standard steps time-series with goal progress and delta', () {
    final records = <HealthRecord>[
      rec('s1', HealthMetricType.steps, 4000, 'count', const Duration(days: 2)),
      rec('s2', HealthMetricType.steps, 6000, 'count', const Duration(days: 1)),
    ];
    const spec = ChartWidgetSpec(
      id: 'steps_bar',
      title: 'Passos',
      chartType: ChartVisualType.bar,
      metricKey: 'steps',
      timeRange: ChartTimeRange.last7Days,
      aggregation: ChartAggregation.sum,
      granularity: ChartGranularity.daily,
      goalValue: 10000,
    );

    final resolved = resolver.resolve(
      spec: spec,
      records: records,
      nowUtc: now,
    );
    expect(resolved.isEmpty, isFalse);
    expect(resolved.primarySeries.points.length, 2);
    expect(resolved.headlineValue, 10000);
    expect(resolved.goalProgress, 1.0);
    expect(resolved.deltaPercent, 50.0);
  });

  test('resolves heart rate zones and stress zones categorically', () {
    final records = <HealthRecord>[
      rec(
        'h1',
        HealthMetricType.heartRate,
        55,
        'bpm',
        const Duration(hours: 1),
      ),
      rec(
        'h2',
        HealthMetricType.heartRate,
        78,
        'bpm',
        const Duration(hours: 2),
      ),
      rec(
        'h3',
        HealthMetricType.heartRate,
        118,
        'bpm',
        const Duration(hours: 3),
      ),
      rec(
        'h4',
        HealthMetricType.heartRate,
        145,
        'bpm',
        const Duration(hours: 4),
      ),
      rec(
        'h5',
        HealthMetricType.heartRate,
        168,
        'bpm',
        const Duration(hours: 5),
      ),
      rec(
        'st1',
        HealthMetricType.stress,
        20,
        'score',
        const Duration(hours: 1),
      ),
      rec(
        'st2',
        HealthMetricType.stress,
        62,
        'score',
        const Duration(hours: 2),
      ),
    ];

    final hrResolved = resolver.resolve(
      spec: const ChartWidgetSpec(
        id: 'hrz',
        title: 'Zonas FC',
        chartType: ChartVisualType.donut,
        metricKey: 'hr_zones',
        timeRange: ChartTimeRange.last7Days,
        aggregation: ChartAggregation.count,
        granularity: ChartGranularity.category,
      ),
      records: records,
      nowUtc: now,
    );
    expect(hrResolved.categories.length, 5);
    expect(hrResolved.headlineValue, 5);

    final stressResolved = resolver.resolve(
      spec: const ChartWidgetSpec(
        id: 'sz',
        title: 'Faixas Estresse',
        chartType: ChartVisualType.pie,
        metricKey: 'stress_zones',
        timeRange: ChartTimeRange.last7Days,
        aggregation: ChartAggregation.count,
        granularity: ChartGranularity.category,
      ),
      records: records,
      nowUtc: now,
    );
    expect(stressResolved.categories.length, 2);
    expect(stressResolved.categories.first.percentage, 50.0);
  });

  test('resolves BMI using latest height outside window and cm conversion', () {
    final records = <HealthRecord>[
      rec('w1', HealthMetricType.weight, 75, 'kg', const Duration(days: 1)),
      rec('ht1', HealthMetricType.height, 175, 'cm', const Duration(days: 400)),
    ];

    final resolved = resolver.resolve(
      spec: const ChartWidgetSpec(
        id: 'bmi_line',
        title: 'IMC',
        chartType: ChartVisualType.line,
        metricKey: 'bmi',
        timeRange: ChartTimeRange.last7Days,
        aggregation: ChartAggregation.latest,
        granularity: ChartGranularity.daily,
      ),
      records: records,
      nowUtc: now,
    );
    expect(resolved.isEmpty, isFalse);
    expect(resolved.headlineValue, closeTo(24.49, 0.05));
    expect(resolved.formattedHeadline, '24.5');
  });

  test(
    'resolves dual-series blood pressure and sleep stages / weekday steps',
    () {
      final records = <HealthRecord>[
        rec(
          'bp1',
          HealthMetricType.bloodPressureSystolic,
          120,
          'mmHg',
          const Duration(days: 1),
        ),
        rec(
          'bp2',
          HealthMetricType.bloodPressureDiastolic,
          80,
          'mmHg',
          const Duration(days: 1),
        ),
        rec(
          'sl1',
          HealthMetricType.sleepStage,
          90,
          'min',
          const Duration(hours: 8),
          metadata: const <String, Object?>{'stage': 'deep'},
        ),
        rec(
          'sl2',
          HealthMetricType.sleepStage,
          120,
          'min',
          const Duration(hours: 6),
          metadata: const <String, Object?>{'stage': 'rem'},
        ),
        rec(
          'ex1',
          HealthMetricType.exercise,
          40,
          'min',
          const Duration(hours: 4),
          metadata: const <String, Object?>{'exercise_type': 'Corrida'},
        ),
        rec(
          'wd1',
          HealthMetricType.steps,
          5000,
          'count',
          const Duration(hours: 3),
        ),
      ];

      final bp = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'bp',
          title: 'Pressão',
          chartType: ChartVisualType.line,
          metricKey: 'blood_pressure',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.avg,
          granularity: ChartGranularity.daily,
        ),
        records: records,
        nowUtc: now,
      );
      expect(bp.formattedHeadline, '120/80');
      expect(bp.secondarySeries, isNotNull);

      final sleep = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'sleep_s',
          title: 'Fases Sono',
          chartType: ChartVisualType.donut,
          metricKey: 'sleep_stages',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.category,
        ),
        records: records,
        nowUtc: now,
      );
      expect(
        sleep.categories.map((e) => e.label),
        containsAll(<String>['Profundo', 'REM']),
      );

      final exercise = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'ex_t',
          title: 'Treinos',
          chartType: ChartVisualType.donut,
          metricKey: 'exercise_types',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.category,
        ),
        records: records,
        nowUtc: now,
      );
      expect(exercise.categories.first.label, 'Corrida');

      final weekday = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'wd',
          title: 'Semana',
          chartType: ChartVisualType.bar,
          metricKey: 'weekday_activity',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.category,
        ),
        records: records,
        nowUtc: now,
      );
      expect(weekday.categories.length, 7);
    },
  );

  test('returns helpful emptyReason when no data in window', () {
    final resolved = resolver.resolve(
      spec: const ChartWidgetSpec(
        id: 'empty_spo2',
        title: 'SpO2',
        chartType: ChartVisualType.line,
        metricKey: 'oxygen_saturation',
        timeRange: ChartTimeRange.last24Hours,
        aggregation: ChartAggregation.avg,
        granularity: ChartGranularity.auto,
      ),
      records: const <HealthRecord>[],
      nowUtc: now,
    );
    expect(resolved.isEmpty, isTrue);
    expect(resolved.emptyReason, contains('Saturação SpO2'));
  });
}
