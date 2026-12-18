import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_row_helper.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';

class StressCsvParser implements SamsungCsvMetricParser {
  const StressCsvParser({
    this._matcher = const SamsungStreamMatcher(),
    this._rowHelper = const SamsungRowHelper(),
  });

  final SamsungStreamMatcher _matcher;
  final SamsungRowHelper _rowHelper;

  @override
  String get streamName => 'com.samsung.shealth.stress';

  @override
  bool canParse(String fileName) => _matcher.matches(fileName, <String>[
    streamName,
    'com.samsung.shealth.tracker.stress',
    'com.samsung.health.stress',
    'com.samsung.shealth.stress.histogram',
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

      final minVal = _rowHelper.parseDouble(row, const <String>[
        'min',
        'stress_min',
      ]);
      final maxVal = _rowHelper.parseDouble(row, const <String>[
        'max',
        'stress_max',
      ]);
      var score = _rowHelper.parseDouble(row, const <String>[
        'score',
        'stress_score',
        'stress',
        'level',
      ]);
      var estimatedFromMinMax = false;
      if (score == null || score <= 0) {
        final hasMin = minVal != null && minVal > 0;
        final hasMax = maxVal != null && maxVal > 0;
        if (hasMin && hasMax) {
          score = (minVal + maxVal) / 2.0;
          estimatedFromMinMax = true;
        } else if (hasMax) {
          score = maxVal;
          estimatedFromMinMax = true;
        } else if (hasMin) {
          score = minVal;
          estimatedFromMinMax = true;
        }
      }
      if (score == null || !score.isFinite || score <= 0 || score > 100) {
        continue;
      }

      final metadata = _rowHelper.buildCommonMetadata(row, fileName);
      if (minVal != null && minVal > 0) {
        metadata['min_score'] = minVal;
      }
      if (maxVal != null && maxVal > 0) {
        metadata['max_score'] = maxVal;
      }
      if (estimatedFromMinMax) {
        metadata['estimated_from_min_max'] = true;
      }

      records.add(
        HealthRecord(
          id: _rowHelper.buildRecordId(row, 'she_stress', i, window.$1),
          metricType: HealthMetricType.stress,
          value: score,
          unit: HealthMetricType.stress.defaultUnit,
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
