import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/ports/custom_dashboard_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsCustomDashboardStore implements CustomDashboardStore {
  static const String storageKey = 'health_samsung_scan.custom_dashboards.v1';

  @override
  Future<List<CustomDashboardTab>> loadDashboards() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <CustomDashboardTab>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        return const <CustomDashboardTab>[];
      }
      final dashboards = <CustomDashboardTab>[];
      for (final item in decoded) {
        if (item is Map<Object?, Object?>) {
          final normalized = <String, Object?>{};
          for (final entry in item.entries) {
            if (entry.key is String) {
              normalized[entry.key as String] = entry.value;
            }
          }
          final tab = CustomDashboardTab.fromJson(normalized);
          if (tab != null) {
            dashboards.add(tab);
          }
        }
      }
      dashboards.sort((a, b) => a.order.compareTo(b.order));
      return dashboards;
    } on FormatException {
      return const <CustomDashboardTab>[];
    }
  }

  @override
  Future<void> saveDashboards(List<CustomDashboardTab> dashboards) async {
    final prefs = await SharedPreferences.getInstance();
    final serialized = jsonEncode(
      dashboards.map((tab) => tab.toJson()).toList(),
    );
    await prefs.setString(storageKey, serialized);
  }
}
