import 'package:health_samsung_scan/domain/entities/chart_spec.dart';

abstract interface class CustomDashboardStore {
  Future<List<CustomDashboardTab>> loadDashboards();

  Future<void> saveDashboards(List<CustomDashboardTab> dashboards);
}
