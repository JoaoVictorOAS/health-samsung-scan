import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';
import 'package:health_samsung_scan/presentation/widgets/heart_rate_sparkline.dart';

void main() {
  final t1 = DateTime.utc(2026, 12, 18, 10);
  final t2 = DateTime.utc(2026, 12, 18, 11);

  test(
    'HealthRecordDeduplicator removes duplicates and retains richer metadata',
    () {
      const deduplicator = HealthRecordDeduplicator();
      final basic = HealthRecord(
        id: 'hc_1',
        metricType: HealthMetricType.heartRate,
        value: 72,
        unit: 'bpm',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.healthConnect,
      );
      final richer = HealthRecord(
        id: 'she_1',
        metricType: HealthMetricType.heartRate,
        value: 72,
        unit: 'bpm',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.samsungExport,
        deviceName: 'Galaxy Fit3',
        metadata: const <String, Object?>{'min_bpm': 68},
      );
      final newer = HealthRecord(
        id: 'hc_2',
        metricType: HealthMetricType.steps,
        value: 500,
        unit: 'count',
        startTime: t2,
        endTime: t2,
        source: HealthDataSourceType.healthConnect,
      );

      final result = deduplicator.deduplicate(<HealthRecord>[
        basic,
        richer,
        newer,
      ]);
      expect(result, hasLength(2));
      expect(result.first.id, 'hc_2');
      expect(result.last.id, 'she_1');
    },
  );

  test('HealthSummaryCalculator aggregates wristband metrics accurately', () {
    const calculator = HealthSummaryCalculator();
    final records = <HealthRecord>[
      HealthRecord(
        id: '1',
        metricType: HealthMetricType.steps,
        value: 4000,
        unit: 'count',
        startTime: t1,
        endTime: t2,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '2',
        metricType: HealthMetricType.heartRate,
        value: 60,
        unit: 'bpm',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '3',
        metricType: HealthMetricType.heartRate,
        value: 100,
        unit: 'bpm',
        startTime: t2,
        endTime: t2,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '4',
        metricType: HealthMetricType.sleepStage,
        value: 420,
        unit: 'min',
        startTime: t1,
        endTime: t2,
        source: HealthDataSourceType.samsungExport,
      ),
      HealthRecord(
        id: '5',
        metricType: HealthMetricType.oxygenSaturation,
        value: 97,
        unit: '%',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '6',
        metricType: HealthMetricType.stress,
        value: 35,
        unit: 'score',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.samsungExport,
      ),
      HealthRecord(
        id: '6b',
        metricType: HealthMetricType.stress,
        value: 62,
        unit: 'score',
        startTime: t2,
        endTime: t2,
        source: HealthDataSourceType.samsungExport,
      ),
      HealthRecord(
        id: '6-invalid',
        metricType: HealthMetricType.stress,
        value: 150,
        unit: 'score',
        startTime: t2.add(const Duration(minutes: 5)),
        endTime: t2.add(const Duration(minutes: 5)),
        source: HealthDataSourceType.samsungExport,
      ),
      HealthRecord(
        id: '7',
        metricType: HealthMetricType.weight,
        value: 74.5,
        unit: 'kg',
        startTime: t2,
        endTime: t2,
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: '8',
        metricType: HealthMetricType.height,
        value: 1.78,
        unit: 'm',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.healthConnect,
      ),
    ];

    final summary = calculator.calculate(records);
    expect(summary.totalSteps, 4000);
    expect(summary.averageHeartRate, 80);
    expect(summary.minHeartRate, 60);
    expect(summary.maxHeartRate, 100);
    expect(summary.latestHeartRate, 100);
    expect(summary.latestHeartRateAt, t2);
    expect(summary.heartRateSampleCount, 2);
    expect(summary.totalSleepMinutes, 420);
    expect(summary.averageOxygenSaturation, 97);
    expect(summary.averageStressScore, closeTo(48.5, 0.01));
    expect(summary.latestStressScore, 62);
    expect(summary.minStressScore, 35);
    expect(summary.maxStressScore, 62);
    expect(summary.stressSampleCount, 2);
    expect(summary.latestWeightKg, 74.5);
    expect(summary.latestWeightAt, t2);
    expect(summary.latestHeightMeters, 1.78);
    expect(summary.latestHeightAt, t1);
    expect(summary.bmi, closeTo(74.5 / (1.78 * 1.78), 0.01));
    expect(summary.totalRecords, 10);

    final summaryJson = summary.toJson();
    expect(summaryJson['latest_height_m'], 1.78);
    expect(summaryJson['latest_stress_score'], 62);
    expect(summaryJson['stress_sample_count'], 2);
    expect(summaryJson['bmi'], isNotNull);
  });

  test('SyncConfiguration migrates v1 config to v2 by enabling height', () {
    final legacyJson = <String, Object?>{
      'auto_sync_enabled': false,
      'interval_hours': 12,
      'lookback_days': 7,
      'drive_folder_name': 'Samsung Health Scans',
      'export_json': true,
      'export_csv': false,
      'wifi_only': true,
      'enabled_metrics': <String>['steps', 'heart_rate', 'weight'],
    };

    final migrated = SyncConfiguration.fromJson(legacyJson);
    expect(migrated.enabledMetrics, contains(HealthMetricType.height));
    expect(migrated.enabledMetrics, contains(HealthMetricType.weight));
    expect(
      migrated.toJson()['schema_version'],
      SyncConfiguration.currentSchemaVersion,
    );

    final v2WithoutHeight = SyncConfiguration.fromJson(<String, Object?>{
      ...legacyJson,
      'schema_version': SyncConfiguration.currentSchemaVersion,
    });
    expect(
      v2WithoutHeight.enabledMetrics,
      isNot(contains(HealthMetricType.height)),
    );
  });

  test('HealthSummaryCalculator separates resting HR and discards zero/negative bpm', () {
    const calculator = HealthSummaryCalculator();
    final records = <HealthRecord>[
      HealthRecord(
        id: 'hr-0',
        metricType: HealthMetricType.heartRate,
        value: 0,
        unit: 'bpm',
        startTime: t2.add(const Duration(minutes: 5)),
        endTime: t2.add(const Duration(minutes: 5)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'hr-rest',
        metricType: HealthMetricType.heartRate,
        value: 56,
        unit: 'bpm',
        startTime: t1,
        endTime: t1,
        source: HealthDataSourceType.healthConnect,
        metadata: const <String, Object?>{'heart_rate_kind': 'resting'},
      ),
      HealthRecord(
        id: 'hr-m1',
        metricType: HealthMetricType.heartRate,
        value: 72,
        unit: 'bpm',
        startTime: t1.add(const Duration(minutes: 10)),
        endTime: t1.add(const Duration(minutes: 10)),
        source: HealthDataSourceType.healthConnect,
        metadata: const <String, Object?>{'heart_rate_kind': 'measured'},
      ),
      HealthRecord(
        id: 'hr-m2',
        metricType: HealthMetricType.heartRate,
        value: 92,
        unit: 'bpm',
        startTime: t2,
        endTime: t2,
        source: HealthDataSourceType.healthConnect,
        metadata: const <String, Object?>{'heart_rate_kind': 'measured'},
      ),
    ];

    final summary = calculator.calculate(records);
    expect(summary.averageHeartRate, 82);
    expect(summary.minHeartRate, 72);
    expect(summary.maxHeartRate, 92);
    expect(summary.latestHeartRate, 92);
    expect(summary.latestHeartRateAt, t2);
    expect(summary.restingHeartRate, 56);
    expect(summary.heartRateSampleCount, 3);
  });

  test('HeartRateSparkline.downsample caps point count and preserves min/max peaks', () {
    final raw = List<double>.generate(300, (index) {
      if (index == 42) {
        return 45;
      }
      if (index == 210) {
        return 168;
      }
      return 70 + (index % 10).toDouble();
    });
    final reduced = HeartRateSparkline.downsample(raw, maxPoints: 96);
    expect(reduced.length, lessThanOrEqualTo(96));
    expect(reduced, contains(45));
    expect(reduced, contains(168));
  });

  test('JsonReportSerializer and CsvReportSerializer serialize safely', () {
    const calculator = HealthSummaryCalculator();
    final dangerousRecord = HealthRecord(
      id: '=CMD()',
      metricType: HealthMetricType.heartRate,
      value: 75,
      unit: 'bpm',
      startTime: t1,
      endTime: t1,
      source: HealthDataSourceType.samsungExport,
      deviceName: 'Galaxy, Watch "7"',
      metadata: const <String, Object?>{'tag': '+inject'},
    );
    final bundle = HealthReportBundle(
      generatedAt: t2,
      periodStart: t1,
      periodEnd: t2,
      sources: const <HealthDataSourceType>{HealthDataSourceType.samsungExport},
      records: <HealthRecord>[dangerousRecord],
      summary: calculator.calculate(<HealthRecord>[dangerousRecord]),
    );

    const jsonSerializer = JsonReportSerializer();
    final jsonReport = jsonSerializer.serialize(bundle);
    final decoded =
        jsonDecode(utf8.decode(jsonReport.bytes)) as Map<String, Object?>;
    expect(decoded['schema_version'], '1.0.0');
    expect((decoded['records'] as List<Object?>), hasLength(1));

    const csvSerializer = CsvReportSerializer();
    final csvReport = csvSerializer.serialize(bundle);
    final csvText = utf8.decode(csvReport.bytes);
    expect(csvText, contains("'=CMD()"));
    expect(csvText, contains('"Galaxy, Watch ""7"""'));
  });
}
