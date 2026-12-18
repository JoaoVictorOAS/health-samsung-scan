import 'package:health/health.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/sync_health_to_cloud_use_case.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_drive_uploader.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_sign_in_authenticator.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_data_source.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_config_store.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_history_store.dart';

class BackgroundSyncRunner {
  const BackgroundSyncRunner();

  Future<bool> execute() async {
    final configStore = SharedPrefsConfigStore();
    final historyStore = SharedPrefsHistoryStore();
    final config = await configStore.load();
    if (!config.autoSyncEnabled) {
      return true;
    }

    const summaryCalculator = HealthSummaryCalculator();
    final bundleBuilder = ReportBundleBuilder(
      serializers: const <ReportSerializer>[
        JsonReportSerializer(),
        CsvReportSerializer(),
      ],
      summaryCalculator: summaryCalculator,
    );

    final health = Health();
    final collectUseCase = CollectHealthDataUseCase(
      sources: <HealthDataSource>[HealthConnectDataSource(health: health)],
      deduplicator: const HealthRecordDeduplicator(),
      bundleBuilder: bundleBuilder,
    );

    final syncUseCase = SyncHealthToCloudUseCase(
      configStore: configStore,
      historyStore: historyStore,
      collectUseCase: collectUseCase,
      bundleBuilder: bundleBuilder,
      authenticator: GoogleSignInAuthenticator(),
      uploader: GoogleDriveUploader(),
    );

    final result = await syncUseCase.execute(
      trigger: 'background',
      isBackground: true,
      configOverride: config,
    );

    return result.status != SyncRunStatus.failed;
  }
}
