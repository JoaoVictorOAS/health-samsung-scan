import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';

class ReportBundleBuilder {
  ReportBundleBuilder({
    required List<ReportSerializer> serializers,
    required this._summaryCalculator,
  }) : _serializers = List<ReportSerializer>.unmodifiable(serializers);

  final List<ReportSerializer> _serializers;
  final HealthSummaryCalculator _summaryCalculator;

  HealthReportBundle buildBundle({
    required List<HealthRecord> records,
    required DateTime periodStart,
    required DateTime periodEnd,
    DateTime? generatedAt,
    List<String> warnings = const <String>[],
  }) {
    final sources = <HealthDataSourceType>{
      for (final record in records) record.source,
    };
    final summary = _summaryCalculator.calculate(records);
    return HealthReportBundle(
      generatedAt: (generatedAt ?? DateTime.now()).toUtc(),
      periodStart: periodStart.toUtc(),
      periodEnd: periodEnd.toUtc(),
      sources: sources,
      records: records,
      summary: summary,
      warnings: warnings,
    );
  }

  List<SerializedReport> serializeBundle(
    HealthReportBundle bundle,
    SyncConfiguration config,
  ) {
    final enabledFormats = <String>{
      if (config.exportJson) 'json',
      if (config.exportCsv) 'csv',
    };
    if (enabledFormats.isEmpty) {
      return const <SerializedReport>[];
    }

    final reports = <SerializedReport>[];
    for (final serializer in _serializers) {
      if (enabledFormats.contains(serializer.formatId)) {
        reports.add(serializer.serialize(bundle));
      }
    }
    return reports;
  }
}
