import 'dart:typed_data';

import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';

class SerializedReport {
  const SerializedReport({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;
}

abstract interface class ReportSerializer {
  String get formatId;

  SerializedReport serialize(HealthReportBundle bundle);
}
