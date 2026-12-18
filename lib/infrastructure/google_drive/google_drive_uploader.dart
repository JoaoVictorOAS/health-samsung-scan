import 'package:googleapis/drive/v3.dart' as drive;
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/cloud_uploader.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/bearer_auth_http_client.dart';
import 'package:http/http.dart' as http;

typedef AuthenticatedClientFactory = http.Client Function(String accessToken);

class GoogleDriveUploader implements CloudUploader {
  GoogleDriveUploader({AuthenticatedClientFactory? clientFactory})
    : _clientFactory = clientFactory ?? _defaultClientFactory;

  static const String _folderMimeType = 'application/vnd.google-apps.folder';

  final AuthenticatedClientFactory _clientFactory;

  static http.Client _defaultClientFactory(String accessToken) {
    return BearerAuthHttpClient(accessToken: accessToken);
  }

  @override
  Future<String> ensureFolder(
    String folderName, {
    required String accessToken,
  }) async {
    final trimmedName = folderName.trim();
    if (trimmedName.isEmpty) {
      throw const CloudUploadException(
        'O nome da pasta no Google Drive não pode ser vazio.',
      );
    }

    final client = _clientFactory(accessToken);
    try {
      final api = drive.DriveApi(client);
      final escapedName = _escapeDriveQueryLiteral(trimmedName);
      final query =
          "name = '$escapedName' and mimeType = '$_folderMimeType' and trashed = false";
      final listResult = await api.files.list(
        q: query,
        spaces: 'drive',
        $fields: 'files(id, name)',
      );

      final existingId = listResult.files?.firstOrNull?.id;
      if (existingId != null && existingId.isNotEmpty) {
        return existingId;
      }

      final folderRequest = drive.File(
        name: trimmedName,
        mimeType: _folderMimeType,
      );
      final created = await api.files.create(
        folderRequest,
        $fields: 'id, name',
      );
      final createdId = created.id;
      if (createdId == null || createdId.isEmpty) {
        throw const CloudUploadException(
          'Google Drive não retornou o identificador da pasta criada.',
        );
      }
      return createdId;
    } on AppException {
      rethrow;
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status == 401 || error.status == 403) {
        throw CloudAuthException(
          'Permissão para salvar no Google Drive expirada ou revogada. Reconecte sua conta Google e autorize o acesso ao Drive.',
          cause: error,
        );
      }
      throw CloudUploadException(
        'Falha ao localizar ou criar pasta "$trimmedName" no Google Drive.',
        cause: error,
      );
    } catch (error) {
      throw CloudUploadException(
        'Falha ao localizar ou criar pasta "$trimmedName" no Google Drive.',
        cause: error,
      );
    } finally {
      client.close();
    }
  }

  @override
  Future<UploadedCloudFile> uploadFile({
    required String folderId,
    required SerializedReport report,
    required String accessToken,
  }) async {
    final client = _clientFactory(accessToken);
    try {
      final api = drive.DriveApi(client);
      final fileMetadata = drive.File(
        name: report.fileName,
        parents: <String>[folderId],
        mimeType: report.mimeType,
      );
      final media = drive.Media(
        Stream<List<int>>.value(report.bytes),
        report.bytes.length,
        contentType: report.mimeType,
      );

      final uploaded = await api.files.create(
        fileMetadata,
        uploadMedia: media,
        $fields: 'id, name, webViewLink',
      );
      final fileId = uploaded.id;
      if (fileId == null || fileId.isEmpty) {
        throw CloudUploadException(
          'Google Drive não confirmou o upload de ${report.fileName}.',
        );
      }

      return UploadedCloudFile(
        fileId: fileId,
        fileName: uploaded.name ?? report.fileName,
        webViewLink: uploaded.webViewLink,
      );
    } on AppException {
      rethrow;
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status == 401 || error.status == 403) {
        throw CloudAuthException(
          'Permissão para salvar no Google Drive expirada ou revogada. Reconecte sua conta Google e autorize o acesso ao Drive.',
          cause: error,
        );
      }
      throw CloudUploadException(
        'Falha ao enviar ${report.fileName} para o Google Drive.',
        cause: error,
      );
    } catch (error) {
      throw CloudUploadException(
        'Falha ao enviar ${report.fileName} para o Google Drive.',
        cause: error,
      );
    } finally {
      client.close();
    }
  }

  String _escapeDriveQueryLiteral(String value) {
    return value.replaceAll('\\', '\\\\').replaceAll("'", "\\'");
  }
}
