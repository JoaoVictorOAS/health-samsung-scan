import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/background_sync_scheduler.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';

class ConfigureAutoSyncUseCase {
  ConfigureAutoSyncUseCase({
    required this._configStore,
    required this._scheduler,
  });

  final SyncConfigStore _configStore;
  final BackgroundSyncScheduler _scheduler;

  Future<SyncConfiguration> execute(SyncConfiguration configuration) async {
    final trimmedFolder = configuration.driveFolderName.trim();
    if (trimmedFolder.isEmpty) {
      throw const CloudUploadException(
        'O nome da pasta no Google Drive não pode ficar vazio.',
      );
    }
    if (!configuration.hasAnyExportFormat) {
      throw const CloudUploadException(
        'Mantenha ao menos um formato ativo (JSON ou CSV).',
      );
    }

    final normalized = configuration.copyWith(
      driveFolderName: trimmedFolder,
      intervalHours: configuration.intervalHours.clamp(1, 168),
      lookbackDays: configuration.lookbackDays.clamp(1, 90),
    );

    await _configStore.save(normalized);

    if (normalized.autoSyncEnabled) {
      await _scheduler.schedulePeriodicSync(
        frequency: Duration(hours: normalized.intervalHours),
        wifiOnly: normalized.wifiOnly,
      );
    } else {
      await _scheduler.cancelPeriodicSync();
    }

    return normalized;
  }
}
