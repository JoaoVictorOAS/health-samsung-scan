abstract interface class BackgroundSyncScheduler {
  Future<void> schedulePeriodicSync({
    required Duration frequency,
    required bool wifiOnly,
  });

  Future<void> cancelPeriodicSync();
}
