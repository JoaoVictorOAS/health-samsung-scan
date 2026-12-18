import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';

abstract interface class HealthDataSource {
  HealthDataSourceType get sourceType;

  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  });
}
