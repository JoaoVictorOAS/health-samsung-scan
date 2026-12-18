import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';

abstract interface class SyncConfigStore {
  Future<SyncConfiguration> load();

  Future<void> save(SyncConfiguration config);
}
