import 'package:health_samsung_scan/domain/entities/cloud_account.dart';

abstract interface class CloudAuthenticator {
  Future<CloudAccount?> getCurrentAccount();

  Future<CloudAccount?> signInSilently();

  Future<CloudAccount> signIn();

  Future<void> signOut();

  Future<String> getAccessToken({required bool interactive});
}
