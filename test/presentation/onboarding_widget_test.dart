import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/app.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/health_summary_calculator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/configure_auto_sync_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/import_samsung_export_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/sync_health_to_cloud_use_case.dart';
import 'package:health_samsung_scan/di/app_dependencies.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/ports/ai_chart_settings_store.dart';
import 'package:health_samsung_scan/domain/ports/background_sync_scheduler.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/domain/ports/cloud_uploader.dart';
import 'package:health_samsung_scan/domain/ports/custom_dashboard_store.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/domain/ports/onboarding_store.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/in_memory_imported_record_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';
import 'package:health_samsung_scan/presentation/pages/onboarding_page.dart';
import 'package:material_ui/material_ui.dart';

class _MemOnboardingStore implements OnboardingStore {
  OnboardingState state = const OnboardingState.initial();

  @override
  Future<OnboardingState> load() async => state;

  @override
  Future<void> save(OnboardingState value) async {
    state = value;
  }
}

class _MemDashboardStore implements CustomDashboardStore {
  List<CustomDashboardTab> tabs = <CustomDashboardTab>[];

  @override
  Future<List<CustomDashboardTab>> loadDashboards() async =>
      List<CustomDashboardTab>.from(tabs);

  @override
  Future<void> saveDashboards(List<CustomDashboardTab> dashboards) async {
    tabs = List<CustomDashboardTab>.from(dashboards);
  }
}

class _MemAiSettingsStore implements AiChartSettingsStore {
  AiChartSettings settings = const AiChartSettings();

  @override
  Future<void> clearApiKey() async {
    settings = settings.copyWith(apiKey: '');
  }

  @override
  Future<AiChartSettings> load() async => settings;

  @override
  Future<void> save(AiChartSettings value) async {
    settings = value;
  }
}

class _FakePermGateway implements HealthPermissionGateway {
  final Set<HealthMetricType> granted = <HealthMetricType>{};

  @override
  Future<HealthConnectAvailability> checkAvailability() async =>
      HealthConnectAvailability.available;

  @override
  Future<Set<HealthMetricType>> getGrantedReadMetrics(
    Set<HealthMetricType> metrics,
  ) async => metrics.where(granted.contains).toSet();

  @override
  Future<bool> hasReadPermissions(Set<HealthMetricType> metrics) async =>
      (await getGrantedReadMetrics(metrics)).isNotEmpty;

  @override
  Future<void> openInstallHealthConnect() async {}

  @override
  Future<bool> requestBackgroundAndHistoryPermissions() async => true;

  @override
  Future<bool> requestReadPermissions(Set<HealthMetricType> metrics) async {
    granted.addAll(metrics);
    return true;
  }
}

class _FakeHealthSource implements HealthDataSource {
  @override
  HealthDataSourceType get sourceType => HealthDataSourceType.healthConnect;

  @override
  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    return const <HealthRecord>[];
  }
}

class _FakeConfigStore implements SyncConfigStore {
  SyncConfiguration config = SyncConfiguration.defaults();

  @override
  Future<SyncConfiguration> load() async => config;

  @override
  Future<void> save(SyncConfiguration value) async => config = value;
}

class _FakeHistoryStore implements SyncHistoryStore {
  @override
  Future<void> append(SyncRunResult result) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<List<SyncRunResult>> loadHistory() async => const <SyncRunResult>[];
}

class _FakeAuth implements CloudAuthenticator {
  CloudAccount? _account;

  @override
  Future<String> getAccessToken({required bool interactive}) async => 'tok';

  @override
  Future<CloudAccount?> getCurrentAccount() async => _account;

  @override
  Future<bool> hasDriveWritePermission() async =>
      _account?.hasDrivePermission ?? false;

  @override
  Future<void> invalidateAccessToken(String accessToken) async {}

  @override
  Future<CloudAccount> requestDrivePermissions() async {
    _account = const CloudAccount(
      email: 'teste@example.com',
      displayName: 'Usuário Teste',
      hasDrivePermission: true,
    );
    return _account!;
  }

  @override
  Future<CloudAccount> signIn() => requestDrivePermissions();

  @override
  Future<CloudAccount?> signInSilently() async => _account;

  @override
  Future<void> signOut() async => _account = null;
}

class _FakeUploader implements CloudUploader {
  @override
  Future<String> ensureFolder(
    String folderName, {
    required String accessToken,
  }) async => 'fid';

  @override
  Future<UploadedCloudFile> uploadFile({
    required String folderId,
    required SerializedReport report,
    required String accessToken,
  }) async => const UploadedCloudFile(fileId: 'id', fileName: 'out.json');
}

class _FakeScheduler implements BackgroundSyncScheduler {
  @override
  Future<void> cancelPeriodicSync() async {}

  @override
  Future<void> schedulePeriodicSync({
    required Duration frequency,
    required bool wifiOnly,
  }) async {}
}

(AppDependencies, _MemOnboardingStore, _MemDashboardStore) _buildDeps() {
  final onboardingStore = _MemOnboardingStore();
  final dashboardStore = _MemDashboardStore();
  final aiStore = _MemAiSettingsStore();
  final configStore = _FakeConfigStore();
  final historyStore = _FakeHistoryStore();
  final auth = _FakeAuth();
  final bundleBuilder = ReportBundleBuilder(
    serializers: const <ReportSerializer>[
      JsonReportSerializer(),
      CsvReportSerializer(),
    ],
    summaryCalculator: const HealthSummaryCalculator(),
  );
  final collectUseCase = CollectHealthDataUseCase(
    sources: <HealthDataSource>[_FakeHealthSource()],
    deduplicator: const HealthRecordDeduplicator(),
    bundleBuilder: bundleBuilder,
  );

  final deps = AppDependencies(
    permissionGateway: _FakePermGateway(),
    configStore: configStore,
    historyStore: historyStore,
    importedRecordStore: InMemoryImportedRecordStore(),
    authenticator: auth,
    uploader: _FakeUploader(),
    scheduler: _FakeScheduler(),
    collectUseCase: collectUseCase,
    importUseCase: ImportSamsungExportUseCase(
      archiveReader: const SamsungExportFileReader(),
      tableReader: const SamsungCsvTableReader(),
      parsers: const <SamsungCsvMetricParser>[],
      deduplicator: const HealthRecordDeduplicator(),
      bundleBuilder: bundleBuilder,
      importedRecordStore: InMemoryImportedRecordStore(),
    ),
    syncUseCase: SyncHealthToCloudUseCase(
      configStore: configStore,
      historyStore: historyStore,
      collectUseCase: collectUseCase,
      bundleBuilder: bundleBuilder,
      authenticator: auth,
      uploader: _FakeUploader(),
    ),
    configureAutoSyncUseCase: ConfigureAutoSyncUseCase(
      configStore: configStore,
      scheduler: _FakeScheduler(),
    ),
    bundleBuilder: bundleBuilder,
    pickExportFiles: () async => const [],
    customDashboardStore: dashboardStore,
    aiChartSettingsStore: aiStore,
    onboardingStore: onboardingStore,
  );
  return (deps, onboardingStore, dashboardStore);
}

void main() {
  testWidgets(
    'First launch walks through all 5 storytelling onboarding steps cleanly on narrow phone',
    (tester) async {
      tester.view.physicalSize = const Size(720, 1480);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final (deps, onboardingStore, dashboardStore) = _buildDeps();

      await tester.pumpWidget(
        HealthSamsungScanApp(dependencies: deps, themeMode: ThemeMode.dark),
      );
      await tester.pumpAndSettle();

      // Step 1: Welcome
      expect(find.byType(OnboardingPage), findsOneWidget);
      expect(find.text('Sua saúde, no seu ritmo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_primary_cta')));
      await tester.pumpAndSettle();

      // Step 2: Health Connect
      expect(find.text('Conecte sua pulseira'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('onboarding_connect_hc_button')),
      );
      await tester.tap(find.byKey(const Key('onboarding_connect_hc_button')));
      await tester.pumpAndSettle();
      expect(find.text('Health Connect autorizado'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_primary_cta')));
      await tester.pumpAndSettle();

      // Step 3: Google Drive
      expect(find.text('Backup automático no Drive'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('onboarding_interval_12h')),
      );
      await tester.tap(find.byKey(const Key('onboarding_interval_12h')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('onboarding_connect_drive_button')),
      );
      await tester.tap(
        find.byKey(const Key('onboarding_connect_drive_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Permissão drive.file ativa.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_primary_cta')));
      await tester.pumpAndSettle();

      // Step 4: AI Charts
      expect(find.text('Gráficos do seu jeito com IA'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('onboarding_config_gemini_button')),
      );
      await tester.tap(
        find.byKey(const Key('onboarding_config_gemini_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('gemini_api_key_field')),
        'fake-onboarding-key',
      );
      await tester.tap(find.byKey(const Key('save_gemini_settings_button')));
      await tester.pumpAndSettle();
      expect(find.text('Chave Gemini ativa'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_primary_cta')));
      await tester.pumpAndSettle();

      // Step 5: Ready & step goal
      expect(find.text('Tudo pronto para começar'), findsOneWidget);
      expect(find.text('Pronto'), findsNWidgets(3));
      await tester.ensureVisible(
        find.byKey(const Key('onboarding_goal_12000')),
      );
      await tester.tap(find.byKey(const Key('onboarding_goal_12000')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding_primary_cta')));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingPage), findsNothing);
      expect(find.text('Health Samsung Scan'), findsOneWidget);
      expect(onboardingStore.state.completed, isTrue);
      expect(onboardingStore.state.preferredDailyStepGoal, 12000);
      final gauge = dashboardStore.tabs.first.widgets.firstWhere(
        (w) => w.id == 'default_steps_gauge',
      );
      expect(gauge.goalValue, 12000.0);
    },
  );

  testWidgets(
    'Skip completes onboarding and Tour inicial button replays it in light theme',
    (tester) async {
      tester.view.physicalSize = const Size(720, 1480);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final (deps, onboardingStore, _) = _buildDeps();

      await tester.pumpWidget(
        HealthSamsungScanApp(dependencies: deps, themeMode: ThemeMode.light),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingPage), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_skip_button')));
      await tester.pumpAndSettle();

      expect(onboardingStore.state.completed, isTrue);
      expect(find.byKey(const Key('reopen_onboarding_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('reopen_onboarding_button')));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsOneWidget);

      await tester.tap(find.byTooltip('Fechar tour'));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsNothing);
    },
  );
}
