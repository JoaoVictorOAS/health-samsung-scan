import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/use_cases/collect_health_data_use_case.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/domain/ports/cloud_uploader.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';

class SyncHealthToCloudUseCase {
  SyncHealthToCloudUseCase({
    required this._configStore,
    required this._historyStore,
    required this._collectUseCase,
    required this._bundleBuilder,
    required this._authenticator,
    required this._uploader,
  });

  final SyncConfigStore _configStore;
  final SyncHistoryStore _historyStore;
  final CollectHealthDataUseCase _collectUseCase;
  final ReportBundleBuilder _bundleBuilder;
  final CloudAuthenticator _authenticator;
  final CloudUploader _uploader;

  Future<SyncRunResult> execute({
    required String trigger,
    required bool isBackground,
    SyncConfiguration? configOverride,
    HealthReportBundle? bundleOverride,
  }) async {
    final now = DateTime.now().toUtc();
    final runId = 'sync_${now.millisecondsSinceEpoch}';
    final config = configOverride ?? await _configStore.load();

    if (!config.hasAnyExportFormat) {
      return _recordResult(
        SyncRunResult(
          runId: runId,
          executedAt: now,
          status: SyncRunStatus.failed,
          trigger: trigger,
          recordCount: 0,
          uploadedFiles: const <String>[],
          sourcesUsed: const <String>[],
          message: 'Selecione ao menos um formato de relatório (JSON ou CSV).',
        ),
      );
    }

    try {
      final bundle = await _resolveBundle(bundleOverride, config, now);
      if (bundle.isEmpty) {
        return await _recordResult(
          SyncRunResult(
            runId: runId,
            executedAt: now,
            status: SyncRunStatus.skipped,
            trigger: trigger,
            recordCount: 0,
            uploadedFiles: const <String>[],
            sourcesUsed: const <String>[],
            message: 'Nenhum registro encontrado no período configurado.',
          ),
        );
      }

      final reports = _bundleBuilder.serializeBundle(bundle, config);
      final uploadedNames = await _uploadWithAuthRetry(
        config: config,
        reports: reports,
        isBackground: isBackground,
      );

      await _configStore.save(config.copyWith(lastSyncAt: now));
      final sourceLabels = bundle.sources.map((s) => s.displayLabel).toList();
      final status = bundle.warnings.isEmpty
          ? SyncRunStatus.success
          : SyncRunStatus.partialSuccess;
      final summaryMessage = bundle.warnings.isEmpty
          ? '${uploadedNames.length} arquivo(s) enviado(s) para "${config.driveFolderName}".'
          : 'Enviado com avisos: ${bundle.warnings.join('; ')}';

      return await _recordResult(
        SyncRunResult(
          runId: runId,
          executedAt: now,
          status: status,
          trigger: trigger,
          recordCount: bundle.records.length,
          uploadedFiles: uploadedNames,
          sourcesUsed: sourceLabels,
          message: summaryMessage,
        ),
      );
    } on AppException catch (error) {
      return _recordResult(
        SyncRunResult(
          runId: runId,
          executedAt: now,
          status: SyncRunStatus.failed,
          trigger: trigger,
          recordCount: 0,
          uploadedFiles: const <String>[],
          sourcesUsed: const <String>[],
          message: error.message,
        ),
      );
    } catch (error) {
      return _recordResult(
        SyncRunResult(
          runId: runId,
          executedAt: now,
          status: SyncRunStatus.failed,
          trigger: trigger,
          recordCount: 0,
          uploadedFiles: const <String>[],
          sourcesUsed: const <String>[],
          message: 'Erro inesperado durante a sincronização: $error',
        ),
      );
    }
  }

  Future<List<String>> _uploadWithAuthRetry({
    required SyncConfiguration config,
    required List<SerializedReport> reports,
    required bool isBackground,
  }) async {
    final accessToken = await _authenticator.getAccessToken(
      interactive: !isBackground,
    );
    try {
      return await _uploadReports(
        config: config,
        reports: reports,
        accessToken: accessToken,
      );
    } on CloudAuthException {
      await _authenticator.invalidateAccessToken(accessToken);
      if (isBackground) {
        rethrow;
      }
      final refreshedToken = await _authenticator.getAccessToken(
        interactive: true,
      );
      return await _uploadReports(
        config: config,
        reports: reports,
        accessToken: refreshedToken,
      );
    }
  }

  Future<List<String>> _uploadReports({
    required SyncConfiguration config,
    required List<SerializedReport> reports,
    required String accessToken,
  }) async {
    final folderId = await _uploader.ensureFolder(
      config.driveFolderName,
      accessToken: accessToken,
    );

    final uploadedNames = <String>[];
    for (final report in reports) {
      final uploaded = await _uploader.uploadFile(
        folderId: folderId,
        report: report,
        accessToken: accessToken,
      );
      uploadedNames.add(uploaded.fileName);
    }
    return uploadedNames;
  }

  Future<HealthReportBundle> _resolveBundle(
    HealthReportBundle? bundleOverride,
    SyncConfiguration config,
    DateTime now,
  ) {
    if (bundleOverride != null) {
      return Future<HealthReportBundle>.value(bundleOverride);
    }
    final startTime = now.subtract(Duration(days: config.lookbackDays));
    return _collectUseCase.execute(
      startTime: startTime,
      endTime: now,
      metrics: config.enabledMetrics,
    );
  }

  Future<SyncRunResult> _recordResult(SyncRunResult result) async {
    await _historyStore.append(result);
    return result;
  }
}
