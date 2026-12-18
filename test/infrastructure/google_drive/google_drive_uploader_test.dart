import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/bearer_auth_http_client.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_drive_uploader.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('BearerAuthHttpClient injects Authorization Bearer header', () async {
    String? capturedAuth;
    final mock = MockClient((http.Request request) async {
      capturedAuth = request.headers['Authorization'];
      return http.Response('{}', 200);
    });

    final client = BearerAuthHttpClient(
      accessToken: 'secret-token-value',
      innerClient: mock,
    );
    await client.get(Uri.parse('https://example.com/test'));
    client.close();

    expect(capturedAuth, 'Bearer secret-token-value');
  });

  test(
    'GoogleDriveUploader reuses existing folder and escapes single quotes',
    () async {
      String? capturedQuery;
      final mock = MockClient((http.Request request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/drive/v3/files')) {
          capturedQuery = request.url.queryParameters['q'];
          return http.Response(
            jsonEncode(<String, Object?>{
              'files': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 'folder-existing',
                  'name': "Joao's Scans",
                },
              ],
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response('Unexpected', 500);
      });

      final uploader = GoogleDriveUploader(
        clientFactory: (String token) =>
            BearerAuthHttpClient(accessToken: token, innerClient: mock),
      );

      final folderId = await uploader.ensureFolder(
        "Joao's Scans",
        accessToken: 'tok-1',
      );
      expect(folderId, 'folder-existing');
      expect(capturedQuery, contains(r"Joao\'s Scans"));
    },
  );

  test(
    'GoogleDriveUploader creates folder when missing and uploads file',
    () async {
      final requestedMethods = <String>[];
      final mock = MockClient((http.Request request) async {
        requestedMethods.add('${request.method}:${request.url.path}');
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode(<String, Object?>{'files': <Object?>[]}),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' && request.url.path == '/drive/v3/files') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'id': 'folder-created',
              'name': 'Scans',
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'id': 'uploaded-1',
              'name': 'report.json',
              'webViewLink': 'https://drive.google.com/file/d/uploaded-1/view',
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final uploader = GoogleDriveUploader(
        clientFactory: (String token) =>
            BearerAuthHttpClient(accessToken: token, innerClient: mock),
      );

      final folderId = await uploader.ensureFolder(
        'Scans',
        accessToken: 'tok-2',
      );
      expect(folderId, 'folder-created');

      final uploaded = await uploader.uploadFile(
        folderId: folderId,
        report: SerializedReport(
          fileName: 'report.json',
          mimeType: 'application/json',
          bytes: Uint8List.fromList(utf8.encode('{"ok":true}')),
        ),
        accessToken: 'tok-2',
      );

      expect(uploaded.fileId, 'uploaded-1');
      expect(uploaded.fileName, 'report.json');
      expect(requestedMethods, contains('POST:/upload/drive/v3/files'));
    },
  );

  test(
    'GoogleDriveUploader throws CloudAuthException on 401 and 403 responses',
    () async {
      final mock401 = MockClient((http.Request request) async {
        return http.Response('Unauthorized', 401);
      });

      final uploader401 = GoogleDriveUploader(
        clientFactory: (String token) =>
            BearerAuthHttpClient(accessToken: token, innerClient: mock401),
      );

      await expectLater(
        uploader401.ensureFolder('Scans', accessToken: 'expired'),
        throwsA(isA<CloudAuthException>()),
      );

      final mock403 = MockClient((http.Request request) async {
        return http.Response('Forbidden', 403);
      });

      final uploader403 = GoogleDriveUploader(
        clientFactory: (String token) =>
            BearerAuthHttpClient(accessToken: token, innerClient: mock403),
      );

      await expectLater(
        uploader403.uploadFile(
          folderId: 'folder-1',
          report: SerializedReport(
            fileName: 'report.json',
            mimeType: 'application/json',
            bytes: Uint8List.fromList(utf8.encode('{}')),
          ),
          accessToken: 'revoked',
        ),
        throwsA(isA<CloudAuthException>()),
      );
    },
  );

  test(
    'GoogleDriveUploader wraps non-auth API failures in CloudUploadException',
    () async {
      final mock = MockClient((http.Request request) async {
        return http.Response('Internal Server Error', 500);
      });

      final uploader = GoogleDriveUploader(
        clientFactory: (String token) =>
            BearerAuthHttpClient(accessToken: token, innerClient: mock),
      );

      await expectLater(
        uploader.ensureFolder('Scans', accessToken: 'valid-token'),
        throwsA(isA<CloudUploadException>()),
      );
    },
  );
}
