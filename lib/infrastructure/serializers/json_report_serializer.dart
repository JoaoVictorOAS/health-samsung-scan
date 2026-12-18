import 'dart:convert';
import 'dart:typed_data';

import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:intl/intl.dart';

class JsonReportSerializer implements ReportSerializer {
  const JsonReportSerializer();

  @override
  String get formatId => 'json';

  @override
  SerializedReport serialize(HealthReportBundle bundle) {
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(bundle.generatedAt);
    final payload = <String, Object?>{
      'schema_version': '1.0.0',
      'generated_at_utc': bundle.generatedAt.toIso8601String(),
      'period_start_utc': bundle.periodStart.toIso8601String(),
      'period_end_utc': bundle.periodEnd.toIso8601String(),
      'sources': bundle.sources.map((s) => s.key).toList(),
      'summary': bundle.summary.toJson(),
      'records': bundle.records.map((r) => r.toJson()).toList(),
    };

    const encoder = JsonEncoder.withIndent('  ');
    final encoded = utf8.encode(encoder.convert(payload));
    return SerializedReport(
      fileName: 'samsung_health_report_$stamp.json',
      mimeType: 'application/json',
      bytes: Uint8List.fromList(encoded),
    );
  }
}
