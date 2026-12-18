import 'package:health_samsung_scan/domain/entities/cloud_account.dart';

abstract interface class CloudAuthenticator {
  Future<CloudAccount?> getCurrentAccount();

  Future<CloudAccount?> signInSilently();

  Future<CloudAccount> signIn();

  Future<CloudAccount> requestDrivePermissions();

  Future<bool> hasDriveWritePermission();

  Future<void> invalidateAccessToken(String accessToken);

  Future<void> signOut();

  Future<String> getAccessToken({required bool interactive});
}
