import 'package:health_samsung_scan/domain/ports/background_sync_scheduler.dart';
import 'package:workmanager/workmanager.dart';

class WorkmanagerSyncScheduler implements BackgroundSyncScheduler {
  WorkmanagerSyncScheduler({Workmanager? workmanager})
    : _workmanager = workmanager ?? Workmanager();

  static const String uniqueTaskName = 'health_samsung_scan_periodic_sync';
  static const String taskName = 'syncHealthToGoogleDriveTask';

  final Workmanager _workmanager;

  @override
  Future<void> schedulePeriodicSync({
    required Duration frequency,
    required bool wifiOnly,
  }) async {
    final safeFrequency = frequency.inMinutes < 15
        ? const Duration(minutes: 15)
        : frequency;

    await _workmanager.registerPeriodicTask(
      uniqueTaskName,
      taskName,
      frequency: safeFrequency,
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(
        networkType: wifiOnly ? NetworkType.unmetered : NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
    );
  }

  @override
  Future<void> cancelPeriodicSync() {
    return _workmanager.cancelByUniqueName(uniqueTaskName);
  }
}
