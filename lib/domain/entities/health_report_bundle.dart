import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_summary.dart';

class HealthReportBundle {
  HealthReportBundle({
    required DateTime generatedAt,
    required DateTime periodStart,
    required DateTime periodEnd,
    required Set<HealthDataSourceType> sources,
    required List<HealthRecord> records,
    required this.summary,
    List<String> warnings = const <String>[],
  }) : generatedAt = generatedAt.toUtc(),
       periodStart = periodStart.toUtc(),
       periodEnd = periodEnd.toUtc(),
       sources = Set<HealthDataSourceType>.unmodifiable(sources),
       records = List<HealthRecord>.unmodifiable(records),
       warnings = List<String>.unmodifiable(warnings);

  final DateTime generatedAt;
  final DateTime periodStart;
  final DateTime periodEnd;
  final Set<HealthDataSourceType> sources;
  final List<HealthRecord> records;
  final HealthSummary summary;
  final List<String> warnings;

  bool get isEmpty => records.isEmpty;
}
