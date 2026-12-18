import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';

enum HealthConnectAvailability { available, updateRequired, unavailable }

abstract interface class HealthPermissionGateway {
  Future<HealthConnectAvailability> checkAvailability();

  Future<Set<HealthMetricType>> getGrantedReadMetrics(
    Set<HealthMetricType> metrics,
  );

  Future<bool> hasReadPermissions(Set<HealthMetricType> metrics);

  Future<bool> requestReadPermissions(Set<HealthMetricType> metrics);

  Future<bool> requestBackgroundAndHistoryPermissions();

  Future<void> openInstallHealthConnect();
}
