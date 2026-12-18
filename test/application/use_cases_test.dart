import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/configure_auto_sync_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/import_samsung_export_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/sync_health_to_cloud_use_case.dart';
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/background_sync_scheduler.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/domain/ports/cloud_uploader.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/in_memory_imported_record_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_data_source.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';

class _StubHealthSource implements HealthDataSource {
  _StubHealthSource({
    required this.sourceType,
    this.records = const <HealthRecord>[],
    this.error,
  });

  @override
  final HealthDataSourceType sourceType;
  final List<HealthRecord> records;
  final AppException? error;

  @override
  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    if (error != null) {
      throw error!;
    }
    return records;
  }
}

class _MemoryConfigStore implements SyncConfigStore {
  SyncConfiguration _config = SyncConfiguration.defaults();

  @override
  Future<SyncConfiguration> load() async => _config;

  @override
  Future<void> save(SyncConfiguration config) async {
    _config = config;
  }
}

class _MemoryHistoryStore implements SyncHistoryStore {
  final List<SyncRunResult> _items = <SyncRunResult>[];

  @override
  Future<void> append(SyncRunResult result) async {
    _items.insert(0, result);
  }

  @override
  Future<void> clear() async {
    _items.clear();
  }

  @override
  Future<List<SyncRunResult>> loadHistory() async =>
      List<SyncRunResult>.unmodifiable(_items);
}

class _FakeAuthenticator implements CloudAuthenticator {
  bool failBackground = false;
  bool? lastInteractiveFlag;
  bool drivePermission = true;
  int interactivePrompts = 0;
  String tokenToReturn = 'fake-token';
  String refreshedToken = 'refreshed-token';
  final List<String> invalidatedTokens = <String>[];

  @override
  Future<String> getAccessToken({required bool interactive}) async {
    lastInteractiveFlag = interactive;
    if (failBackground && !interactive) {
      throw const CloudAuthException('Sessão expirada em segundo plano.');
    }
    if (interactive) {
      interactivePrompts++;
      if (invalidatedTokens.isNotEmpty) {
        return refreshedToken;
      }
    }
    return tokenToReturn;
  }

  @override
  Future<CloudAccount?> getCurrentAccount() async => CloudAccount(
    email: 'user@example.com',
    hasDrivePermission: drivePermission,
  );

  @override
  Future<bool> hasDriveWritePermission() async => drivePermission;

  @override
  Future<void> invalidateAccessToken(String accessToken) async {
    invalidatedTokens.add(accessToken);
  }

  @override
  Future<CloudAccount> requestDrivePermissions() async {
    drivePermission = true;
    return const CloudAccount(
      email: 'user@example.com',
      hasDrivePermission: true,
    );
  }

  @override
  Future<CloudAccount> signIn() async =>
      const CloudAccount(email: 'user@example.com', hasDrivePermission: true);

  @override
  Future<CloudAccount?> signInSilently() async => CloudAccount(
    email: 'user@example.com',
    hasDrivePermission: drivePermission,
  );

  @override
  Future<void> signOut() async {}
}

class _FakeUploader implements CloudUploader {
  final List<String> uploadedFileNames = <String>[];
  String? ensuredFolder;
  bool failAuthOnce = false;
  bool alwaysFailAuth = false;

  @override
  Future<String> ensureFolder(
    String folderName, {
    required String accessToken,
  }) async {
    if (alwaysFailAuth || failAuthOnce) {
      failAuthOnce = false;
      throw const CloudAuthException('Token revogado.');
    }
    ensuredFolder = folderName;
    return 'folder-123';
  }

  @override
  Future<UploadedCloudFile> uploadFile({
    required String folderId,
    required SerializedReport report,
    required String accessToken,
  }) async {
    uploadedFileNames.add(report.fileName);
    return UploadedCloudFile(
      fileId: 'file-${uploadedFileNames.length}',
      fileName: report.fileName,
    );
  }
}

class _FakeScheduler implements BackgroundSyncScheduler {
  int scheduleCalls = 0;
  int cancelCalls = 0;
  Duration? lastFrequency;
  bool? lastWifiOnly;

  @override
  Future<void> cancelPeriodicSync() async {
    cancelCalls++;
  }

  @override
  Future<void> schedulePeriodicSync({
    required Duration frequency,
    required bool wifiOnly,
  }) async {
    scheduleCalls++;
    lastFrequency = frequency;
    lastWifiOnly = wifiOnly;
  }
}

void main() {
  final bundleBuilder = ReportBundleBuilder(
    serializers: const <ReportSerializer>[
      JsonReportSerializer(),
      CsvReportSerializer(),
    ],
    summaryCalculator: const HealthSummaryCalculator(),
  );

  test(
    'CollectHealthDataUseCase combines sources and records warnings',
    () async {
      final now = DateTime.utc(2026, 12, 18, 12);
      final useCase = CollectHealthDataUseCase(
        sources: <HealthDataSource>[
          _StubHealthSource(
            sourceType: HealthDataSourceType.healthConnect,
            error: const HealthSourceException('Sem permissão'),
          ),
          _StubHealthSource(
            sourceType: HealthDataSourceType.samsungExport,
            records: <HealthRecord>[
              HealthRecord(
                id: 'r1',
                metricType: HealthMetricType.stress,
                value: 44,
                unit: 'score',
                startTime: now,
                endTime: now,
                source: HealthDataSourceType.samsungExport,
              ),
            ],
          ),
        ],
        deduplicator: const HealthRecordDeduplicator(),
        bundleBuilder: bundleBuilder,
      );

      final bundle = await useCase.execute(
        startTime: now.subtract(const Duration(days: 1)),
        endTime: now,
        metrics: HealthMetricType.values.toSet(),
      );

      expect(bundle.records, hasLength(1));
      expect(bundle.warnings, hasLength(1));
    },
  );

  test('ImportSamsungExportUseCase imports CSV and populates store', () async {
    final store = InMemoryImportedRecordStore();
    final importUseCase = ImportSamsungExportUseCase(
      archiveReader: const SamsungExportFileReader(),
      tableReader: const SamsungCsvTableReader(),
      parsers: const <SamsungCsvMetricParser>[StressCsvParser()],
      deduplicator: const HealthRecordDeduplicator(),
      bundleBuilder: bundleBuilder,
      importedRecordStore: store,
    );

    const csv =
        'com.samsung.shealth.stress,1,3\n'
        'start_time,end_time,score,\n'
        '2026-12-18 10:00:00.000,2026-12-18 10:05:00.000,38,\n';

    final result = await importUseCase.execute(<ExportInputFile>[
      ExportInputFile(
        name: 'com.samsung.shealth.stress.20261218.csv',
        bytes: Uint8List.fromList(utf8.encode(csv)),
      ),
    ]);

    expect(result.parsedFiles, hasLength(1));
    expect(store.records, hasLength(1));
    expect(result.bundle.summary.averageStressScore, 38);

    final dataSource = SamsungExportDataSource(store: store);
    final queried = await dataSource.readRecords(
      startTime: DateTime.utc(2026, 12, 18),
      endTime: DateTime.utc(2026, 12, 19),
      metrics: const <HealthMetricType>{HealthMetricType.stress},
    );
    expect(queried, hasLength(1));
  });

  test(
    'SyncHealthToCloudUseCase uploads reports and handles skipped/failed runs',
    () async {
      final now = DateTime.utc(2026, 12, 18, 12);
      final configStore = _MemoryConfigStore();
      final historyStore = _MemoryHistoryStore();
      final authenticator = _FakeAuthenticator();
      final uploader = _FakeUploader();

      final collectUseCase = CollectHealthDataUseCase(
        sources: <HealthDataSource>[
          _StubHealthSource(
            sourceType: HealthDataSourceType.healthConnect,
            records: <HealthRecord>[
              HealthRecord(
                id: 's1',
                metricType: HealthMetricType.steps,
                value: 2500,
                unit: 'count',
                startTime: now.subtract(const Duration(hours: 1)),
                endTime: now,
                source: HealthDataSourceType.healthConnect,
              ),
            ],
          ),
        ],
        deduplicator: const HealthRecordDeduplicator(),
        bundleBuilder: bundleBuilder,
      );

      final syncUseCase = SyncHealthToCloudUseCase(
        configStore: configStore,
        historyStore: historyStore,
        collectUseCase: collectUseCase,
        bundleBuilder: bundleBuilder,
        authenticator: authenticator,
        uploader: uploader,
      );

      final okRun = await syncUseCase.execute(
        trigger: 'manual',
        isBackground: false,
      );
      expect(okRun.status, SyncRunStatus.success);
      expect(okRun.uploadedFiles, hasLength(2));
      expect(uploader.ensuredFolder, 'Samsung Health Scans');

      final noFormats = SyncConfiguration.defaults().copyWith(
        exportJson: false,
        exportCsv: false,
      );
      final failedFormatRun = await syncUseCase.execute(
        trigger: 'manual',
        isBackground: false,
        configOverride: noFormats,
      );
      expect(failedFormatRun.status, SyncRunStatus.failed);

      authenticator.failBackground = true;
      final bgFailed = await syncUseCase.execute(
        trigger: 'background',
        isBackground: true,
      );
      expect(bgFailed.status, SyncRunStatus.failed);
      expect(authenticator.lastInteractiveFlag, isFalse);

      final history = await historyStore.loadHistory();
      expect(history, hasLength(3));
    },
  );

  test(
    'ConfigureAutoSyncUseCase persists config and schedules or cancels',
    () async {
      final configStore = _MemoryConfigStore();
      final scheduler = _FakeScheduler();
      final useCase = ConfigureAutoSyncUseCase(
        configStore: configStore,
        scheduler: scheduler,
      );

      final enabled = await useCase.execute(
        SyncConfiguration.defaults().copyWith(
          autoSyncEnabled: true,
          intervalHours: 6,
          wifiOnly: false,
        ),
      );
      expect(enabled.autoSyncEnabled, isTrue);
      expect(scheduler.scheduleCalls, 1);
      expect(scheduler.lastFrequency, const Duration(hours: 6));
      expect(scheduler.lastWifiOnly, isFalse);

      await useCase.execute(enabled.copyWith(autoSyncEnabled: false));
      expect(scheduler.cancelCalls, 1);
    },
  );

  test('SyncHealthToCloudUseCase invalidates expired token and retries interactively once', () async {
    final now = DateTime.utc(2026, 12, 18, 12);
    final configStore = _MemoryConfigStore();
    final historyStore = _MemoryHistoryStore();
    final authenticator = _FakeAuthenticator()..tokenToReturn = 'expired-tok';
    final uploader = _FakeUploader()..failAuthOnce = true;

    final collectUseCase = CollectHealthDataUseCase(
      sources: <HealthDataSource>[
        _StubHealthSource(
          sourceType: HealthDataSourceType.healthConnect,
          records: <HealthRecord>[
            HealthRecord(
              id: 's1',
              metricType: HealthMetricType.steps,
              value: 1500,
              unit: 'count',
              startTime: now.subtract(const Duration(hours: 1)),
              endTime: now,
              source: HealthDataSourceType.healthConnect,
            ),
          ],
        ),
      ],
      deduplicator: const HealthRecordDeduplicator(),
      bundleBuilder: bundleBuilder,
    );

    final syncUseCase = SyncHealthToCloudUseCase(
      configStore: configStore,
      historyStore: historyStore,
      collectUseCase: collectUseCase,
      bundleBuilder: bundleBuilder,
      authenticator: authenticator,
      uploader: uploader,
    );

    final recoveredRun = await syncUseCase.execute(
      trigger: 'manual',
      isBackground: false,
    );
    expect(recoveredRun.status, SyncRunStatus.success);
    expect(authenticator.invalidatedTokens, <String>['expired-tok']);
    expect(authenticator.interactivePrompts, 2);

    uploader.alwaysFailAuth = true;
    authenticator.invalidatedTokens.clear();
    authenticator.interactivePrompts = 0;

    final bgRun = await syncUseCase.execute(
      trigger: 'background',
      isBackground: true,
    );
    expect(bgRun.status, SyncRunStatus.failed);
    expect(authenticator.invalidatedTokens, <String>['expired-tok']);
    expect(authenticator.interactivePrompts, 0);
  });
}
