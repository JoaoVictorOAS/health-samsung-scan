import 'dart:convert';

import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';

class HeartRateBinningJsonParser {
  const HeartRateBinningJsonParser({
    this._timestampParser = const SamsungTimestampParser(),
  });

  final SamsungTimestampParser _timestampParser;

  bool canParse(String fileName, {String? content}) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.binning_data.json') && lower.contains('heart_rate')) {
      return true;
    }
    if (content == null || !lower.endsWith('.json')) {
      return false;
    }
    final items = _decodeList(content);
    if (items == null || items.isEmpty) {
      return false;
    }
    return items.any(_looksLikeHeartRateEntry);
  }

  List<HealthRecord> parse(String rawJson, {required String fileName}) {
    final items = _decodeList(rawJson);
    if (items == null || items.isEmpty) {
      return const <HealthRecord>[];
    }

    final records = <HealthRecord>[];
    for (var i = 0; i < items.length; i++) {
      final rawEntry = items[i];
      if (rawEntry is! Map<Object?, Object?>) {
        continue;
      }

      final start = _parseTimestamp(rawEntry['start_time']);
      if (start == null) {
        continue;
      }
      final parsedEnd = _parseTimestamp(rawEntry['end_time']) ?? start;
      final end = parsedEnd.isBefore(start) ? start : parsedEnd;

      final minVal = _parseDouble(
        rawEntry['heart_rate_min'] ?? rawEntry['min'],
      );
      final maxVal = _parseDouble(
        rawEntry['heart_rate_max'] ?? rawEntry['max'],
      );
      var bpm = _parseDouble(rawEntry['heart_rate']);
      var estimatedFromMinMax = false;
      if ((bpm == null || bpm <= 0) &&
          minVal != null &&
          minVal > 0 &&
          maxVal != null &&
          maxVal > 0) {
        bpm = (minVal + maxVal) / 2.0;
        estimatedFromMinMax = true;
      }
      if (bpm == null || bpm <= 0) {
        continue;
      }

      final metadata = <String, Object?>{
        'export_file': fileName,
        'heart_rate_kind': 'continuous_bin',
        if (minVal != null && minVal > 0) 'min_bpm': minVal,
        if (maxVal != null && maxVal > 0) 'max_bpm': maxVal,
        if (estimatedFromMinMax) 'estimated_from_min_max': true,
      };

      records.add(
        HealthRecord(
          id: 'she_hr_bin_${start.millisecondsSinceEpoch}_$i',
          metricType: HealthMetricType.heartRate,
          value: bpm,
          unit: HealthMetricType.heartRate.defaultUnit,
          startTime: start,
          endTime: end,
          source: HealthDataSourceType.samsungExport,
          metadata: metadata,
        ),
      );
    }
    return records;
  }

  List<Object?>? _decodeList(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is List<Object?>) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _looksLikeHeartRateEntry(Object? item) {
    if (item is! Map<Object?, Object?>) {
      return false;
    }
    return item.containsKey('heart_rate') ||
        item.containsKey('heart_rate_min') ||
        item.containsKey('heart_rate_max');
  }

  DateTime? _parseTimestamp(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is int) {
      return raw > 0
          ? DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true)
          : null;
    }
    return _timestampParser.parseUtc(raw.toString());
  }

  double? _parseDouble(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is num) {
      final value = raw.toDouble();
      return value.isFinite ? value : null;
    }
    final parsed = double.tryParse(raw.toString().trim().replaceAll(',', '.'));
    return parsed != null && parsed.isFinite ? parsed : null;
  }
}
