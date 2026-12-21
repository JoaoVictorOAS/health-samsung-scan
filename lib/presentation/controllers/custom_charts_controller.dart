import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:health_samsung_scan/application/services/chart_data_resolver.dart';
import 'package:health_samsung_scan/application/services/chart_spec_json_codec.dart';
import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/generate_chart_with_ai_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/manage_custom_dashboards_use_case.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/ai_chart_settings_store.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';

class CustomChartsController extends ChangeNotifier {
  CustomChartsController({
    required this._dashboardController,
    required this._collectUseCase,
    required this._manageDashboardsUseCase,
    required this._generateWithAiUseCase,
    required this._aiSettingsStore,
    HealthChartMetricRegistry registry = const HealthChartMetricRegistry(),
    this._resolver = const ChartDataResolver(),
    ChartSpecJsonCodec? codec,
    this._deduplicator = const HealthRecordDeduplicator(),
  }) : _registry = registry,
       _codec = codec ?? ChartSpecJsonCodec(registry: registry) {
    _dashboardController.addListener(_onDashboardChanged);
  }

  final DashboardController _dashboardController;
  final CollectHealthDataUseCase _collectUseCase;
  final ManageCustomDashboardsUseCase _manageDashboardsUseCase;
  final GenerateChartWithAiUseCase _generateWithAiUseCase;
  final AiChartSettingsStore _aiSettingsStore;
  final HealthChartMetricRegistry _registry;
  final ChartDataResolver _resolver;
  final ChartSpecJsonCodec _codec;
  final HealthRecordDeduplicator _deduplicator;

  List<CustomDashboardTab> _dashboards = const <CustomDashboardTab>[];
  int _activeDashboardIndex = 0;
  AiChartSettings _aiSettings = const AiChartSettings();
  bool _isInitializing = false;
  bool _isGeneratingAi = false;
  bool _isLoadingExtendedWindow = false;
  List<HealthRecord> _extendedRecords = const <HealthRecord>[];
  int _extendedLoadedLookbackDays = 0;
  Set<HealthMetricType> _extendedLoadedMetrics = const <HealthMetricType>{};
  List<ResolvedChartData> _resolvedCharts = const <ResolvedChartData>[];
  String? _statusMessage;
  String? _errorMessage;
  bool _disposed = false;

  HealthChartMetricRegistry get registry => _registry;
  ChartSpecJsonCodec get codec => _codec;
  List<CustomDashboardTab> get dashboards => _dashboards;
  int get activeDashboardIndex => _activeDashboardIndex;
  CustomDashboardTab? get activeDashboard =>
      _dashboards.isEmpty || _activeDashboardIndex >= _dashboards.length
      ? null
      : _dashboards[_activeDashboardIndex];
  AiChartSettings get aiSettings => _aiSettings;
  bool get isInitializing => _isInitializing;
  bool get isGeneratingAi => _isGeneratingAi;
  bool get isLoadingExtendedWindow => _isLoadingExtendedWindow;
  List<ResolvedChartData> get resolvedCharts => _resolvedCharts;
  String? get statusMessage => _statusMessage;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    _isInitializing = true;
    _clearFeedback();
    _safeNotify();

    try {
      _aiSettings = await _aiSettingsStore.load();
      _dashboards = await _manageDashboardsUseCase.loadOrInitialize();
      _activeDashboardIndex = 0;
      _recomputeResolvedCharts();
      unawaited(_ensureExtendedWindowLoaded());
    } catch (error) {
      _errorMessage = 'Erro ao carregar gráficos customizados: $error';
    } finally {
      _isInitializing = false;
      _safeNotify();
    }
  }

  void selectDashboard(int index) {
    if (index < 0 || index >= _dashboards.length) {
      return;
    }
    if (_activeDashboardIndex == index) {
      return;
    }
    _activeDashboardIndex = index;
    _clearFeedback();
    _recomputeResolvedCharts();
    _safeNotify();
    unawaited(_ensureExtendedWindowLoaded());
  }

  Future<void> createDashboard({
    required String name,
    String? description,
    List<ChartWidgetSpec> initialWidgets = const <ChartWidgetSpec>[],
  }) async {
    _clearFeedback();
    try {
      _dashboards = await _manageDashboardsUseCase.createDashboard(
        name: name,
        description: description,
        initialWidgets: initialWidgets,
      );
      _activeDashboardIndex = _dashboards.length - 1;
      _statusMessage = 'Aba "$name" criada.';
      _recomputeResolvedCharts();
      _safeNotify();
      unawaited(_ensureExtendedWindowLoaded());
    } on AppException catch (error) {
      _errorMessage = error.message;
      _safeNotify();
    }
  }

  Future<void> renameActiveDashboard(String name) async {
    final current = activeDashboard;
    if (current == null) return;
    _clearFeedback();
    try {
      _dashboards = await _manageDashboardsUseCase.renameDashboard(
        dashboardId: current.id,
        name: name,
      );
      _statusMessage = 'Aba renomeada para "$name".';
      _safeNotify();
    } on AppException catch (error) {
      _errorMessage = error.message;
      _safeNotify();
    }
  }

  Future<void> deleteActiveDashboard() async {
    final current = activeDashboard;
    if (current == null) return;
    _clearFeedback();
    try {
      _dashboards = await _manageDashboardsUseCase.deleteDashboard(current.id);
      if (_activeDashboardIndex >= _dashboards.length) {
        _activeDashboardIndex = _dashboards.length - 1;
      }
      _statusMessage = 'Aba "${current.name}" removida.';
      _recomputeResolvedCharts();
      _safeNotify();
    } on AppException catch (error) {
      _errorMessage = error.message;
      _safeNotify();
    }
  }

  Future<void> addWidgetsToActiveDashboard(
    List<ChartWidgetSpec> widgets,
  ) async {
    final current = activeDashboard;
    if (current == null || widgets.isEmpty) return;
    _clearFeedback();
    try {
      _dashboards = await _manageDashboardsUseCase.addWidgets(
        dashboardId: current.id,
        widgets: widgets,
      );
      _statusMessage = widgets.length == 1
          ? 'Gráfico adicionado à aba "${current.name}".'
          : '${widgets.length} gráficos adicionados à aba "${current.name}".';
      _recomputeResolvedCharts();
      _safeNotify();
      unawaited(_ensureExtendedWindowLoaded());
    } on AppException catch (error) {
      _errorMessage = error.message;
      _safeNotify();
    }
  }

  Future<void> updateWidget(ChartWidgetSpec widget) async {
    final current = activeDashboard;
    if (current == null) return;
    _clearFeedback();
    try {
      _dashboards = await _manageDashboardsUseCase.updateWidget(
        dashboardId: current.id,
        widget: widget,
      );
      _recomputeResolvedCharts();
      _safeNotify();
      unawaited(_ensureExtendedWindowLoaded());
    } on AppException catch (error) {
      _errorMessage = error.message;
      _safeNotify();
    }
  }

  Future<void> deleteWidget(String widgetId) async {
    final current = activeDashboard;
    if (current == null) return;
    _clearFeedback();
    try {
      _dashboards = await _manageDashboardsUseCase.deleteWidget(
        dashboardId: current.id,
        widgetId: widgetId,
      );
      _recomputeResolvedCharts();
      _statusMessage = 'Gráfico removido.';
      _safeNotify();
    } on AppException catch (error) {
      _errorMessage = error.message;
      _safeNotify();
    }
  }

  Future<void> moveWidget(String widgetId, int delta) async {
    final current = activeDashboard;
    if (current == null) return;
    _dashboards = await _manageDashboardsUseCase.reorderWidget(
      dashboardId: current.id,
      widgetId: widgetId,
      delta: delta,
    );
    _recomputeResolvedCharts();
    _safeNotify();
  }

  Future<void> saveAiSettings(AiChartSettings settings) async {
    _clearFeedback();
    await _aiSettingsStore.save(settings);
    _aiSettings = settings;
    _statusMessage = settings.isConfigured
        ? 'Configurações do Gemini salvas localmente.'
        : 'Chave da API Gemini removida.';
    _safeNotify();
  }

  Future<void> clearAiApiKey() async {
    _clearFeedback();
    await _aiSettingsStore.clearApiKey();
    _aiSettings = await _aiSettingsStore.load();
    _statusMessage = 'Chave da API Gemini removida deste aparelho.';
    _safeNotify();
  }

  Future<AiChartGenerationResult?> generateChartsWithAi(String prompt) async {
    _isGeneratingAi = true;
    _clearFeedback();
    _safeNotify();

    try {
      final result = await _generateWithAiUseCase.execute(
        prompt: prompt,
        availableRecords: _mergedRecords(),
        settings: _aiSettings,
      );
      return result;
    } on AppException catch (error) {
      _errorMessage = error.message;
      return null;
    } catch (error) {
      _errorMessage = 'Erro inesperado ao gerar gráfico com IA: $error';
      return null;
    } finally {
      _isGeneratingAi = false;
      _safeNotify();
    }
  }

  ResolvedChartData resolvePreview(ChartWidgetSpec spec) {
    return _resolver.resolve(spec: spec, records: _mergedRecords());
  }

  void clearMessages() {
    _clearFeedback();
    _safeNotify();
  }

  void _onDashboardChanged() {
    if (_disposed) return;
    _recomputeResolvedCharts();
    _safeNotify();
    unawaited(_ensureExtendedWindowLoaded());
  }

  Future<void> _ensureExtendedWindowLoaded() async {
    final tab = activeDashboard;
    if (tab == null || tab.widgets.isEmpty || _isLoadingExtendedWindow) {
      return;
    }

    var requiredDays = 0;
    final requiredMetrics = <HealthMetricType>{};
    for (final widget in tab.widgets) {
      if (widget.timeRange.lookbackDays > requiredDays) {
        requiredDays = widget.timeRange.lookbackDays;
      }
      requiredMetrics.addAll(_registry.requiredHealthMetricsFor(widget));
    }

    final baseDays = _dashboardController.config.lookbackDays;
    final needsExtendedFetch =
        requiredDays > baseDays &&
        (requiredDays > _extendedLoadedLookbackDays ||
            requiredMetrics.any((m) => !_extendedLoadedMetrics.contains(m)));
    if (!needsExtendedFetch ||
        (!_dashboardController.hasHealthPermissions &&
            _dashboardController.importedRecordCount == 0)) {
      return;
    }

    _isLoadingExtendedWindow = true;
    _safeNotify();
    try {
      final now = DateTime.now().toUtc();
      final start = now.subtract(Duration(days: requiredDays));
      final bundle = await _collectUseCase.execute(
        startTime: start,
        endTime: now,
        metrics: requiredMetrics,
      );
      _extendedRecords = bundle.records;
      _extendedLoadedLookbackDays = requiredDays;
      _extendedLoadedMetrics = Set<HealthMetricType>.unmodifiable(
        requiredMetrics,
      );
      _recomputeResolvedCharts();
    } catch (_) {
      // Preserve base dashboard window data if extended read fails.
    } finally {
      _isLoadingExtendedWindow = false;
      _safeNotify();
    }
  }

  List<HealthRecord> _mergedRecords() {
    final baseRecords =
        _dashboardController.latestBundle?.records ?? const <HealthRecord>[];
    if (_extendedRecords.isEmpty) {
      return baseRecords;
    }
    return _deduplicator.deduplicate(<HealthRecord>[
      ...baseRecords,
      ..._extendedRecords,
    ]);
  }

  void _recomputeResolvedCharts() {
    final tab = activeDashboard;
    if (tab == null) {
      _resolvedCharts = const <ResolvedChartData>[];
      return;
    }
    final records = _mergedRecords();
    final ordered = List<ChartWidgetSpec>.from(tab.widgets)
      ..sort((a, b) => a.order.compareTo(b.order));
    _resolvedCharts = ordered
        .map((spec) => _resolver.resolve(spec: spec, records: records))
        .toList(growable: false);
  }

  void _clearFeedback() {
    _statusMessage = null;
    _errorMessage = null;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _dashboardController.removeListener(_onDashboardChanged);
    super.dispose();
  }
}
