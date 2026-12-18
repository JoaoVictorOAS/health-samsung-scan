import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';

class SamsungRowHelper {
  const SamsungRowHelper({
    this._timestampParser = const SamsungTimestampParser(),
  });

  final SamsungTimestampParser _timestampParser;

  double? parseDouble(Map<String, String> row, List<String> candidateKeys) {
    for (final key in candidateKeys) {
      final raw = row[key]?.trim();
      if (raw == null || raw.isEmpty) {
        continue;
      }
      final parsed = double.tryParse(raw.replaceAll(',', '.'));
      if (parsed != null && parsed.isFinite) {
        return parsed;
      }
    }
    return null;
  }

  String? firstNonEmpty(Map<String, String> row, List<String> candidateKeys) {
    for (final key in candidateKeys) {
      final raw = row[key]?.trim();
      if (raw != null && raw.isNotEmpty) {
        return raw;
      }
    }
    return null;
  }

  (DateTime, DateTime)? parseTimeWindow(
    Map<String, String> row, {
    List<String> startKeys = const <String>[
      'start_time',
      'day_time',
      'create_time',
      'update_time',
    ],
    List<String> endKeys = const <String>[
      'end_time',
      'update_time',
      'start_time',
      'day_time',
      'create_time',
    ],
  }) {
    final start = _firstTimestamp(row, startKeys);
    if (start == null) {
      return null;
    }
    final end = _firstTimestamp(row, endKeys) ?? start;
    if (end.isBefore(start)) {
      return (start, start);
    }
    return (start, end);
  }

  String buildRecordId(
    Map<String, String> row,
    String prefix,
    int rowIndex,
    DateTime startTime,
  ) {
    final uuid = firstNonEmpty(row, const <String>['datauuid', 'uuid']);
    if (uuid != null) {
      return '${prefix}_$uuid';
    }
    return '${prefix}_${startTime.millisecondsSinceEpoch}_$rowIndex';
  }

  Map<String, Object?> buildCommonMetadata(
    Map<String, String> row,
    String fileName,
  ) {
    final metadata = <String, Object?>{'export_file': fileName};
    final offset = row['time_offset']?.trim();
    if (offset != null && offset.isNotEmpty) {
      metadata['time_offset'] = offset;
      final offsetMinutes = _timestampParser.parseTimeOffsetMinutes(offset);
      if (offsetMinutes != null) {
        metadata['time_offset_minutes'] = offsetMinutes;
      }
    }
    return metadata;
  }

  DateTime? _firstTimestamp(Map<String, String> row, List<String> keys) {
    for (final key in keys) {
      final parsed = _timestampParser.parseUtc(row[key]);
      if (parsed != null) {
        return parsed;
      }
    }
    return null;
  }
}
