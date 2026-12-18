import 'dart:convert';
import 'dart:typed_data';

import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:intl/intl.dart';

class CsvReportSerializer implements ReportSerializer {
  const CsvReportSerializer();

  @override
  String get formatId => 'csv';

  @override
  SerializedReport serialize(HealthReportBundle bundle) {
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(bundle.generatedAt);
    final buffer = StringBuffer()
      ..writeln(
        'id,metric,value,unit,start_time_utc,end_time_utc,source,device,metadata_json',
      );

    for (final record in bundle.records) {
      final metadataJson = record.metadata.isEmpty
          ? ''
          : jsonEncode(record.metadata);
      final cells = <String>[
        _escapeCell(record.id, sanitizeFormula: true),
        _escapeCell(record.metricType.key),
        record.value.toString(),
        _escapeCell(record.unit),
        record.startTime.toIso8601String(),
        record.endTime.toIso8601String(),
        _escapeCell(record.source.key),
        _escapeCell(record.deviceName ?? '', sanitizeFormula: true),
        _escapeCell(metadataJson, sanitizeFormula: true),
      ];
      buffer.writeln(cells.join(','));
    }

    final bytes = utf8.encode(buffer.toString());
    return SerializedReport(
      fileName: 'samsung_health_report_$stamp.csv',
      mimeType: 'text/csv',
      bytes: Uint8List.fromList(bytes),
    );
  }

  String _escapeCell(String raw, {bool sanitizeFormula = false}) {
    var value = raw;
    if (sanitizeFormula && _startsWithFormulaChar(value)) {
      value = "'$value";
    }
    final needsQuoting =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuoting) {
      return value;
    }
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  bool _startsWithFormulaChar(String value) {
    if (value.isEmpty) {
      return false;
    }
    final first = value[0];
    return first == '=' ||
        first == '+' ||
        first == '-' ||
        first == '@' ||
        first == '\t' ||
        first == '\r';
  }
}
