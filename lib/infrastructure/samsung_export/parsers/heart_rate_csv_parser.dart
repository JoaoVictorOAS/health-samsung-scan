import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_row_helper.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';

class HeartRateCsvParser implements SamsungCsvMetricParser {
  const HeartRateCsvParser({
    this._matcher = const SamsungStreamMatcher(),
    this._rowHelper = const SamsungRowHelper(),
  });

  final SamsungStreamMatcher _matcher;
  final SamsungRowHelper _rowHelper;

  @override
  String get streamName => 'com.samsung.shealth.tracker.heart_rate';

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
      final bpm = _rowHelper.parseDouble(row, const <String>[
        'heart_rate',
        'bpm',
      ]);
      final window = _rowHelper.parseTimeWindow(row);
      if (bpm == null || bpm <= 0 || window == null) {
        continue;
      }

      final metadata = _rowHelper.buildCommonMetadata(row, fileName);
      final minVal = _rowHelper.parseDouble(row, const <String>['min']);
      final maxVal = _rowHelper.parseDouble(row, const <String>['max']);
      if (minVal != null) {
        metadata['min_bpm'] = minVal;
      }
      if (maxVal != null) {
        metadata['max_bpm'] = maxVal;
      }

      records.add(
        HealthRecord(
          id: _rowHelper.buildRecordId(row, 'she_hr', i, window.$1),
          metricType: HealthMetricType.heartRate,
          value: bpm,
          unit: HealthMetricType.heartRate.defaultUnit,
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
}
