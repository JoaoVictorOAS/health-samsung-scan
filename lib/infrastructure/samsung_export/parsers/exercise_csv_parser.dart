import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_row_helper.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';

class ExerciseCsvParser implements SamsungCsvMetricParser {
  const ExerciseCsvParser({
    this._matcher = const SamsungStreamMatcher(),
    this._rowHelper = const SamsungRowHelper(),
  });

  final SamsungStreamMatcher _matcher;
  final SamsungRowHelper _rowHelper;

  @override
  String get streamName => 'com.samsung.shealth.exercise';

  @override
  bool canParse(String fileName) =>
      _matcher.matches(fileName, <String>[streamName]);

  @override
  List<HealthRecord> parse(
    List<Map<String, String>> rows, {
    required String fileName,
  }) {
    final records = <HealthRecord>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final window = _rowHelper.parseTimeWindow(row);
      if (window == null) {
        continue;
      }

      final durationMinutes = _resolveDurationMinutes(row, window);
      if (durationMinutes == null || durationMinutes <= 0) {
        continue;
      }

      final metadata = _rowHelper.buildCommonMetadata(row, fileName);
      final exerciseType = _rowHelper.firstNonEmpty(row, const <String>[
        'exercise_type',
      ]);
      final calorie = _rowHelper.parseDouble(row, const <String>['calorie']);
      final distance = _rowHelper.parseDouble(row, const <String>['distance']);
      if (exerciseType != null) {
        metadata['exercise_type_code'] = exerciseType;
      }
      if (calorie != null) {
        metadata['calories_kcal'] = calorie;
      }
      if (distance != null) {
        metadata['distance_meters'] = distance;
      }

      records.add(
        HealthRecord(
          id: _rowHelper.buildRecordId(row, 'she_ex', i, window.$1),
          metricType: HealthMetricType.exercise,
          value: durationMinutes,
          unit: HealthMetricType.exercise.defaultUnit,
          startTime: window.$1,
          endTime: window.$2,
          source: HealthDataSourceType.samsungExport,
          deviceName: _rowHelper.firstNonEmpty(row, const <String>[
            'deviceuuid',
            'pkg_name',
          ]),
          metadata: metadata,
        ),
      );
    }
    return records;
  }

  double? _resolveDurationMinutes(
    Map<String, String> row,
    (DateTime, DateTime) window,
  ) {
    final durationMs = _rowHelper.parseDouble(row, const <String>['duration']);
    if (durationMs != null && durationMs > 0) {
      return durationMs / 60000.0;
    }
    final diffSeconds = window.$2.difference(window.$1).inSeconds;
    if (diffSeconds <= 0) {
      return null;
    }
    return diffSeconds / 60.0;
  }
}
