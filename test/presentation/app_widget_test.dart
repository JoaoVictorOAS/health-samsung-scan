import 'dart:convert';
import 'dart:typed_data';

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
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/in_memory_imported_record_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_csv_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_data_source.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';
import 'package:health_samsung_scan/presentation/pages/automation_page.dart';
import 'package:health_samsung_scan/presentation/pages/dashboard_page.dart';
import 'package:health_samsung_scan/presentation/pages/import_export_page.dart';
import 'package:health_samsung_scan/presentation/widgets/activity_progress_ring.dart';
import 'package:health_samsung_scan/presentation/widgets/heart_rate_sparkline.dart';
import 'package:material_ui/material_ui.dart';

class _FakePermissionGateway implements HealthPermissionGateway {
  _FakePermissionGateway({Set<HealthMetricType>? initialGranted})
    : grantedMetrics = Set<HealthMetricType>.from(
        initialGranted ?? HealthMetricType.values.toSet(),
      );

  final Set<HealthMetricType> grantedMetrics;

  @override
  Future<HealthConnectAvailability> checkAvailability() async =>
      HealthConnectAvailability.available;

  @override
  Future<Set<HealthMetricType>> getGrantedReadMetrics(
    Set<HealthMetricType> metrics,
  ) async => metrics.where(grantedMetrics.contains).toSet();

  @override
  Future<bool> hasReadPermissions(Set<HealthMetricType> metrics) async =>
      (await getGrantedReadMetrics(metrics)).isNotEmpty;

  @override
  Future<void> openInstallHealthConnect() async {}

  @override
  Future<bool> requestBackgroundAndHistoryPermissions() async => true;

  @override
  Future<bool> requestReadPermissions(Set<HealthMetricType> metrics) async {
    grantedMetrics.addAll(metrics);
    return true;
  }
}

class _FakeHealthConnectSource implements HealthDataSource {
  _FakeHealthConnectSource({
    this.hasHeartRatePermission,
    this.hasWeightPermission,
    this.hasHeightPermission,
  });

  final bool Function()? hasHeartRatePermission;
  final bool Function()? hasWeightPermission;
  final bool Function()? hasHeightPermission;

  @override
  HealthDataSourceType get sourceType => HealthDataSourceType.healthConnect;

  @override
  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    final now = DateTime.now().toUtc();
    final includeHr = hasHeartRatePermission?.call() ?? true;
    final includeWeight = hasWeightPermission?.call() ?? true;
    final includeHeight = hasHeightPermission?.call() ?? true;
    return <HealthRecord>[
      HealthRecord(
        id: 'hc_steps_1',
        metricType: HealthMetricType.steps,
        value: 7250,
        unit: 'count',
        startTime: now.subtract(const Duration(hours: 2)),
        endTime: now.subtract(const Duration(hours: 1)),
        source: HealthDataSourceType.healthConnect,
      ),
      if (includeWeight)
        HealthRecord(
          id: 'hc_weight_1',
          metricType: HealthMetricType.weight,
          value: 75.0,
          unit: 'kg',
          startTime: now.subtract(const Duration(days: 1)),
          endTime: now.subtract(const Duration(days: 1)),
          source: HealthDataSourceType.healthConnect,
        ),
      if (includeHeight)
        HealthRecord(
          id: 'hc_height_1',
          metricType: HealthMetricType.height,
          value: 1.75,
          unit: 'm',
          startTime: now.subtract(const Duration(days: 30)),
          endTime: now.subtract(const Duration(days: 30)),
          source: HealthDataSourceType.healthConnect,
        ),
      if (includeHr) ...<HealthRecord>[
        HealthRecord(
          id: 'hc_hr_1',
          metricType: HealthMetricType.heartRate,
          value: 68,
          unit: 'bpm',
          startTime: now.subtract(const Duration(minutes: 45)),
          endTime: now.subtract(const Duration(minutes: 45)),
          source: HealthDataSourceType.healthConnect,
        ),
        HealthRecord(
          id: 'hc_hr_2',
          metricType: HealthMetricType.heartRate,
          value: 76,
          unit: 'bpm',
          startTime: now.subtract(const Duration(minutes: 15)),
          endTime: now.subtract(const Duration(minutes: 15)),
          source: HealthDataSourceType.healthConnect,
        ),
      ],
    ];
  }
}

class _FakeConfigStore implements SyncConfigStore {
  SyncConfiguration _config = SyncConfiguration.defaults();

  @override
  Future<SyncConfiguration> load() async => _config;

  @override
  Future<void> save(SyncConfiguration config) async {
    _config = config;
  }
}

class _FakeHistoryStore implements SyncHistoryStore {
  final List<SyncRunResult> _items = <SyncRunResult>[];

  @override
  Future<void> append(SyncRunResult result) async => _items.insert(0, result);

  @override
  Future<void> clear() async => _items.clear();

  @override
  Future<List<SyncRunResult>> loadHistory() async =>
      List<SyncRunResult>.unmodifiable(_items);
}

class _FakeCloudAuthenticator implements CloudAuthenticator {
  _FakeCloudAuthenticator({
    CloudAccount? initialAccount = const CloudAccount(
      email: 'joao@example.com',
      displayName: 'Joao',
    ),
  }) : _account = initialAccount;

  CloudAccount? _account;

  @override
  Future<String> getAccessToken({required bool interactive}) async =>
      'mock-access-token';

  @override
  Future<CloudAccount?> getCurrentAccount() async => _account;

  @override
  Future<bool> hasDriveWritePermission() async =>
      _account?.hasDrivePermission ?? false;

  @override
  Future<void> invalidateAccessToken(String accessToken) async {
    _account = _account?.copyWith(hasDrivePermission: false);
  }

  @override
  Future<CloudAccount> requestDrivePermissions() async {
    final next =
        (_account ??
                const CloudAccount(
                  email: 'joao@example.com',
                  displayName: 'Joao',
                ))
            .copyWith(hasDrivePermission: true);
    _account = next;
    return next;
  }

  @override
  Future<CloudAccount> signIn() async {
    const connected = CloudAccount(
      email: 'joao@example.com',
      displayName: 'Joao',
      hasDrivePermission: true,
    );
    _account = connected;
    return connected;
  }

  @override
  Future<CloudAccount?> signInSilently() async => _account;

  @override
  Future<void> signOut() async {
    _account = null;
  }
}

class _FakeCloudUploader implements CloudUploader {
  @override
  Future<String> ensureFolder(
    String folderName, {
    required String accessToken,
  }) async => 'folder-id';

  @override
  Future<UploadedCloudFile> uploadFile({
    required String folderId,
    required SerializedReport report,
    required String accessToken,
  }) async =>
      UploadedCloudFile(fileId: 'drive-file-1', fileName: report.fileName);
}

class _FakeScheduler implements BackgroundSyncScheduler {
  bool scheduled = false;

  @override
  Future<void> cancelPeriodicSync() async {
    scheduled = false;
  }

  @override
  Future<void> schedulePeriodicSync({
    required Duration frequency,
    required bool wifiOnly,
  }) async {
    scheduled = true;
  }
}

class _FakeCustomDashboardStore implements CustomDashboardStore {
  List<CustomDashboardTab> _tabs = <CustomDashboardTab>[];

  @override
  Future<List<CustomDashboardTab>> loadDashboards() async =>
      List<CustomDashboardTab>.from(_tabs);

  @override
  Future<void> saveDashboards(List<CustomDashboardTab> dashboards) async {
    _tabs = List<CustomDashboardTab>.from(dashboards);
  }
}

class _FakeAiChartSettingsStore implements AiChartSettingsStore {
  AiChartSettings _settings = const AiChartSettings();

  @override
  Future<void> clearApiKey() async {
    _settings = _settings.copyWith(apiKey: '');
  }

  @override
  Future<AiChartSettings> load() async => _settings;

  @override
  Future<void> save(AiChartSettings settings) async {
    _settings = settings;
  }
}

class _FakeOnboardingStore implements OnboardingStore {
  OnboardingState _state = const OnboardingState.completedDefault();

  @override
  Future<OnboardingState> load() async => _state;

  @override
  Future<void> save(OnboardingState state) async {
    _state = state;
  }
}

AppDependencies _buildTestDependencies(
  _FakeScheduler scheduler, {
  CloudAuthenticator? cloudAuthenticator,
  _FakePermissionGateway? permissionGateway,
}) {
  final importedStore = InMemoryImportedRecordStore();
  final configStore = _FakeConfigStore();
  final historyStore = _FakeHistoryStore();
  final resolvedGateway = permissionGateway ?? _FakePermissionGateway();
  final authenticator = cloudAuthenticator ?? _FakeCloudAuthenticator();
  final uploader = _FakeCloudUploader();
  final bundleBuilder = ReportBundleBuilder(
    serializers: const <ReportSerializer>[
      JsonReportSerializer(),
      CsvReportSerializer(),
    ],
    summaryCalculator: const HealthSummaryCalculator(),
  );

  final collectUseCase = CollectHealthDataUseCase(
    sources: <HealthDataSource>[
      _FakeHealthConnectSource(
        hasHeartRatePermission: () =>
            resolvedGateway.grantedMetrics.contains(HealthMetricType.heartRate),
        hasWeightPermission: () =>
            resolvedGateway.grantedMetrics.contains(HealthMetricType.weight),
        hasHeightPermission: () =>
            resolvedGateway.grantedMetrics.contains(HealthMetricType.height),
      ),
      SamsungExportDataSource(store: importedStore),
    ],
    deduplicator: const HealthRecordDeduplicator(),
    bundleBuilder: bundleBuilder,
  );

  final importUseCase = ImportSamsungExportUseCase(
    archiveReader: const SamsungExportFileReader(),
    tableReader: const SamsungCsvTableReader(),
    parsers: const <SamsungCsvMetricParser>[StressCsvParser()],
    deduplicator: const HealthRecordDeduplicator(),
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

  const sampleStressCsv =
      'com.samsung.shealth.stress,1,3\n'
      'start_time,end_time,score,\n'
      '2026-12-18 10:00:00.000,2026-12-18 10:05:00.000,48,\n';

  return AppDependencies(
    permissionGateway: resolvedGateway,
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
    pickExportFiles: () async => <ExportInputFile>[
      ExportInputFile(
        name: 'com.samsung.shealth.stress.20261218.csv',
        bytes: Uint8List.fromList(utf8.encode(sampleStressCsv)),
      ),
    ],
    customDashboardStore: _FakeCustomDashboardStore(),
    aiChartSettingsStore: _FakeAiChartSettingsStore(),
    onboardingStore: _FakeOnboardingStore(),
  );
}

void main() {
  testWidgets(
    'App renders One UI telemetry dashboard, payload preview, import, and automation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final scheduler = _FakeScheduler();
      final dependencies = _buildTestDependencies(scheduler);

      await tester.pumpWidget(
        HealthSamsungScanApp(
          dependencies: dependencies,
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Health Samsung Scan'), findsOneWidget);
      expect(find.byType(ActivityProgressRing), findsOneWidget);
      expect(find.byType(HeartRateSparkline), findsOneWidget);
      expect(find.text('76 bpm'), findsOneWidget);
      expect(find.text('Média 72 bpm'), findsOneWidget);
      expect(find.text('68–76 bpm'), findsOneWidget);
      expect(find.text('7.250'), findsOneWidget);

      final previewButton = find.text('Ver JSON/CSV');
      await tester.scrollUntilVisible(
        previewButton,
        200,
        scrollable: find.descendant(
          of: find.byType(DashboardPage),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(previewButton);
      await tester.pumpAndSettle();
      expect(find.text('Prévia do envio ao Drive'), findsOneWidget);
      expect(find.textContaining('"schema_version": "1.0.0"'), findsOneWidget);

      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();
      expect(find.textContaining('id,metric,value,unit'), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      final syncButton = find.text('Sincronizar e Enviar ao Drive');
      await tester.scrollUntilVisible(
        syncButton,
        -200,
        scrollable: find.descendant(
          of: find.byType(DashboardPage),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(syncButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Execuções Recentes (1)'), findsOneWidget);

      await tester.tap(find.text('Exportação'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Onde o Samsung Health guarda esses dados?'));
      await tester.pumpAndSettle();
      expect(find.textContaining('SecureHealthData.db'), findsOneWidget);

      final importButton = find.text(
        'Importar pasta/ZIP ou CSV do Samsung Health',
      );
      await tester.scrollUntilVisible(
        importButton,
        -200,
        scrollable: find.descendant(
          of: find.byType(ImportExportPage),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(importButton);
      await tester.pumpAndSettle();
      final importedTitle = find.text('Resumo da Exportação Importada');
      await tester.scrollUntilVisible(
        importedTitle,
        200,
        scrollable: find.descendant(
          of: find.byType(ImportExportPage),
          matching: find.byType(Scrollable),
        ),
      );
      expect(importedTitle, findsOneWidget);

      await tester.tap(find.text('Automação'));
      await tester.pumpAndSettle();
      final autoSwitch = find.text('Ativar envio automático');
      await tester.scrollUntilVisible(
        autoSwitch,
        200,
        scrollable: find.descendant(
          of: find.byType(AutomationPage),
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        ),
      );
      await tester.ensureVisible(autoSwitch);
      await tester.pumpAndSettle();
      await tester.tap(autoSwitch);
      await tester.pumpAndSettle();
      expect(scheduler.scheduled, isTrue);
    },
  );

  testWidgets('Dark theme renders cleanly on narrow phone width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final scheduler = _FakeScheduler();
    final dependencies = _buildTestDependencies(scheduler);

    await tester.pumpWidget(
      HealthSamsungScanApp(
        dependencies: dependencies,
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('76 bpm'), findsOneWidget);
    expect(find.byType(ActivityProgressRing), findsOneWidget);
  });

  testWidgets(
    'Missing heart rate permission shows CTA, grants access, and toggles live monitoring cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final scheduler = _FakeScheduler();
      final permissionGateway = _FakePermissionGateway(
        initialGranted: const <HealthMetricType>{HealthMetricType.steps},
      );
      final dependencies = _buildTestDependencies(
        scheduler,
        permissionGateway: permissionGateway,
      );

      await tester.pumpWidget(
        HealthSamsungScanApp(
          dependencies: dependencies,
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      final authorizeHrButton = find.text('Autorizar batimentos');
      await tester.ensureVisible(authorizeHrButton);
      await tester.pumpAndSettle();
      expect(authorizeHrButton, findsOneWidget);

      await tester.tap(authorizeHrButton);
      await tester.pumpAndSettle();

      expect(find.text('76 bpm'), findsAtLeastNWidgets(1));
      expect(find.text('Média 72 bpm'), findsOneWidget);
      expect(find.text('68–76 bpm'), findsOneWidget);

      final livePill = find.text('Ao vivo');
      await tester.ensureVisible(livePill);
      await tester.pumpAndSettle();
      await tester.tap(livePill);
      await tester.pumpAndSettle();

      await tester.tap(livePill);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Connect with Google and disconnect flow shows Drive permission status',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final scheduler = _FakeScheduler();
      final dependencies = _buildTestDependencies(
        scheduler,
        cloudAuthenticator: _FakeCloudAuthenticator(initialAccount: null),
      );

      await tester.pumpWidget(
        HealthSamsungScanApp(
          dependencies: dependencies,
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      final dashboardConnectPill = find.descendant(
        of: find.byType(DashboardPage),
        matching: find.text('Conectar com Google'),
      );
      expect(dashboardConnectPill, findsOneWidget);

      await tester.tap(dashboardConnectPill);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AutomationPage),
          matching: find.text('Desconectado'),
        ),
        findsOneWidget,
      );

      final connectButton = find.descendant(
        of: find.byType(AutomationPage),
        matching: find.text('Conectar com Google'),
      );
      await tester.ensureVisible(connectButton);
      await tester.pumpAndSettle();
      await tester.tap(connectButton);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AutomationPage),
          matching: find.text('Autorizado'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Permissão para criar e salvar arquivos no Drive concedida'),
        findsOneWidget,
      );

      final disconnectButton = find.descendant(
        of: find.byType(AutomationPage),
        matching: find.text('Desconectar'),
      );
      await tester.ensureVisible(disconnectButton);
      await tester.pumpAndSettle();
      await tester.tap(disconnectButton);
      await tester.pumpAndSettle();

      final automationScrollable = find.descendant(
        of: find.byType(AutomationPage),
        matching: find.byWidgetPredicate(
          (Widget widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      final disconnectedBadge = find.descendant(
        of: find.byType(AutomationPage),
        matching: find.text('Desconectado'),
      );
      await tester.scrollUntilVisible(
        disconnectedBadge,
        -200,
        scrollable: automationScrollable,
      );
      expect(disconnectedBadge, findsOneWidget);

      final pendingScheduleWarning = find.textContaining(
        'Conecte sua conta Google e autorize o Drive',
      );
      await tester.scrollUntilVisible(
        pendingScheduleWarning,
        200,
        scrollable: automationScrollable,
      );
      expect(pendingScheduleWarning, findsOneWidget);
    },
  );

  testWidgets(
    'Pending Drive permission shows Authorize Drive controls and grants permission',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final scheduler = _FakeScheduler();
      final dependencies = _buildTestDependencies(
        scheduler,
        cloudAuthenticator: _FakeCloudAuthenticator(
          initialAccount: const CloudAccount(
            email: 'joao@example.com',
            displayName: 'Joao',
            hasDrivePermission: false,
          ),
        ),
      );

      await tester.pumpWidget(
        HealthSamsungScanApp(
          dependencies: dependencies,
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(DashboardPage),
          matching: find.text('Autorizar Drive'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Automação'));
      await tester.pumpAndSettle();

      expect(find.text('Permissão pendente'), findsOneWidget);
      expect(
        find.text('Permissão para salvar arquivos no Drive pendente'),
        findsOneWidget,
      );

      final authorizeButton = find.descendant(
        of: find.byType(AutomationPage),
        matching: find.text('Autorizar salvar no Drive'),
      );
      await tester.ensureVisible(authorizeButton);
      await tester.tap(authorizeButton);
      await tester.pumpAndSettle();

      expect(find.text('Autorizado'), findsOneWidget);
      expect(
        find.text('Permissão para criar e salvar arquivos no Drive concedida'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Missing body metrics prompt HC authorization, display Peso/Altura/IMC, and show Stress card',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final scheduler = _FakeScheduler();
      final permissionGateway = _FakePermissionGateway(
        initialGranted: const <HealthMetricType>{
          HealthMetricType.steps,
          HealthMetricType.heartRate,
        },
      );
      final dependencies = _buildTestDependencies(
        scheduler,
        permissionGateway: permissionGateway,
      );

      await tester.pumpWidget(
        HealthSamsungScanApp(
          dependencies: dependencies,
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      final dashboardScrollable = find.descendant(
        of: find.byType(DashboardPage),
        matching: find.byType(Scrollable),
      );
      final authPrompt = find.text('Toque p/ autorizar HC');
      await tester.scrollUntilVisible(
        authPrompt.first,
        200,
        scrollable: dashboardScrollable,
      );
      expect(authPrompt, findsNWidgets(2));

      await tester.ensureVisible(authPrompt.first);
      await tester.pumpAndSettle();
      await tester.tap(authPrompt.first);
      await tester.pumpAndSettle();

      expect(find.text('75.0 kg'), findsOneWidget);
      expect(find.text('1.75 m'), findsOneWidget);
      expect(find.text('IMC 24.5'), findsNWidgets(2));

      final stressInfo = find.textContaining(
        'não envia Estresse para o Health Connect',
      );
      await tester.scrollUntilVisible(
        stressInfo,
        200,
        scrollable: dashboardScrollable,
      );
      await tester.ensureVisible(stressInfo);
      await tester.pumpAndSettle();
      expect(stressInfo, findsOneWidget);
    },
  );
}
