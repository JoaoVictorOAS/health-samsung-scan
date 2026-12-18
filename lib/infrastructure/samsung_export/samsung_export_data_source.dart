import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/imported_health_record_store.dart';

class SamsungExportDataSource implements HealthDataSource {
  SamsungExportDataSource({required this._store});

  static const Set<HealthMetricType> _profileMetrics = <HealthMetricType>{
    HealthMetricType.weight,
    HealthMetricType.height,
    HealthMetricType.bodyFat,
  };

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

    final filtered = <HealthRecord>[];
    final foundProfileMetrics = <HealthMetricType>{};

    for (final record in _store.records) {
      if (!metrics.contains(record.metricType)) {
        continue;
      }
      final notBeforeStart = !record.endTime.isBefore(startUtc);
      final notAfterEnd = !record.startTime.isAfter(endUtc);
      if (notBeforeStart && notAfterEnd) {
        filtered.add(record);
        if (_profileMetrics.contains(record.metricType)) {
          foundProfileMetrics.add(record.metricType);
        }
      }
    }

    for (final profileMetric in _profileMetrics) {
      if (!metrics.contains(profileMetric) ||
          foundProfileMetrics.contains(profileMetric)) {
        continue;
      }
      final latest = _findLatestBefore(profileMetric, endUtc);
      if (latest != null) {
        filtered.add(latest);
      }
    }

    return filtered;
  }

  HealthRecord? _findLatestBefore(HealthMetricType metric, DateTime endUtc) {
    HealthRecord? latest;
    for (final record in _store.records) {
      if (record.metricType != metric || record.startTime.isAfter(endUtc)) {
        continue;
      }
      if (latest == null) {
        latest = record;
        continue;
      }
      final endCmp = record.endTime.compareTo(latest.endTime);
      if (endCmp > 0 ||
          (endCmp == 0 && record.startTime.isAfter(latest.startTime))) {
        latest = record;
      }
    }
    return latest;
  }
}
