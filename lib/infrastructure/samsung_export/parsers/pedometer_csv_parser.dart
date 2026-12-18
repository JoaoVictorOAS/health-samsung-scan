import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_row_helper.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';

class PedometerCsvParser implements SamsungCsvMetricParser {
  const PedometerCsvParser({
    this._matcher = const SamsungStreamMatcher(),
    this._rowHelper = const SamsungRowHelper(),
  });

  final SamsungStreamMatcher _matcher;
  final SamsungRowHelper _rowHelper;

  @override
  String get streamName => 'com.samsung.shealth.tracker.pedometer_day_summary';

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
      final window = _rowHelper.parseTimeWindow(
        row,
        startKeys: const <String>['day_time', 'create_time', 'start_time'],
        endKeys: const <String>['update_time', 'day_time', 'end_time'],
      );
      if (window == null) {
        continue;
      }

      final metadata = _rowHelper.buildCommonMetadata(row, fileName);
      final device = _rowHelper.firstNonEmpty(row, const <String>[
        'deviceuuid',
        'source_info',
      ]);

      _addIfPositive(
        records: records,
        row: row,
        index: i,
        window: window,
        metric: HealthMetricType.steps,
        value: _rowHelper.parseDouble(row, const <String>[
          'step_count',
          'count',
        ]),
        prefix: 'she_steps',
        device: device,
        metadata: metadata,
      );
      _addIfPositive(
        records: records,
        row: row,
        index: i,
        window: window,
        metric: HealthMetricType.calories,
        value: _rowHelper.parseDouble(row, const <String>['calorie']),
        prefix: 'she_cal',
        device: device,
        metadata: metadata,
      );
      _addIfPositive(
        records: records,
        row: row,
        index: i,
        window: window,
        metric: HealthMetricType.distance,
        value: _rowHelper.parseDouble(row, const <String>['distance']),
        prefix: 'she_dist',
        device: device,
        metadata: metadata,
      );
    }
    return records;
  }

  void _addIfPositive({
    required List<HealthRecord> records,
    required Map<String, String> row,
    required int index,
    required (DateTime, DateTime) window,
    required HealthMetricType metric,
    required double? value,
    required String prefix,
    required String? device,
    required Map<String, Object?> metadata,
  }) {
    if (value == null || value <= 0) {
      return;
    }
    records.add(
      HealthRecord(
        id: _rowHelper.buildRecordId(row, prefix, index, window.$1),
        metricType: metric,
        value: value,
        unit: metric.defaultUnit,
        startTime: window.$1,
        endTime: window.$2,
        source: HealthDataSourceType.samsungExport,
        deviceName: device,
        metadata: metadata,
      ),
    );
  }
}
