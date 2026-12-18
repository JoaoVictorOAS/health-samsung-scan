import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';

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
        id: '7',
        metricType: HealthMetricType.weight,
        value: 74.5,
        unit: 'kg',
        startTime: t2,
        endTime: t2,
        source: HealthDataSourceType.healthConnect,
      ),
    ];

    final summary = calculator.calculate(records);
    expect(summary.totalSteps, 4000);
    expect(summary.averageHeartRate, 80);
    expect(summary.minHeartRate, 60);
    expect(summary.maxHeartRate, 100);
    expect(summary.totalSleepMinutes, 420);
    expect(summary.averageOxygenSaturation, 97);
    expect(summary.averageStressScore, 35);
    expect(summary.latestWeightKg, 74.5);
    expect(summary.totalRecords, 7);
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
