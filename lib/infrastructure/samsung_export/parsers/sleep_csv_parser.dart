import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_row_helper.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';

class SleepCsvParser implements SamsungCsvMetricParser {
  const SleepCsvParser({
    this._matcher = const SamsungStreamMatcher(),
    this._rowHelper = const SamsungRowHelper(),
  });

  final SamsungStreamMatcher _matcher;
  final SamsungRowHelper _rowHelper;

  @override
  String get streamName => 'com.samsung.shealth.sleep';

  @override
  bool canParse(String fileName) => _matcher.matches(fileName, <String>[
    streamName,
    'com.samsung.health.sleep',
  ]);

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
      final efficiency = _rowHelper.parseDouble(row, const <String>[
        'efficiency',
      ]);
      final sleepScore = _rowHelper.parseDouble(row, const <String>[
        'sleep_score',
      ]);
      if (efficiency != null) {
        metadata['efficiency'] = efficiency;
      }
      if (sleepScore != null) {
        metadata['sleep_score'] = sleepScore;
      }

      records.add(
        HealthRecord(
          id: _rowHelper.buildRecordId(row, 'she_sleep', i, window.$1),
          metricType: HealthMetricType.sleepStage,
          value: durationMinutes,
          unit: HealthMetricType.sleepStage.defaultUnit,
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
    final explicitMinutes = _rowHelper.parseDouble(row, const <String>[
      'sleep_duration',
    ]);
    if (explicitMinutes != null && explicitMinutes > 0) {
      return explicitMinutes;
    }
    final diffSeconds = window.$2.difference(window.$1).inSeconds;
    if (diffSeconds <= 0) {
      return null;
    }
    return diffSeconds / 60.0;
  }
}
