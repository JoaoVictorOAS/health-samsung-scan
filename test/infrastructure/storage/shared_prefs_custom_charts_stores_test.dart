import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_ai_chart_settings_store.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_custom_dashboard_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'SharedPrefsCustomDashboardStore saves, loads, and handles corrupt data',
    () async {
      final store = SharedPrefsCustomDashboardStore();
      expect(await store.loadDashboards(), isEmpty);

      final tabs = <CustomDashboardTab>[
        CustomDashboardTab(
          id: 't1',
          name: 'Principal',
          isDefault: true,
          order: 0,
          widgets: const <ChartWidgetSpec>[
            ChartWidgetSpec(
              id: 'w1',
              title: 'Passos',
              chartType: ChartVisualType.bar,
              metricKey: 'steps',
              timeRange: ChartTimeRange.last7Days,
              aggregation: ChartAggregation.sum,
              granularity: ChartGranularity.daily,
            ),
          ],
        ),
      ];
      await store.saveDashboards(tabs);
      final loaded = await store.loadDashboards();
      expect(loaded, tabs);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        SharedPrefsCustomDashboardStore.storageKey,
        '{corrupted',
      );
      expect(await store.loadDashboards(), isEmpty);
    },
  );

  test('SharedPrefsAiChartSettingsStore persists, clears key, and supports fallback', () async {
    const store = SharedPrefsAiChartSettingsStore(
      fallbackApiKey: 'env-fallback',
    );
    final initial = await store.load();
    expect(initial.apiKey, 'env-fallback');

    await store.save(
      const AiChartSettings(
        apiKey: 'local-user-key',
        preferredModel: 'gemini-3.6-flash',
      ),
    );
    final saved = await store.load();
    expect(saved.apiKey, 'local-user-key');
    expect(saved.preferredModel, 'gemini-3.6-flash');

    await store.clearApiKey();
    final afterClear = await store.load();
    expect(afterClear.apiKey, 'env-fallback');
  });
}
