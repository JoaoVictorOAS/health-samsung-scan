import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/configure_auto_sync_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/import_samsung_export_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/sync_health_to_cloud_use_case.dart';
import 'package:health_samsung_scan/di/app_dependencies.dart';
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/domain/ports/imported_health_record_store.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';

class DashboardController extends ChangeNotifier {
  DashboardController({
    required this._permissionGateway,
    required this._configStore,
    required this._historyStore,
    required this._importedRecordStore,
    required this._authenticator,
    required this._collectUseCase,
    required this._importUseCase,
    required this._syncUseCase,
    required this._configureAutoSyncUseCase,
    required this._bundleBuilder,
    required this._pickExportFiles,
  });

  final HealthPermissionGateway _permissionGateway;
  final SyncConfigStore _configStore;
  final SyncHistoryStore _historyStore;
  final ImportedHealthRecordStore _importedRecordStore;
  final CloudAuthenticator _authenticator;
  final CollectHealthDataUseCase _collectUseCase;
  final ImportSamsungExportUseCase _importUseCase;
  final SyncHealthToCloudUseCase _syncUseCase;
  final ConfigureAutoSyncUseCase _configureAutoSyncUseCase;
  final ReportBundleBuilder _bundleBuilder;
  final PickExportFilesCallback _pickExportFiles;

  bool _isLoading = false;
  bool _isSyncing = false;
  bool _isImporting = false;
  bool _isRefreshingSilently = false;
  bool _liveMonitoringDesired = false;
  Duration _liveMonitoringInterval = const Duration(seconds: 30);
  Timer? _liveMonitoringTimer;
  HealthConnectAvailability _healthConnectAvailability =
      HealthConnectAvailability.unavailable;
  Set<HealthMetricType> _grantedHealthMetrics = const <HealthMetricType>{};
  bool _hasHealthPermissions = false;
  CloudAccount? _cloudAccount;
  SyncConfiguration _config = SyncConfiguration.defaults();
  HealthReportBundle? _latestBundle;
  ImportExportResult? _lastImportResult;
  List<SyncRunResult> _history = const <SyncRunResult>[];
  String? _statusMessage;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  bool get isImporting => _isImporting;
  bool get isLiveMonitoringEnabled => _liveMonitoringDesired;
  HealthConnectAvailability get healthConnectAvailability =>
      _healthConnectAvailability;
  Set<HealthMetricType> get grantedHealthMetrics => _grantedHealthMetrics;
  bool get hasHealthPermissions => _hasHealthPermissions;
  bool get hasHeartRatePermission =>
      _grantedHealthMetrics.contains(HealthMetricType.heartRate);
  bool get hasWeightPermission =>
      _grantedHealthMetrics.contains(HealthMetricType.weight);
  bool get hasHeightPermission =>
      _grantedHealthMetrics.contains(HealthMetricType.height);
  bool get hasBodyMetricsPermission =>
      hasWeightPermission && hasHeightPermission;
  CloudAccount? get cloudAccount => _cloudAccount;
  bool get hasDriveWritePermission =>
      _cloudAccount?.hasDrivePermission ?? false;
  SyncConfiguration get config => _config;
  HealthReportBundle? get latestBundle => _latestBundle;
  ImportExportResult? get lastImportResult => _lastImportResult;
  int get importedRecordCount => _importedRecordStore.records.length;
  List<SyncRunResult> get history => _history;
  String? get statusMessage => _statusMessage;
  String? get errorMessage => _errorMessage;

  List<double> get heartRateSeries {
    final bundle = _latestBundle;
    if (bundle == null || bundle.records.isEmpty) {
      return const <double>[];
    }
    final validHr = bundle.records
        .where(
          (r) =>
              r.metricType == HealthMetricType.heartRate &&
              r.value.isFinite &&
              r.value > 0,
        )
        .toList();
    if (validHr.isEmpty) {
      return const <double>[];
    }
    final measured = validHr
        .where((r) => r.metadata['heart_rate_kind'] != 'resting')
        .toList();
    final target = measured.isNotEmpty ? measured : validHr;
    target.sort((a, b) => a.startTime.compareTo(b.startTime));
    return target.map((r) => r.value).toList();
  }

  Future<void> initialize() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      _config = await _configStore.load();
      _history = await _historyStore.loadHistory();
      await _refreshHealthPermissionState();
      await _tryRestoreCloudAccount();

      if (_hasHealthPermissions || importedRecordCount > 0) {
        await _collectCurrentWindow();
      }
    } catch (error) {
      _errorMessage = 'Erro ao inicializar dados: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _refreshHealthPermissionState() async {
    _healthConnectAvailability = await _permissionGateway.checkAvailability();
    if (_healthConnectAvailability == HealthConnectAvailability.available) {
      _grantedHealthMetrics = Set<HealthMetricType>.unmodifiable(
        await _permissionGateway.getGrantedReadMetrics(_config.enabledMetrics),
      );
      _hasHealthPermissions = _grantedHealthMetrics.isNotEmpty;
    } else {
      _grantedHealthMetrics = const <HealthMetricType>{};
      _hasHealthPermissions = false;
    }
  }

  Future<void> _tryRestoreCloudAccount() async {
    try {
      _cloudAccount = await _authenticator.signInSilently();
    } on AppException {
      _cloudAccount = null;
    }
  }

  Future<void> requestHealthPermissions() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      final granted = await _permissionGateway.requestReadPermissions(
        _config.enabledMetrics,
      );
      if (granted) {
        await _permissionGateway.requestBackgroundAndHistoryPermissions();
      }
      await _refreshHealthPermissionState();
      if (_hasHealthPermissions) {
        await _collectCurrentWindow();
        _statusMessage = 'Permissões do Health Connect concedidas.';
      } else {
        _errorMessage = 'Conceda acesso de leitura no Health Connect para ler os dados da pulseira.';
      }
    } on AppException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> requestHeartRatePermission() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      await _permissionGateway.requestReadPermissions(const <HealthMetricType>{
        HealthMetricType.heartRate,
      });
      await _refreshHealthPermissionState();
      if (hasHeartRatePermission) {
        await _collectCurrentWindow();
        _statusMessage = 'Permissão de batimentos cardíacos concedida.';
      } else {
        _errorMessage = 'Autorize "Frequência cardíaca" no Health Connect para monitorar os batimentos.';
      }
    } on AppException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> requestBodyMetricsPermission() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      await _permissionGateway.requestReadPermissions(const <HealthMetricType>{
        HealthMetricType.weight,
        HealthMetricType.height,
        HealthMetricType.bodyFat,
      });
      await _refreshHealthPermissionState();
      if (hasWeightPermission || hasHeightPermission) {
        await _collectCurrentWindow();
        _statusMessage = 'Permissões de peso e altura concedidas.';
      } else {
        _errorMessage = 'Autorize "Peso" e "Altura" no Health Connect para ler os dados corporais.';
      }
    } on AppException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> openInstallHealthConnect() async {
    _clearFeedback();
    try {
      await _permissionGateway.openInstallHealthConnect();
    } on AppException catch (error) {
      _errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> refreshHealthData() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      await _refreshHealthPermissionState();
      await _collectCurrentWindow();
      final count = _latestBundle?.records.length ?? 0;
      _statusMessage = '$count registro(s) carregado(s) para o período.';
    } catch (error) {
      _errorMessage = 'Falha ao atualizar leitura: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshOnAppResume() async {
    if (_isLoading || _isSyncing || _isRefreshingSilently) {
      return;
    }
    _isRefreshingSilently = true;
    try {
      await _refreshHealthPermissionState();
      if (_hasHealthPermissions || importedRecordCount > 0) {
        await _collectCurrentWindow();
      }
    } catch (_) {
      // Silent refresh preserves current dashboard state and feedback banners.
    } finally {
      _isRefreshingSilently = false;
      notifyListeners();
    }
  }

  void toggleLiveMonitoring({Duration interval = const Duration(seconds: 30)}) {
    _liveMonitoringInterval = interval;
    _liveMonitoringDesired = !_liveMonitoringDesired;
    if (_liveMonitoringDesired) {
      _startLiveTimer();
      unawaited(refreshOnAppResume());
    } else {
      _cancelLiveTimer();
    }
    notifyListeners();
  }

  void pauseLiveMonitoring() {
    _cancelLiveTimer();
  }

  void resumeLiveMonitoring() {
    if (_liveMonitoringDesired && _liveMonitoringTimer == null) {
      _startLiveTimer();
    }
  }

  void _startLiveTimer() {
    _cancelLiveTimer();
    _liveMonitoringTimer = Timer.periodic(_liveMonitoringInterval, (_) {
      unawaited(refreshOnAppResume());
    });
  }

  void _cancelLiveTimer() {
    _liveMonitoringTimer?.cancel();
    _liveMonitoringTimer = null;
  }

  Future<void> _collectCurrentWindow() async {
    final now = DateTime.now().toUtc();
    final start = now.subtract(Duration(days: _config.lookbackDays));
    _latestBundle = await _collectUseCase.execute(
      startTime: start,
      endTime: now,
      metrics: _config.enabledMetrics,
    );
  }

  Future<void> pickAndImportSamsungFiles() async {
    _clearFeedback();
    try {
      final files = await _pickExportFiles();
      if (files.isEmpty) {
        return;
      }
      await importSamsungFiles(files);
    } catch (error) {
      _errorMessage = 'Não foi possível abrir os arquivos selecionados: $error';
      notifyListeners();
    }
  }

  Future<void> importSamsungFiles(List<ExportInputFile> files) async {
    _isImporting = true;
    _clearFeedback();
    notifyListeners();

    try {
      final result = await _importUseCase.execute(files);
      _lastImportResult = result;
      await _collectCurrentWindow();
      _statusMessage =
          '${result.bundle.records.length} registro(s) importado(s) de ${result.parsedFiles.length} arquivo(s).';
    } on AppException catch (error) {
      _errorMessage = error.message;
    } catch (error) {
      _errorMessage = 'Falha ao importar exportação Samsung Health: $error';
    } finally {
      _isImporting = false;
      notifyListeners();
    }
  }

  Future<void> connectGoogleDrive() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      _cloudAccount = await _authenticator.signIn();
      _statusMessage =
          'Conectado como ${_cloudAccount!.preferredLabel} com permissão para salvar no Google Drive.';
    } on AppException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> requestDrivePermissions() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      _cloudAccount = await _authenticator.requestDrivePermissions();
      _statusMessage =
          'Permissão para salvar arquivos no Google Drive concedida (${_cloudAccount!.preferredLabel}).';
    } on AppException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> disconnectGoogleDrive() async {
    _isLoading = true;
    _clearFeedback();
    notifyListeners();

    try {
      await _authenticator.signOut();
      _cloudAccount = null;
      _statusMessage = 'Conta do Google Drive desconectada.';
    } catch (error) {
      _errorMessage = 'Erro ao desconectar conta: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<SyncRunResult> syncNow({
    HealthReportBundle? bundleOverride,
    String trigger = 'manual',
  }) async {
    _isSyncing = true;
    _clearFeedback();
    notifyListeners();

    try {
      final result = await _syncUseCase.execute(
        trigger: trigger,
        isBackground: false,
        configOverride: _config,
        bundleOverride: bundleOverride,
      );
      _config = await _configStore.load();
      _history = await _historyStore.loadHistory();
      _cloudAccount = await _authenticator.getCurrentAccount();

      if (result.status == SyncRunStatus.failed) {
        _errorMessage = result.message;
      } else {
        _statusMessage = result.message;
      }
      return result;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> updateConfiguration(SyncConfiguration updated) async {
    _clearFeedback();
    try {
      _config = await _configureAutoSyncUseCase.execute(updated);
      _statusMessage = _config.autoSyncEnabled
          ? 'Automação salva (a cada ${_config.intervalHours}h para "${_config.driveFolderName}").'
          : 'Configurações salvas (sincronização automática desativada).';
      await _refreshHealthPermissionState();
      await _collectCurrentWindow();
    } on AppException catch (error) {
      _errorMessage = error.message;
    } catch (error) {
      _errorMessage = 'Erro ao salvar automação: $error';
    } finally {
      notifyListeners();
    }
  }

  Future<void> clearHistory() async {
    _clearFeedback();
    await _historyStore.clear();
    _history = const <SyncRunResult>[];
    _statusMessage = 'Histórico limpo.';
    notifyListeners();
  }

  List<SerializedReport> previewCurrentReports() {
    final bundle = _latestBundle;
    if (bundle == null || bundle.isEmpty || !_config.hasAnyExportFormat) {
      return const <SerializedReport>[];
    }
    return _bundleBuilder.serializeBundle(bundle, _config);
  }

  void clearMessages() {
    _clearFeedback();
    notifyListeners();
  }

  void _clearFeedback() {
    _statusMessage = null;
    _errorMessage = null;
  }

  @override
  void dispose() {
    _cancelLiveTimer();
    super.dispose();
  }
}
