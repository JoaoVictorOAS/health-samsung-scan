import 'package:flutter_test/flutter_test.dart';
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
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/ports/ai_chart_settings_store.dart';
import 'package:health_samsung_scan/domain/ports/background_sync_scheduler.dart';
import 'package:health_samsung_scan/domain/ports/chart_spec_generator.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/domain/ports/cloud_uploader.dart';
import 'package:health_samsung_scan/domain/ports/custom_dashboard_store.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/in_memory_imported_record_store.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/samsung_export_file_reader.dart';
import 'package:health_samsung_scan/infrastructure/serializers/csv_report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/serializers/json_report_serializer.dart';
import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/pages/custom_charts_page.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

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
  _MemAiSettingsStore({AiChartSettings? initial})
    : settings = initial ?? const AiChartSettings();

  AiChartSettings settings;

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

class _FakeAiGenerator implements ChartSpecGenerator {
  @override
  Future<AiChartGenerationResult> generate({
    required String prompt,
    required List<ChartMetricDefinition> catalog,
    required Map<String, int> availableRecordCountsByMetric,
    required AiChartSettings settings,
  }) async {
    return AiChartGenerationResult(
      widgets: const <ChartWidgetSpec>[
        ChartWidgetSpec(
          id: 'gen_1',
          title: 'Zonas de FC (IA)',
          chartType: ChartVisualType.donut,
          metricKey: 'hr_zones',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.count,
          granularity: ChartGranularity.category,
          span: ChartLayoutSpan.half,
          createdByAi: true,
          aiRationale: 'Gerado sob medida para cardio.',
        ),
        ChartWidgetSpec(
          id: 'gen_2',
          title: 'SpO2 Diário (IA)',
          chartType: ChartVisualType.line,
          metricKey: 'oxygen_saturation',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.avg,
          granularity: ChartGranularity.daily,
          span: ChartLayoutSpan.full,
          createdByAi: true,
        ),
      ],
      suggestedDashboardName: 'Painel Cardio IA',
      assistantSummary: '2 gráficos gerados para análise de cardio e oxigênio.',
      modelUsed: 'gemini-3.8-flash',
      rawJson: '{"widgets": []}',
    );
  }
}

class _FakePermGateway implements HealthPermissionGateway {
  @override
  Future<HealthConnectAvailability> checkAvailability() async =>
      HealthConnectAvailability.available;

  @override
  Future<Set<HealthMetricType>> getGrantedReadMetrics(
    Set<HealthMetricType> metrics,
  ) async => metrics;

  @override
  Future<bool> hasReadPermissions(Set<HealthMetricType> metrics) async => true;

  @override
  Future<void> openInstallHealthConnect() async {}

  @override
  Future<bool> requestBackgroundAndHistoryPermissions() async => true;

  @override
  Future<bool> requestReadPermissions(Set<HealthMetricType> metrics) async =>
      true;
}

class _RichHealthSource implements HealthDataSource {
  @override
  HealthDataSourceType get sourceType => HealthDataSourceType.healthConnect;

  @override
  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    final now = DateTime.now().toUtc();
    return <HealthRecord>[
      HealthRecord(
        id: 'st1',
        metricType: HealthMetricType.steps,
        value: 4200,
        unit: 'count',
        startTime: now.subtract(const Duration(hours: 6)),
        endTime: now.subtract(const Duration(hours: 5)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'st2',
        metricType: HealthMetricType.steps,
        value: 3300,
        unit: 'count',
        startTime: now.subtract(const Duration(hours: 2)),
        endTime: now.subtract(const Duration(hours: 1)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'hr1',
        metricType: HealthMetricType.heartRate,
        value: 68,
        unit: 'bpm',
        startTime: now.subtract(const Duration(days: 2)),
        endTime: now.subtract(const Duration(days: 2)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'hr2',
        metricType: HealthMetricType.heartRate,
        value: 112,
        unit: 'bpm',
        startTime: now.subtract(const Duration(days: 1)),
        endTime: now.subtract(const Duration(days: 1)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'sl1',
        metricType: HealthMetricType.sleepStage,
        value: 420,
        unit: 'min',
        startTime: now.subtract(const Duration(days: 1)),
        endTime: now.subtract(const Duration(days: 1)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'str1',
        metricType: HealthMetricType.stress,
        value: 34,
        unit: 'score',
        startTime: now.subtract(const Duration(hours: 3)),
        endTime: now.subtract(const Duration(hours: 3)),
        source: HealthDataSourceType.healthConnect,
      ),
      HealthRecord(
        id: 'sp1',
        metricType: HealthMetricType.oxygenSaturation,
        value: 97,
        unit: '%',
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 4)),
        source: HealthDataSourceType.healthConnect,
      ),
    ];
  }
}

class _NoopConfigStore implements SyncConfigStore {
  SyncConfiguration _c = SyncConfiguration.defaults();

  @override
  Future<SyncConfiguration> load() async => _c;

  @override
  Future<void> save(SyncConfiguration config) async => _c = config;
}

class _NoopHistoryStore implements SyncHistoryStore {
  @override
  Future<void> clear() async {}

  @override
  Future<List<SyncRunResult>> loadHistory() async => const <SyncRunResult>[];

  @override
  Future<void> append(SyncRunResult result) async {}
}

class _NoopAuth implements CloudAuthenticator {
  @override
  Future<String> getAccessToken({required bool interactive}) async => '';

  @override
  Future<CloudAccount?> getCurrentAccount() async => null;

  @override
  Future<bool> hasDriveWritePermission() async => false;

  @override
  Future<void> invalidateAccessToken(String accessToken) async {}

  @override
  Future<CloudAccount> requestDrivePermissions() async =>
      const CloudAccount(email: '', displayName: '');

  @override
  Future<CloudAccount> signIn() async =>
      const CloudAccount(email: '', displayName: '');

  @override
  Future<CloudAccount?> signInSilently() async => null;

  @override
  Future<void> signOut() async {}
}

class _NoopUploader implements CloudUploader {
  @override
  Future<String> ensureFolder(
    String folderName, {
    required String accessToken,
  }) async => '';

  @override
  Future<UploadedCloudFile> uploadFile({
    required String folderId,
    required SerializedReport report,
    required String accessToken,
  }) async => const UploadedCloudFile(fileId: '', fileName: '');
}

class _NoopScheduler implements BackgroundSyncScheduler {
  @override
  Future<void> cancelPeriodicSync() async {}

  @override
  Future<void> schedulePeriodicSync({
    required Duration frequency,
    required bool wifiOnly,
  }) async {}
}

(DashboardController, CustomChartsController) _createControllers({
  AiChartSettings? aiSettings,
}) {
  final bundleBuilder = ReportBundleBuilder(
    serializers: const <ReportSerializer>[
      JsonReportSerializer(),
      CsvReportSerializer(),
    ],
    summaryCalculator: const HealthSummaryCalculator(),
  );
  final collectUseCase = CollectHealthDataUseCase(
    sources: <HealthDataSource>[_RichHealthSource()],
    deduplicator: const HealthRecordDeduplicator(),
    bundleBuilder: bundleBuilder,
  );
  final configStore = _NoopConfigStore();
  final historyStore = _NoopHistoryStore();
  final auth = _NoopAuth();
  final deps = AppDependencies(
    permissionGateway: _FakePermGateway(),
    configStore: configStore,
    historyStore: historyStore,
    importedRecordStore: InMemoryImportedRecordStore(),
    authenticator: auth,
    uploader: _NoopUploader(),
    scheduler: _NoopScheduler(),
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
      uploader: _NoopUploader(),
    ),
    configureAutoSyncUseCase: ConfigureAutoSyncUseCase(
      configStore: configStore,
      scheduler: _NoopScheduler(),
    ),
    bundleBuilder: bundleBuilder,
    pickExportFiles: () async => const [],
    customDashboardStore: _MemDashboardStore(),
    aiChartSettingsStore: _MemAiSettingsStore(initial: aiSettings),
    chartSpecGenerator: _FakeAiGenerator(),
  );
  final dashboard = deps.createDashboardController();
  final charts = deps.createCustomChartsController(dashboard);
  return (dashboard, charts);
}

void main() {
  testWidgets(
    'CustomChartsPage renders default widgets, configures Gemini, generates preview, and creates new tab',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final (dashboard, charts) = _createControllers();
      addTearDown(charts.dispose);
      addTearDown(dashboard.dispose);

      await dashboard.initialize();
      await charts.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          home: Scaffold(body: CustomChartsPage(controller: charts)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Painel Principal'), findsOneWidget);
      expect(find.text('Passos vs Meta Diária'), findsOneWidget);
      expect(find.text('Configurar Gemini'), findsOneWidget);

      // Configure Gemini API key locally via sheet
      await tester.tap(find.text('Configurar Gemini'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('gemini_api_key_field')),
        'fake-widget-key',
      );
      await tester.tap(find.byKey(const Key('save_gemini_settings_button')));
      await tester.pumpAndSettle();
      expect(find.text('Gemini ativo'), findsOneWidget);

      // Prompt Gemini and verify preview sheet + create new tab
      await tester.enterText(
        find.byKey(const Key('ai_chart_prompt_field')),
        'Quero painel de cardio e oxigênio',
      );
      await tester.tap(find.byKey(const Key('generate_ai_chart_button')));
      await tester.pumpAndSettle();

      expect(find.text('Prévia gerada pela IA'), findsOneWidget);
      expect(find.text('Zonas de FC (IA)'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('ai_preview_create_new_tab_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Painel Cardio IA'), findsOneWidget);
      expect(find.text('Zonas de FC (IA)'), findsOneWidget);
    },
  );

  testWidgets('Manual ChartBuilderSheet validates JSON and adds chart widget', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final (dashboard, charts) = _createControllers(
      aiSettings: const AiChartSettings(apiKey: 'configured'),
    );
    addTearDown(charts.dispose);
    addTearDown(dashboard.dispose);

    await dashboard.initialize();
    await charts.initialize();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: CustomChartsPage(controller: charts)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_manual_chart_builder_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('JSON'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('chart_builder_json_field')),
      '{"title":"SpO2 KPI","chart_type":"kpi","metric_key":"oxygen_saturation","time_range":"last_7d","aggregation":"avg","granularity":"daily","span":1}',
    );
    await tester.tap(find.byKey(const Key('chart_builder_apply_json_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chart_builder_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('SpO2 KPI'), findsOneWidget);
  });

  testWidgets(
    'Card actions reorder, toggle span, edit visually, delete, and manage tabs',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 2000);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final (dashboard, charts) = _createControllers(
        aiSettings: const AiChartSettings(apiKey: 'configured'),
      );
      addTearDown(charts.dispose);
      addTearDown(dashboard.dispose);

      await dashboard.initialize();
      await charts.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: CustomChartsPage(controller: charts)),
        ),
      );
      await tester.pumpAndSettle();

      // Quick chart type change & period change via controller
      final initialFirst = charts.resolvedCharts.first.spec;
      await charts.updateWidget(
        initialFirst.copyWith(timeRange: ChartTimeRange.last90Days),
      );
      await charts.moveWidget(initialFirst.id, 1);
      await charts.createDashboard(name: 'Extra');
      await charts.renameActiveDashboard('Extra Renomeada');
      await charts.deleteActiveDashboard();
      await charts.clearAiApiKey();
      await tester.pumpAndSettle();

      expect(charts.aiSettings.isConfigured, isFalse);
      expect(find.text('Painel Principal'), findsOneWidget);

      // Open builder sheet in Visual mode, verify invalid JSON banner, then switch back
      await tester.tap(
        find.byKey(const Key('open_manual_chart_builder_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('chart_builder_title_field')),
        'Passos Custom',
      );
      await tester.tap(find.text('Linha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('JSON'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('chart_builder_json_field')),
        '{invalid json',
      );
      await tester.tap(
        find.byKey(const Key('chart_builder_apply_json_button')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('JSON malformado'), findsOneWidget);

      // Fix JSON and save
      await tester.enterText(
        find.byKey(const Key('chart_builder_json_field')),
        '{"title":"Passos Custom JSON","chart_type":"area","metric_key":"steps","time_range":"last_7d","aggregation":"sum","granularity":"daily","span":2}',
      );
      await tester.tap(
        find.byKey(const Key('chart_builder_apply_json_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chart_builder_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Passos Custom JSON'), findsOneWidget);

      // Create a new tab via dialog
      await tester.tap(find.byKey(const Key('add_dashboard_tab_chip')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('dashboard_tab_name_field')),
        'Treinos',
      );
      await tester.tap(find.byKey(const Key('dashboard_tab_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Treinos'), findsOneWidget);
      expect(find.text('Nenhum gráfico nesta aba ainda'), findsOneWidget);
    },
  );
}
