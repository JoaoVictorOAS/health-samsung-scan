import 'package:health_samsung_scan/domain/entities/cloud_account.dart';

abstract interface class CloudAccountStore {
  Future<CloudAccount?> load();

  Future<void> save(CloudAccount account);

  Future<void> clear();
}
