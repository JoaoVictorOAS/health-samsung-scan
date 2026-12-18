import 'package:googleapis/drive/v3.dart' as drive;
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/bearer_auth_http_client.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_drive_uploader.dart';
import 'package:http/http.dart' as http;

abstract interface class DriveUserProfileGateway {
  Future<CloudAccount?> fetchProfile(String accessToken);
}

class GoogleDriveUserProfileGateway implements DriveUserProfileGateway {
  GoogleDriveUserProfileGateway({AuthenticatedClientFactory? clientFactory})
    : _clientFactory = clientFactory ?? _defaultClientFactory;

  final AuthenticatedClientFactory _clientFactory;

  static http.Client _defaultClientFactory(String accessToken) {
    return BearerAuthHttpClient(accessToken: accessToken);
  }

  @override
  Future<CloudAccount?> fetchProfile(String accessToken) async {
    final client = _clientFactory(accessToken);
    try {
      final api = drive.DriveApi(client);
      final about = await api.about.get(
        $fields: 'user(displayName,emailAddress)',
      );
      final user = about.user;
      if (user == null) {
        return null;
      }

      final email = (user.emailAddress ?? '').trim();
      final rawName = user.displayName?.trim();
      final displayName = rawName == null || rawName.isEmpty ? null : rawName;
      if (email.isEmpty && displayName == null) {
        return null;
      }

      return CloudAccount(
        email: email,
        displayName: displayName,
        hasDrivePermission: true,
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }
}
