import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/application/use_cases/import_samsung_export_use_case.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/in_memory_imported_record_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/body_metrics_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/exercise_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/heart_rate_binning_json_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/heart_rate_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/pedometer_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/sleep_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/spo2_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_binning_json_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_data_source.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';

void main() {
  const tableReader = SamsungCsvTableReader();

  group('SamsungStreamMatcher', () {
    const matcher = SamsungStreamMatcher();

    test('matches exact stream file and prevents prefix collision', () {
      expect(
        matcher.matches(
          'samsunghealth_user/com.samsung.shealth.exercise.20261218.csv',
          const <String>['com.samsung.shealth.exercise'],
        ),
        isTrue,
      );
      expect(
        matcher.matches(
          'samsunghealth_user/com.samsung.shealth.exercise.weather.20261218.csv',
          const <String>['com.samsung.shealth.exercise'],
        ),
        isFalse,
      );
    });
  });

  group('Samsung metric CSV parsers', () {
    test('HeartRateCsvParser extracts heart rate records', () {
      const parser = HeartRateCsvParser();
      const csv =
          'com.samsung.shealth.tracker.heart_rate,1,3\n'
          'datauuid,start_time,end_time,heart_rate,min,max,time_offset,deviceuuid,\n'
          'hr-1,2026-12-15 08:00:00.000,2026-12-15 08:01:00.000,74,68,81,UTC-0300,watch-1,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.shealth.tracker.heart_rate.20261218.csv',
      );
      expect(records, hasLength(1));
      expect(records.first.metricType, HealthMetricType.heartRate);
      expect(records.first.value, 74);
      expect(records.first.deviceName, 'watch-1');
      expect(records.first.metadata['min_bpm'], 68);
      expect(records.first.metadata['max_bpm'], 81);
    });

    test('PedometerCsvParser emits steps, calories, and distance', () {
      const parser = PedometerCsvParser();
      const csv =
          'com.samsung.shealth.tracker.pedometer_day_summary,1,3\n'
          'datauuid,day_time,step_count,calorie,distance,time_offset,\n'
          'ped-1,1765756800000,8420,315.5,6120.4,UTC-0300,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName:
            'com.samsung.shealth.tracker.pedometer_day_summary.20261218.csv',
      );
      expect(records, hasLength(3));
      expect(
        records.map((HealthRecord r) => r.metricType),
        containsAll(<HealthMetricType>[
          HealthMetricType.steps,
          HealthMetricType.calories,
          HealthMetricType.distance,
        ]),
      );
    });

    test('SleepCsvParser extracts duration in minutes and sleep score', () {
      const parser = SleepCsvParser();
      const csv =
          'com.samsung.shealth.sleep,1,3\n'
          'datauuid,start_time,end_time,sleep_duration,efficiency,sleep_score,\n'
          'slp-1,2026-12-15 01:00:00.000,2026-12-15 08:30:00.000,450,92,84,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.shealth.sleep.20261218.csv',
      );
      expect(records, hasLength(1));
      expect(records.first.metricType, HealthMetricType.sleepStage);
      expect(records.first.value, 450);
      expect(records.first.metadata['sleep_score'], 84);
    });

    test('StressCsvParser extracts stress score', () {
      const parser = StressCsvParser();
      const csv =
          'com.samsung.shealth.stress,1,3\n'
          'datauuid,start_time,end_time,score,min,max,\n'
          'str-1,2026-12-15 12:00:00.000,2026-12-15 12:05:00.000,42,30,61,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.shealth.stress.20261218.csv',
      );
      expect(records, hasLength(1));
      expect(records.first.metricType, HealthMetricType.stress);
      expect(records.first.value, 42);
    });

    test('ExerciseCsvParser converts duration milliseconds to minutes', () {
      const parser = ExerciseCsvParser();
      const csv =
          'com.samsung.shealth.exercise,1,3\n'
          'datauuid,start_time,end_time,duration,exercise_type,calorie,distance,\n'
          'ex-1,2026-12-15 09:00:00.000,2026-12-15 09:45:00.000,2700000,1002,380,5200,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.shealth.exercise.20261218.csv',
      );
      expect(records, hasLength(1));
      expect(records.first.metricType, HealthMetricType.exercise);
      expect(records.first.value, 45);
      expect(records.first.metadata['calories_kcal'], 380);
    });

    test('Spo2CsvParser extracts oxygen saturation percentage', () {
      const parser = Spo2CsvParser();
      const csv =
          'com.samsung.shealth.tracker.oxygen_saturation,1,3\n'
          'datauuid,start_time,end_time,spo2,min,max,\n'
          'ox-1,2026-12-15 06:00:00.000,2026-12-15 06:05:00.000,98,95,99,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.shealth.tracker.oxygen_saturation.20261218.csv',
      );
      expect(records, hasLength(1));
      expect(records.first.metricType, HealthMetricType.oxygenSaturation);
      expect(records.first.value, 98);
    });
  });

  group('SamsungExportFileReader', () {
    test(
      'reads valid CSV entries and skips path traversal and non-CSV files',
      () async {
        final archive = Archive()
          ..addFile(
            ArchiveFile.string(
              'export/com.samsung.shealth.stress.20261218.csv',
              'score\n30\n',
            ),
          )
          ..addFile(ArchiveFile.string('../evil.csv', 'score\n99\n'))
          ..addFile(ArchiveFile.string('export/readme.txt', 'ignored'));

        final encoded = ZipEncoder().encodeBytes(archive);
        const reader = SamsungExportFileReader();
        final files = await reader.readFromZipBytes(
          Uint8List.fromList(encoded),
        );

        expect(files, hasLength(1));
        expect(
          files.first.fileName,
          'export/com.samsung.shealth.stress.20261218.csv',
        );
      },
    );

    test(
      'throws ExportParsingException when uncompressed size exceeds limit',
      () async {
        final archive = Archive()
          ..addFile(
            ArchiveFile.string(
              'export/big.csv',
              List<String>.filled(200, 'a').join(),
            ),
          );
        final encoded = ZipEncoder().encodeBytes(archive);
        const reader = SamsungExportFileReader(maxUncompressedBytes: 50);

        await expectLater(
          reader.readFromZipBytes(Uint8List.fromList(encoded)),
          throwsA(isA<ExportParsingException>()),
        );
      },
    );

    test('throws ExportParsingException on corrupt zip bytes', () async {
      const reader = SamsungExportFileReader();
      final corrupt = Uint8List.fromList(utf8.encode('not-a-zip'));

      await expectLater(
        reader.readFromZipBytes(corrupt),
        throwsA(isA<ExportParsingException>()),
      );
    });

    test('HeartRateCsvParser supports namespaced columns and min/max fallback', () {
      const parser = HeartRateCsvParser();
      expect(
        parser.canParse('com.samsung.health.heart_rate.20261218.csv'),
        isTrue,
      );
      const csv =
          'com.samsung.health.heart_rate,1,3\n'
          'com.samsung.health.heart_rate.datauuid,com.samsung.health.heart_rate.start_time,com.samsung.health.heart_rate.end_time,com.samsung.health.heart_rate.heart_rate,com.samsung.health.heart_rate.min,com.samsung.health.heart_rate.max,com.samsung.health.heart_rate.time_offset,\n'
          'hr-ns-1,2026-12-18 10:00:00.000,2026-12-18 10:05:00.000,79,72,88,UTC-0300,\n'
          'hr-ns-2,2026-12-18 11:00:00.000,2026-12-18 11:05:00.000,,60,80,UTC-0300,\n';

      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.health.heart_rate.20261218.csv',
      );
      expect(records, hasLength(2));
      expect(records[0].value, 79);
      expect(records[0].id, 'she_hr_hr-ns-1');
      expect(records[0].metadata['time_offset_minutes'], -180);
      expect(records[1].value, 70);
      expect(records[1].metadata['estimated_from_min_max'], isTrue);
    });

    test('HeartRateBinningJsonParser and ImportSamsungExportUseCase read binning_data.json from ZIP', () async {
      const jsonParser = HeartRateBinningJsonParser();
      final binningJson = jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'start_time': 1766052000000,
          'end_time': 1766052060000,
          'heart_rate': 74,
          'heart_rate_min': 68,
          'heart_rate_max': 80,
        },
        <String, Object?>{
          'start_time': 1766052120000,
          'end_time': 1766052180000,
          'heart_rate': 0,
          'heart_rate_min': 62,
          'heart_rate_max': 70,
        },
        <String, Object?>{
          'start_time': 1766052240000,
          'end_time': 1766052300000,
          'heart_rate': 0,
        },
      ]);

      const jsonPath =
          'jsons/com.samsung.shealth.tracker.heart_rate/a/hr-1.binning_data.json';
      expect(jsonParser.canParse(jsonPath), isTrue);

      final parsed = jsonParser.parse(binningJson, fileName: jsonPath);
      expect(parsed, hasLength(2));
      expect(parsed[0].value, 74);
      expect(parsed[0].metadata['heart_rate_kind'], 'continuous_bin');
      expect(parsed[1].value, 66);
      expect(parsed[1].metadata['estimated_from_min_max'], isTrue);

      final archive = Archive()
        ..addFile(ArchiveFile.string(jsonPath, binningJson))
        ..addFile(
          ArchiveFile.string(
            'jsons/com.samsung.shealth.tracker.heart_rate/a/other.json',
            '{}',
          ),
        );
      final zipBytes = Uint8List.fromList(ZipEncoder().encodeBytes(archive));

      final store = InMemoryImportedRecordStore();
      final useCase = ImportSamsungExportUseCase(
        archiveReader: const SamsungExportFileReader(),
        tableReader: tableReader,
        parsers: const <SamsungCsvMetricParser>[HeartRateCsvParser()],
        deduplicator: const HealthRecordDeduplicator(),
        bundleBuilder: ReportBundleBuilder(
          serializers: const <ReportSerializer>[JsonReportSerializer()],
          summaryCalculator: const HealthSummaryCalculator(),
        ),
        importedRecordStore: store,
      );

      final result = await useCase.execute(<ExportInputFile>[
        ExportInputFile(name: 'samsung_export.zip', bytes: zipBytes),
      ]);
      expect(result.parsedFiles, <String>[jsonPath]);
      expect(result.bundle.records, hasLength(2));
      expect(result.bundle.summary.heartRateSampleCount, 2);
    });

    test('BodyMetricsCsvParser parses weight, height, body_composition, and user_profile rows', () {
      final fixedNow = DateTime.utc(2026, 12, 18, 12, 0);
      final parser = BodyMetricsCsvParser(fallbackClock: () => fixedNow);
      expect(parser.canParse('com.samsung.health.weight.20261218.csv'), isTrue);
      expect(parser.canParse('com.samsung.health.height.20261218.csv'), isTrue);
      expect(
        parser.canParse('com.samsung.health.user_profile.20261218.csv'),
        isTrue,
      );
      expect(
        parser.canParse('com.samsung.health.body_composition.20261218.csv'),
        isTrue,
      );

      const weightCsv =
          'com.samsung.health.weight,1,3\n'
          'datauuid,start_time,weight,height,body_fat,\n'
          'w-1,2026-12-10 08:00:00.000,76.4,178,18.2,\n';
      final weightRecords = parser.parse(
        tableReader.readRows(weightCsv),
        fileName: 'com.samsung.health.weight.20261218.csv',
      );
      expect(weightRecords, hasLength(3));
      expect(
        weightRecords
            .firstWhere((r) => r.metricType == HealthMetricType.weight)
            .value,
        76.4,
      );
      expect(
        weightRecords
            .firstWhere((r) => r.metricType == HealthMetricType.height)
            .value,
        closeTo(1.78, 0.001),
      );
      expect(
        weightRecords
            .firstWhere((r) => r.metricType == HealthMetricType.bodyFat)
            .value,
        18.2,
      );

      const profileCsv =
          'com.samsung.health.user_profile,1,3\n'
          'key,float_value,text_value,\n'
          'height,180,,\n'
          'weight,,74.8,\n'
          'nickname,,Joao,\n';
      final profileRecords = parser.parse(
        tableReader.readRows(profileCsv),
        fileName: 'com.samsung.health.user_profile.20261218.csv',
      );
      expect(profileRecords, hasLength(2));
      expect(
        profileRecords
            .firstWhere((r) => r.metricType == HealthMetricType.height)
            .value,
        closeTo(1.80, 0.001),
      );
      expect(
        profileRecords
            .firstWhere((r) => r.metricType == HealthMetricType.weight)
            .value,
        74.8,
      );
    });

    test('StressCsvParser handles extra stream names, min/max fallback, and invalid scores', () {
      const parser = StressCsvParser();
      expect(
        parser.canParse('com.samsung.shealth.stress.histogram.20261218.csv'),
        isTrue,
      );
      expect(parser.canParse('com.samsung.health.stress.20261218.csv'), isTrue);

      const csv =
          'com.samsung.shealth.stress,1,3\n'
          'datauuid,start_time,end_time,score,min,max,\n'
          'st-1,2026-12-18 10:00:00.000,2026-12-18 10:05:00.000,0,20,60,\n'
          'st-2,2026-12-18 11:00:00.000,2026-12-18 11:05:00.000,,40,,\n'
          'st-bad,2026-12-18 12:00:00.000,2026-12-18 12:05:00.000,150,,,\n';
      final records = parser.parse(
        tableReader.readRows(csv),
        fileName: 'com.samsung.health.stress.20261218.csv',
      );
      expect(records, hasLength(2));
      expect(records[0].value, 40);
      expect(records[0].metadata['estimated_from_min_max'], isTrue);
      expect(records[1].value, 40);
    });

    test('StressBinningJsonParser and ImportSamsungExportUseCase parse stress binning JSON', () async {
      const parser = StressBinningJsonParser();
      const jsonPath =
          'jsons/com.samsung.shealth.stress/a/st-1.binning_data.json';
      final raw = jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'start_time': 1766052000000,
          'end_time': 1766052060000,
          'score': 55,
          'min': 40,
          'max': 70,
        },
        <String, Object?>{
          'start_time': 1766052120000,
          'end_time': 1766052180000,
          'score': 0,
          'min': 24,
          'max': 46,
        },
        <String, Object?>{
          'start_time': 1766052240000,
          'end_time': 1766052300000,
          'heart_rate': 72,
        },
      ]);

      expect(parser.canParse(jsonPath), isTrue);
      expect(
        parser.canParse(
          'jsons/custom/hr.json',
          content: jsonEncode(<Map<String, Object?>>[
            <String, Object?>{'heart_rate': 72, 'score': 50},
          ]),
        ),
        isFalse,
      );

      final parsed = parser.parse(raw, fileName: jsonPath);
      expect(parsed, hasLength(2));
      expect(parsed[0].value, 55);
      expect(parsed[0].metadata['stress_kind'], 'continuous_bin');
      expect(parsed[1].value, 35);
      expect(parsed[1].metadata['estimated_from_min_max'], isTrue);

      final archive = Archive()..addFile(ArchiveFile.string(jsonPath, raw));
      final zipBytes = Uint8List.fromList(ZipEncoder().encodeBytes(archive));
      final store = InMemoryImportedRecordStore();
      final useCase = ImportSamsungExportUseCase(
        archiveReader: const SamsungExportFileReader(),
        tableReader: tableReader,
        parsers: const <SamsungCsvMetricParser>[StressCsvParser()],
        deduplicator: const HealthRecordDeduplicator(),
        bundleBuilder: ReportBundleBuilder(
          serializers: const <ReportSerializer>[JsonReportSerializer()],
          summaryCalculator: const HealthSummaryCalculator(),
        ),
        importedRecordStore: store,
      );

      final result = await useCase.execute(<ExportInputFile>[
        ExportInputFile(name: 'samsung_stress.zip', bytes: zipBytes),
      ]);
      expect(result.parsedFiles, <String>[jsonPath]);
      expect(result.bundle.summary.stressSampleCount, 2);
      expect(result.bundle.summary.averageStressScore, closeTo(45, 0.01));
    });

    test('SamsungExportDataSource includes latest profile metrics outside lookback window', () async {
      final now = DateTime.utc(2026, 12, 18, 12, 0);
      final store = InMemoryImportedRecordStore()
        ..replaceAll(<HealthRecord>[
          HealthRecord(
            id: 'old-w',
            metricType: HealthMetricType.weight,
            value: 79,
            unit: 'kg',
            startTime: now.subtract(const Duration(days: 120)),
            endTime: now.subtract(const Duration(days: 120)),
            source: HealthDataSourceType.samsungExport,
          ),
          HealthRecord(
            id: 'latest-w',
            metricType: HealthMetricType.weight,
            value: 74.5,
            unit: 'kg',
            startTime: now.subtract(const Duration(days: 45)),
            endTime: now.subtract(const Duration(days: 45)),
            source: HealthDataSourceType.samsungExport,
          ),
          HealthRecord(
            id: 'old-stress',
            metricType: HealthMetricType.stress,
            value: 50,
            unit: 'score',
            startTime: now.subtract(const Duration(days: 45)),
            endTime: now.subtract(const Duration(days: 45)),
            source: HealthDataSourceType.samsungExport,
          ),
        ]);

      final source = SamsungExportDataSource(store: store);
      final results = await source.readRecords(
        startTime: now.subtract(const Duration(days: 7)),
        endTime: now,
        metrics: const <HealthMetricType>{
          HealthMetricType.weight,
          HealthMetricType.stress,
        },
      );
      expect(results, hasLength(1));
      expect(results.first.id, 'latest-w');
    });
  });
}
