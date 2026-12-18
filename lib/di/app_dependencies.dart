import 'package:file_picker/file_picker.dart';
import 'package:health/health.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/configure_auto_sync_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/import_samsung_export_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/sync_health_to_cloud_use_case.dart';
import 'package:health_samsung_scan/domain/ports/background_sync_scheduler.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/domain/ports/cloud_uploader.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/domain/ports/imported_health_record_store.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';
import 'package:health_samsung_scan/infrastructure/background/workmanager_sync_scheduler.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_drive_uploader.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_sign_in_authenticator.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_data_source.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_permission_gateway.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/in_memory_imported_record_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/body_metrics_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/exercise_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/heart_rate_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/pedometer_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/sleep_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/spo2_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_data_source.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_cloud_account_store.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_config_store.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_history_store.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';

typedef PickExportFilesCallback = Future<List<ExportInputFile>> Function();

class AppDependencies {
  AppDependencies({
    required this.permissionGateway,
    required this.configStore,
    required this.historyStore,
    required this.importedRecordStore,
    required this.authenticator,
    required this.uploader,
    required this.scheduler,
    required this.collectUseCase,
    required this.importUseCase,
    required this.syncUseCase,
    required this.configureAutoSyncUseCase,
    required this.bundleBuilder,
    required this.pickExportFiles,
  });

  factory AppDependencies.createProduction() {
    final health = Health();
    final permissionGateway = HealthConnectPermissionGateway(health: health);
    final configStore = SharedPrefsConfigStore();
    final historyStore = SharedPrefsHistoryStore();
    final cloudAccountStore = SharedPrefsCloudAccountStore();
    final importedStore = InMemoryImportedRecordStore();
    final authenticator = GoogleSignInAuthenticator(
      accountStore: cloudAccountStore,
    );
    final uploader = GoogleDriveUploader();
    final scheduler = WorkmanagerSyncScheduler();

    const summaryCalculator = HealthSummaryCalculator();
    const deduplicator = HealthRecordDeduplicator();

    final bundleBuilder = ReportBundleBuilder(
      serializers: const <ReportSerializer>[
        JsonReportSerializer(),
        CsvReportSerializer(),
      ],
      summaryCalculator: summaryCalculator,
    );

    final collectUseCase = CollectHealthDataUseCase(
      sources: <HealthDataSource>[
        HealthConnectDataSource(health: health),
        SamsungExportDataSource(store: importedStore),
      ],
      deduplicator: deduplicator,
      bundleBuilder: bundleBuilder,
    );

    final importUseCase = ImportSamsungExportUseCase(
      archiveReader: const SamsungExportFileReader(),
      tableReader: const SamsungCsvTableReader(),
      parsers: const <SamsungCsvMetricParser>[
        HeartRateCsvParser(),
        PedometerCsvParser(),
        SleepCsvParser(),
        StressCsvParser(),
        BodyMetricsCsvParser(),
        ExerciseCsvParser(),
        Spo2CsvParser(),
      ],
      deduplicator: deduplicator,
      bundleBuilder: bundleBuilder,
      importedRecordStore: importedStore,
    );

    final syncUseCase = SyncHealthToCloudUseCase(
      configStore: configStore,
      historyStore: historyStore,
      collectUseCase: collectUseCase,
      bundleBuilder: bundleBuilder,
      authenticator: authenticator,
      uploader: uploader,
    );

    final configureAutoSyncUseCase = ConfigureAutoSyncUseCase(
      configStore: configStore,
      scheduler: scheduler,
    );

    return AppDependencies(
      permissionGateway: permissionGateway,
      configStore: configStore,
      historyStore: historyStore,
      importedRecordStore: importedStore,
      authenticator: authenticator,
      uploader: uploader,
      scheduler: scheduler,
      collectUseCase: collectUseCase,
      importUseCase: importUseCase,
      syncUseCase: syncUseCase,
      configureAutoSyncUseCase: configureAutoSyncUseCase,
      bundleBuilder: bundleBuilder,
      pickExportFiles: _defaultPickExportFiles,
    );
  }

  final HealthPermissionGateway permissionGateway;
  final SyncConfigStore configStore;
  final SyncHistoryStore historyStore;
  final ImportedHealthRecordStore importedRecordStore;
  final CloudAuthenticator authenticator;
  final CloudUploader uploader;
  final BackgroundSyncScheduler scheduler;
  final CollectHealthDataUseCase collectUseCase;
  final ImportSamsungExportUseCase importUseCase;
  final SyncHealthToCloudUseCase syncUseCase;
  final ConfigureAutoSyncUseCase configureAutoSyncUseCase;
  final ReportBundleBuilder bundleBuilder;
  final PickExportFilesCallback pickExportFiles;

  DashboardController createDashboardController() {
    return DashboardController(
      permissionGateway: permissionGateway,
      configStore: configStore,
      historyStore: historyStore,
      importedRecordStore: importedRecordStore,
      authenticator: authenticator,
      collectUseCase: collectUseCase,
      importUseCase: importUseCase,
      syncUseCase: syncUseCase,
      configureAutoSyncUseCase: configureAutoSyncUseCase,
      bundleBuilder: bundleBuilder,
      pickExportFiles: pickExportFiles,
    );
  }

  static Future<List<ExportInputFile>> _defaultPickExportFiles() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['zip', 'csv', 'json'],
    );
    if (picked.isEmpty) {
      return const <ExportInputFile>[];
    }

    final files = <ExportInputFile>[];
    for (final item in picked) {
      final bytes = await item.readAsBytes();
      files.add(ExportInputFile(name: item.name, bytes: bytes));
    }
    return files;
  }
}
