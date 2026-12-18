import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_config_store.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_history_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('SharedPrefsConfigStore persists and restores configuration', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = SharedPrefsConfigStore();

    final initial = await store.load();
    expect(initial.driveFolderName, 'Samsung Health Scans');

    final custom = initial.copyWith(
      autoSyncEnabled: true,
      intervalHours: 12,
      lookbackDays: 14,
      driveFolderName: 'PulseiraBackup',
      exportCsv: false,
      wifiOnly: false,
      enabledMetrics: const <HealthMetricType>{
        HealthMetricType.steps,
        HealthMetricType.heartRate,
      },
      lastSyncAt: DateTime.utc(2026, 12, 18, 12),
    );
    await store.save(custom);

    final loaded = await store.load();
    expect(loaded.autoSyncEnabled, isTrue);
    expect(loaded.intervalHours, 12);
    expect(loaded.lookbackDays, 14);
    expect(loaded.driveFolderName, 'PulseiraBackup');
    expect(loaded.exportJson, isTrue);
    expect(loaded.exportCsv, isFalse);
    expect(loaded.wifiOnly, isFalse);
    expect(loaded.enabledMetrics, hasLength(2));
    expect(loaded.lastSyncAt, DateTime.utc(2026, 12, 18, 12));
  });

  test(
    'SharedPrefsConfigStore falls back to defaults on corrupt JSON',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'sync_configuration_v1': '{not-json',
      });
      final store = SharedPrefsConfigStore();

      final loaded = await store.load();
      expect(
        loaded.driveFolderName,
        SyncConfiguration.defaults().driveFolderName,
      );
    },
  );

  test('SharedPrefsHistoryStore enforces max entries cap and clears', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = SharedPrefsHistoryStore(maxEntries: 3);

    for (var i = 0; i < 5; i++) {
      await store.append(
        SyncRunResult(
          runId: 'run_$i',
          executedAt: DateTime.utc(2026, 12, 18, i),
          status: SyncRunStatus.success,
          trigger: 'manual',
          recordCount: i + 1,
          uploadedFiles: <String>['file_$i.json'],
          sourcesUsed: const <String>['Health Connect'],
          message: 'Run $i',
        ),
      );
    }

    final history = await store.loadHistory();
    expect(history, hasLength(3));
    expect(history.first.runId, 'run_4');
    expect(history.last.runId, 'run_2');

    await store.clear();
    expect(await store.loadHistory(), isEmpty);
  });
}
