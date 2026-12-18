import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/cloud_account_store.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/bearer_auth_http_client.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_authorization_client_adapter.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_drive_user_profile_gateway.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_sign_in_authenticator.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_cloud_account_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthorizationAdapter implements GoogleAuthorizationClientAdapter {
  int initCalls = 0;
  int signOutCalls = 0;
  String? silentToken;
  String interactiveToken = 'interactive-token';
  List<String>? lastSilentScopes;
  List<String>? lastInteractiveScopes;
  final List<String> clearedTokens = <String>[];
  Exception? errorToThrow;

  @override
  Future<void> initialize() async {
    initCalls++;
  }

  @override
  Future<String?> authorizationForScopes(List<String> scopes) async {
    lastSilentScopes = scopes;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return silentToken;
  }

  @override
  Future<String> authorizeScopes(List<String> scopes) async {
    lastInteractiveScopes = scopes;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return interactiveToken;
  }

  @override
  Future<void> clearAuthorizationToken(String accessToken) async {
    clearedTokens.add(accessToken);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakeProfileGateway implements DriveUserProfileGateway {
  CloudAccount? profileToReturn;
  final List<String> requestedTokens = <String>[];

  @override
  Future<CloudAccount?> fetchProfile(String accessToken) async {
    requestedTokens.add(accessToken);
    return profileToReturn;
  }
}

class _MemoryCloudAccountStore implements CloudAccountStore {
  CloudAccount? stored;
  int clearCalls = 0;

  @override
  Future<void> clear() async {
    clearCalls++;
    stored = null;
  }

  @override
  Future<CloudAccount?> load() async => stored;

  @override
  Future<void> save(CloudAccount account) async {
    stored = account;
  }
}

void main() {
  group('GoogleDriveUserProfileGateway', () {
    test(
      'extracts displayName and emailAddress from Drive about.get',
      () async {
        String? capturedAuth;
        String? capturedFields;
        final mockClient = MockClient((http.Request request) async {
          capturedAuth = request.headers['Authorization'];
          capturedFields = request.url.queryParameters['fields'];
          return http.Response(
            jsonEncode(<String, Object?>{
              'user': <String, Object?>{
                'displayName': 'Joao Victor',
                'emailAddress': 'joao@example.com',
              },
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        });

        final gateway = GoogleDriveUserProfileGateway(
          clientFactory: (String token) =>
              BearerAuthHttpClient(accessToken: token, innerClient: mockClient),
        );

        final profile = await gateway.fetchProfile('drive-tok-1');
        expect(capturedAuth, 'Bearer drive-tok-1');
        expect(capturedFields, 'user(displayName,emailAddress)');
        expect(
          profile,
          const CloudAccount(
            email: 'joao@example.com',
            displayName: 'Joao Victor',
            hasDrivePermission: true,
          ),
        );
      },
    );

    test('returns null on API error or empty user payload', () async {
      final errorClient = MockClient(
        (_) async => http.Response('Unauthorized', 401),
      );
      final gateway = GoogleDriveUserProfileGateway(
        clientFactory: (String token) =>
            BearerAuthHttpClient(accessToken: token, innerClient: errorClient),
      );

      expect(await gateway.fetchProfile('expired'), isNull);
    });
  });

  group('SharedPrefsCloudAccountStore', () {
    test('saves, loads with pending permission, and clears metadata', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final store = SharedPrefsCloudAccountStore();

      expect(await store.load(), isNull);

      await store.save(
        const CloudAccount(
          email: 'joao@example.com',
          displayName: 'Joao Victor',
          hasDrivePermission: true,
        ),
      );

      final loaded = await store.load();
      expect(
        loaded,
        const CloudAccount(
          email: 'joao@example.com',
          displayName: 'Joao Victor',
          hasDrivePermission: false,
        ),
      );

      await store.clear();
      expect(await store.load(), isNull);
    });

    test('returns null when stored JSON is corrupted', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'cloud_account_profile_v1': '{invalid-json',
      });
      final store = SharedPrefsCloudAccountStore();
      expect(await store.load(), isNull);
    });
  });

  group('GoogleSignInAuthenticator', () {
    test(
      'signIn authorizes drive.file scope, fetches profile, and persists',
      () async {
        final adapter = _FakeAuthorizationAdapter();
        final gateway = _FakeProfileGateway()
          ..profileToReturn = const CloudAccount(
            email: 'joao@example.com',
            displayName: 'Joao',
          );
        final store = _MemoryCloudAccountStore();
        final authenticator = GoogleSignInAuthenticator(
          authorizationAdapter: adapter,
          profileGateway: gateway,
          accountStore: store,
        );

        final account = await authenticator.signIn();

        expect(adapter.initCalls, 1);
        expect(adapter.lastInteractiveScopes, <String>[
          'https://www.googleapis.com/auth/drive.file',
        ]);
        expect(gateway.requestedTokens, <String>['interactive-token']);
        expect(account.email, 'joao@example.com');
        expect(account.hasDrivePermission, isTrue);
        expect(store.stored, account);
      },
    );

    test(
      'signIn uses fallback label when Drive profile gateway returns null',
      () async {
        final adapter = _FakeAuthorizationAdapter();
        final gateway = _FakeProfileGateway();
        final store = _MemoryCloudAccountStore();
        final authenticator = GoogleSignInAuthenticator(
          authorizationAdapter: adapter,
          profileGateway: gateway,
          accountStore: store,
        );

        final account = await authenticator.signIn();

        expect(account.preferredLabel, 'Conta Google conectada');
        expect(account.hasDrivePermission, isTrue);
      },
    );

    test('signInSilently restores active session or marks Drive permission pending', () async {
      final adapter = _FakeAuthorizationAdapter();
      final gateway = _FakeProfileGateway();
      final store = _MemoryCloudAccountStore()
        ..stored = const CloudAccount(
          email: 'joao@example.com',
          displayName: 'Joao',
          hasDrivePermission: false,
        );
      final authenticator = GoogleSignInAuthenticator(
        authorizationAdapter: adapter,
        profileGateway: gateway,
        accountStore: store,
      );

      final pending = await authenticator.signInSilently();
      expect(pending?.email, 'joao@example.com');
      expect(pending?.hasDrivePermission, isFalse);

      adapter.silentToken = 'silent-token-123';
      final active = await authenticator.signInSilently();
      expect(active?.email, 'joao@example.com');
      expect(active?.hasDrivePermission, isTrue);
    });

    test(
      'requestDrivePermissions clears cached token before re-authorizing',
      () async {
        final adapter = _FakeAuthorizationAdapter()
          ..interactiveToken = 'fresh-token';
        final gateway = _FakeProfileGateway()
          ..profileToReturn = const CloudAccount(email: 'joao@example.com');
        final store = _MemoryCloudAccountStore();
        final authenticator = GoogleSignInAuthenticator(
          authorizationAdapter: adapter,
          profileGateway: gateway,
          accountStore: store,
        );

        adapter.silentToken = 'stale-token';
        expect(await authenticator.hasDriveWritePermission(), isTrue);

        final refreshed = await authenticator.requestDrivePermissions();
        expect(adapter.clearedTokens, <String>['stale-token']);
        expect(refreshed.hasDrivePermission, isTrue);
      },
    );

    test(
      'getAccessToken enforces interactive flag and signOut clears cache',
      () async {
        final adapter = _FakeAuthorizationAdapter()
          ..interactiveToken = 'granted-token';
        final gateway = _FakeProfileGateway()
          ..profileToReturn = const CloudAccount(email: 'joao@example.com');
        final store = _MemoryCloudAccountStore();
        final authenticator = GoogleSignInAuthenticator(
          authorizationAdapter: adapter,
          profileGateway: gateway,
          accountStore: store,
        );

        await expectLater(
          authenticator.getAccessToken(interactive: false),
          throwsA(isA<CloudAuthException>()),
        );

        final token = await authenticator.getAccessToken(interactive: true);
        expect(token, 'granted-token');

        await authenticator.signOut();
        expect(adapter.clearedTokens, <String>['granted-token']);
        expect(adapter.signOutCalls, 1);
        expect(store.clearCalls, 1);
        expect(await authenticator.hasDriveWritePermission(), isFalse);
      },
    );

    test(
      'maps GoogleSignInException into friendly Portuguese messages',
      () async {
        final adapter = _FakeAuthorizationAdapter();
        final authenticator = GoogleSignInAuthenticator(
          authorizationAdapter: adapter,
          profileGateway: _FakeProfileGateway(),
          accountStore: _MemoryCloudAccountStore(),
        );

        adapter.errorToThrow = const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
        );
        await expectLater(
          authenticator.signIn(),
          throwsA(
            isA<CloudAuthException>().having(
              (e) => e.message,
              'message',
              contains('cancelada'),
            ),
          ),
        );

        adapter.errorToThrow = const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
          description: '10: DEVELOPER_ERROR',
        );
        await expectLater(
          authenticator.signIn(),
          throwsA(
            isA<CloudAuthException>().having(
              (e) => e.message,
              'message',
              contains('SHA-1'),
            ),
          ),
        );

        adapter.errorToThrow = const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
          description: '7: NETWORK_ERROR',
        );
        await expectLater(
          authenticator.signIn(),
          throwsA(
            isA<CloudAuthException>().having(
              (e) => e.message,
              'message',
              contains('internet'),
            ),
          ),
        );

        adapter.errorToThrow = const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
          description: 'status=UNREGISTERED_ON_API_CONSOLE',
        );
        await expectLater(
          authenticator.signIn(),
          throwsA(
            isA<CloudAuthException>()
                .having(
                  (e) => e.message,
                  'message',
                  contains('com.joaovictoroas.health_samsung_scan'),
                )
                .having((e) => e.message, 'message', contains('SHA-1')),
          ),
        );

        adapter.errorToThrow = Exception(
          'PlatformException(error, UNREGISTERED_ON_API_CONSOLE, null)',
        );
        await expectLater(
          authenticator.requestDrivePermissions(),
          throwsA(
            isA<CloudAuthException>()
                .having(
                  (e) => e.message,
                  'message',
                  contains('com.joaovictoroas.health_samsung_scan'),
                )
                .having((e) => e.message, 'message', contains('SHA-1')),
          ),
        );

        adapter.errorToThrow = Exception('ACCESS_DENIED: not a tester');
        await expectLater(
          authenticator.signInSilently(),
          throwsA(
            isA<CloudAuthException>().having(
              (e) => e.message,
              'message',
              contains('Test Users'),
            ),
          ),
        );
      },
    );
  });
}
