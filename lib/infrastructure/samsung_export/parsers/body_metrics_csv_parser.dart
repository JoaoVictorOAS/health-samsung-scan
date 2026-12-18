import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_row_helper.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/samsung_stream_matcher.dart';

class BodyMetricsCsvParser implements SamsungCsvMetricParser {
  const BodyMetricsCsvParser({
    this._matcher = const SamsungStreamMatcher(),
    this._rowHelper = const SamsungRowHelper(),
    this._fallbackClock,
  });

  final SamsungStreamMatcher _matcher;
  final SamsungRowHelper _rowHelper;
  final DateTime Function()? _fallbackClock;

  @override
  String get streamName => 'com.samsung.health.weight';

  @override
  bool canParse(String fileName) => _matcher.matches(fileName, const <String>[
    'com.samsung.health.weight',
    'com.samsung.shealth.weight',
    'com.samsung.health.height',
    'com.samsung.shealth.height',
    'com.samsung.health.user_profile',
    'com.samsung.shealth.user_profile',
    'com.samsung.health.body_composition',
    'com.samsung.shealth.body_composition',
  ]);

  @override
  List<HealthRecord> parse(
    List<Map<String, String>> rows, {
    required String fileName,
  }) {
    final lowerName = fileName.toLowerCase();
    final isUserProfile = lowerName.contains('user_profile');
    final records = <HealthRecord>[];

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (isUserProfile) {
        final kvRecord = _parseUserProfileKeyValueRow(row, fileName, i);
        if (kvRecord != null) {
          records.add(kvRecord);
          continue;
        }
      }

      final window = _resolveWindow(row, allowClockFallback: isUserProfile);
      if (window == null) {
        continue;
      }
      final baseMetadata = _rowHelper.buildCommonMetadata(row, fileName);
      final device = _rowHelper.firstNonEmpty(row, const <String>[
        'deviceuuid',
        'pkg_name',
      ]);

      final weightKg = _rowHelper.parseDouble(row, const <String>['weight']);
      if (weightKg != null && weightKg > 0) {
        records.add(
          HealthRecord(
            id: _rowHelper.buildRecordId(row, 'she_weight', i, window.$1),
            metricType: HealthMetricType.weight,
            value: weightKg,
            unit: HealthMetricType.weight.defaultUnit,
            startTime: window.$1,
            endTime: window.$2,
            source: HealthDataSourceType.samsungExport,
            deviceName: device,
            metadata: baseMetadata,
          ),
        );
      }

      final rawHeight = _rowHelper.parseDouble(row, const <String>['height']);
      final normalizedHeight = _normalizeHeightMeters(rawHeight);
      if (normalizedHeight != null) {
        records.add(
          HealthRecord(
            id: _rowHelper.buildRecordId(row, 'she_height', i, window.$1),
            metricType: HealthMetricType.height,
            value: normalizedHeight,
            unit: HealthMetricType.height.defaultUnit,
            startTime: window.$1,
            endTime: window.$2,
            source: HealthDataSourceType.samsungExport,
            deviceName: device,
            metadata: baseMetadata,
          ),
        );
      }

      final bodyFat = _rowHelper.parseDouble(row, const <String>[
        'body_fat',
        'body_fat_percentage',
      ]);
      if (bodyFat != null && bodyFat > 0 && bodyFat <= 100) {
        records.add(
          HealthRecord(
            id: _rowHelper.buildRecordId(row, 'she_body_fat', i, window.$1),
            metricType: HealthMetricType.bodyFat,
            value: bodyFat,
            unit: HealthMetricType.bodyFat.defaultUnit,
            startTime: window.$1,
            endTime: window.$2,
            source: HealthDataSourceType.samsungExport,
            deviceName: device,
            metadata: baseMetadata,
          ),
        );
      }
    }

    return records;
  }

  HealthRecord? _parseUserProfileKeyValueRow(
    Map<String, String> row,
    String fileName,
    int rowIndex,
  ) {
    final rawKey = _rowHelper.firstNonEmpty(row, const <String>[
      'key',
    ])?.toLowerCase();
    if (rawKey != 'height' && rawKey != 'weight') {
      return null;
    }

    final rawValue = _rowHelper.parseDouble(row, const <String>[
      'float_value',
      'data_value',
      'text_value',
      'int_value',
    ]);
    if (rawValue == null) {
      return null;
    }

    final window = _resolveWindow(row, allowClockFallback: true);
    if (window == null) {
      return null;
    }

    final metadata = <String, Object?>{
      ..._rowHelper.buildCommonMetadata(row, fileName),
      'profile_key': rawKey,
    };
    final device = _rowHelper.firstNonEmpty(row, const <String>[
      'deviceuuid',
      'pkg_name',
    ]);

    if (rawKey == 'weight') {
      if (rawValue <= 0) {
        return null;
      }
      return HealthRecord(
        id: _rowHelper.buildRecordId(
          row,
          'she_profile_weight',
          rowIndex,
          window.$1,
        ),
        metricType: HealthMetricType.weight,
        value: rawValue,
        unit: HealthMetricType.weight.defaultUnit,
        startTime: window.$1,
        endTime: window.$2,
        source: HealthDataSourceType.samsungExport,
        deviceName: device,
        metadata: metadata,
      );
    }

    final normalizedHeight = _normalizeHeightMeters(rawValue);
    if (normalizedHeight == null) {
      return null;
    }
    return HealthRecord(
      id: _rowHelper.buildRecordId(
        row,
        'she_profile_height',
        rowIndex,
        window.$1,
      ),
      metricType: HealthMetricType.height,
      value: normalizedHeight,
      unit: HealthMetricType.height.defaultUnit,
      startTime: window.$1,
      endTime: window.$2,
      source: HealthDataSourceType.samsungExport,
      deviceName: device,
      metadata: metadata,
    );
  }

  (DateTime, DateTime)? _resolveWindow(
    Map<String, String> row, {
    required bool allowClockFallback,
  }) {
    final parsed = _rowHelper.parseTimeWindow(row);
    if (parsed != null) {
      return parsed;
    }
    if (!allowClockFallback) {
      return null;
    }
    final now = (_fallbackClock?.call() ?? DateTime.now()).toUtc();
    return (now, now);
  }

  double? _normalizeHeightMeters(double? rawHeight) {
    if (rawHeight == null || !rawHeight.isFinite || rawHeight <= 0) {
      return null;
    }
    final meters = rawHeight > 3.0 ? rawHeight / 100.0 : rawHeight;
    if (meters < 0.3 || meters > 3.0) {
      return null;
    }
    return meters;
  }
}
