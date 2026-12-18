import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/imported_health_record_store.dart';

class SamsungExportDataSource implements HealthDataSource {
  SamsungExportDataSource({required this._store});

  final ImportedHealthRecordStore _store;

  @override
  HealthDataSourceType get sourceType => HealthDataSourceType.samsungExport;

  @override
  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    final startUtc = startTime.toUtc();
    final endUtc = endTime.toUtc();

    final filtered = _store.records.where((record) {
      if (!metrics.contains(record.metricType)) {
        return false;
      }
      final notBeforeStart = !record.endTime.isBefore(startUtc);
      final notAfterEnd = !record.startTime.isAfter(endUtc);
      return notBeforeStart && notAfterEnd;
    }).toList();

    return filtered;
  }
}
