import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/exercise_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/heart_rate_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/pedometer_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/sleep_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/spo2_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';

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
  });
}
