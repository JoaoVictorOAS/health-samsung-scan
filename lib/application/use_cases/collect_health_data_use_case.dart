import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';

class CollectHealthDataUseCase {
  CollectHealthDataUseCase({
    required List<HealthDataSource> sources,
    required this._deduplicator,
    required this._bundleBuilder,
  }) : _sources = List<HealthDataSource>.unmodifiable(sources);

  final List<HealthDataSource> _sources;
  final HealthRecordDeduplicator _deduplicator;
  final ReportBundleBuilder _bundleBuilder;

  Future<HealthReportBundle> execute({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    final normalizedStart = startTime.toUtc();
    final normalizedEnd = endTime.toUtc();
    final collected = <HealthRecord>[];
    final warnings = <String>[];

    for (final source in _sources) {
      try {
        final records = await source.readRecords(
          startTime: normalizedStart,
          endTime: normalizedEnd,
          metrics: metrics,
        );
        collected.addAll(records);
      } on AppException catch (error) {
        warnings.add('${source.sourceType.displayLabel}: ${error.message}');
      }
    }

    final deduplicated = _deduplicator.deduplicate(collected);
    return _bundleBuilder.buildBundle(
      records: deduplicated,
      periodStart: normalizedStart,
      periodEnd: normalizedEnd,
      warnings: warnings,
    );
  }
}
