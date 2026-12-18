import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/cloud_account_store.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_authorization_client_adapter.dart';
import 'package:health_samsung_scan/infrastructure/google_drive/google_drive_user_profile_gateway.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_cloud_account_store.dart';

class GoogleSignInAuthenticator implements CloudAuthenticator {
  GoogleSignInAuthenticator({
    GoogleAuthorizationClientAdapter? authorizationAdapter,
    DriveUserProfileGateway? profileGateway,
    CloudAccountStore? accountStore,
    List<String> scopes = const <String>[drive.DriveApi.driveFileScope],
  }) : _authorizationAdapter =
           authorizationAdapter ?? PluginGoogleAuthorizationClientAdapter(),
       _profileGateway = profileGateway ?? GoogleDriveUserProfileGateway(),
       _accountStore = accountStore ?? SharedPrefsCloudAccountStore(),
       _scopes = List<String>.unmodifiable(scopes);

  final GoogleAuthorizationClientAdapter _authorizationAdapter;
  final DriveUserProfileGateway _profileGateway;
  final CloudAccountStore _accountStore;
  final List<String> _scopes;

  Future<void>? _initFuture;
  CloudAccount? _cachedAccount;
  String? _lastAccessToken;

  Future<void> _ensureInitialized() async {
    _initFuture ??= _authorizationAdapter.initialize();
    try {
      await _initFuture!;
    } catch (_) {
      _initFuture = null;
      rethrow;
    }
  }

  @override
  Future<CloudAccount?> getCurrentAccount() async {
    final existing = _cachedAccount;
    if (existing != null) {
      return existing;
    }
    return signInSilently();
  }

  @override
  Future<CloudAccount?> signInSilently() async {
    try {
      await _ensureInitialized();
      final stored = await _accountStore.load();
      final token = await _authorizationAdapter.authorizationForScopes(_scopes);
      if (token != null && token.isNotEmpty) {
        _lastAccessToken = token;
        var resolved = stored;
        if (resolved == null || resolved.email.isEmpty) {
          resolved = await _profileGateway.fetchProfile(token) ?? resolved;
        }
        final account =
            (resolved ??
                    const CloudAccount(
                      email: '',
                      displayName: 'Conta Google conectada',
                    ))
                .copyWith(hasDrivePermission: true);
        await _accountStore.save(account);
        _cachedAccount = account;
        return account;
      }

      _lastAccessToken = null;
      if (stored != null) {
        final pending = stored.copyWith(hasDrivePermission: false);
        _cachedAccount = pending;
        return pending;
      }
      _cachedAccount = null;
      return null;
    } on GoogleSignInException catch (error) {
      throw _classifyAuthError(
        error,
        fallbackMessage: 'Não foi possível verificar a sessão do Google Drive.',
      );
    } catch (error) {
      throw _classifyAuthError(
        error,
        fallbackMessage: 'Não foi possível verificar a sessão do Google Drive.',
      );
    }
  }

  @override
  Future<CloudAccount> signIn() {
    return _authorizeInteractive(forceRefresh: false);
  }

  @override
  Future<CloudAccount> requestDrivePermissions() {
    return _authorizeInteractive(forceRefresh: true);
  }

  Future<CloudAccount> _authorizeInteractive({
    required bool forceRefresh,
  }) async {
    try {
      await _ensureInitialized();
      final previousToken = _lastAccessToken;
      if (forceRefresh && previousToken != null && previousToken.isNotEmpty) {
        await invalidateAccessToken(previousToken);
      }

      final token = await _authorizationAdapter.authorizeScopes(_scopes);
      if (token.trim().isEmpty) {
        throw const CloudAuthException(
          'O Google não retornou token de autorização para salvar arquivos no Drive.',
        );
      }
      _lastAccessToken = token;

      final fetched = await _profileGateway.fetchProfile(token);
      final stored = await _accountStore.load();
      final baseAccount =
          fetched ??
          stored ??
          const CloudAccount(email: '', displayName: 'Conta Google conectada');
      final authorizedAccount = baseAccount.copyWith(hasDrivePermission: true);
      await _accountStore.save(authorizedAccount);
      _cachedAccount = authorizedAccount;
      return authorizedAccount;
    } on AppException {
      rethrow;
    } on GoogleSignInException catch (error) {
      throw _classifyAuthError(
        error,
        fallbackMessage:
            'Falha ao conectar conta Google e autorizar o Google Drive.',
      );
    } catch (error) {
      throw _classifyAuthError(
        error,
        fallbackMessage:
            'Falha ao conectar conta Google e autorizar o Google Drive.',
      );
    }
  }

  @override
  Future<bool> hasDriveWritePermission() async {
    try {
      await _ensureInitialized();
      final token = await _authorizationAdapter.authorizationForScopes(_scopes);
      final granted = token != null && token.isNotEmpty;
      _lastAccessToken = granted ? token : null;
      if (_cachedAccount != null) {
        _cachedAccount = _cachedAccount!.copyWith(hasDrivePermission: granted);
      }
      return granted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> invalidateAccessToken(String accessToken) async {
    if (accessToken.trim().isEmpty) {
      return;
    }
    try {
      await _ensureInitialized();
      await _authorizationAdapter.clearAuthorizationToken(accessToken);
    } catch (_) {
      // Token clearing is best-effort; cached state is invalidated below.
    } finally {
      if (_lastAccessToken == accessToken) {
        _lastAccessToken = null;
      }
      if (_cachedAccount != null) {
        _cachedAccount = _cachedAccount!.copyWith(hasDrivePermission: false);
      }
    }
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    final token = _lastAccessToken;
    if (token != null && token.isNotEmpty) {
      try {
        await _authorizationAdapter.clearAuthorizationToken(token);
      } catch (_) {
        // Ignore token clear errors during sign-out.
      }
    }
    await _authorizationAdapter.signOut();
    _lastAccessToken = null;
    _cachedAccount = null;
    await _accountStore.clear();
  }

  @override
  Future<String> getAccessToken({required bool interactive}) async {
    try {
      await _ensureInitialized();
      final silentToken = await _authorizationAdapter.authorizationForScopes(
        _scopes,
      );
      if (silentToken != null && silentToken.isNotEmpty) {
        _lastAccessToken = silentToken;
        return silentToken;
      }

      if (!interactive) {
        if (_cachedAccount != null) {
          _cachedAccount = _cachedAccount!.copyWith(hasDrivePermission: false);
        }
        throw const CloudAuthException(
          'Permissão para salvar no Google Drive não concedida ou expirada. Abra o app e autorize o acesso ao Drive.',
        );
      }

      await _authorizeInteractive(forceRefresh: false);
      final token = _lastAccessToken;
      if (token == null || token.isEmpty) {
        throw const CloudAuthException(
          'Não foi possível obter permissão para salvar no Google Drive.',
        );
      }
      return token;
    } on AppException {
      rethrow;
    } on GoogleSignInException catch (error) {
      throw _classifyAuthError(
        error,
        fallbackMessage: 'Falha na autorização do Google Drive.',
      );
    } catch (error) {
      throw _classifyAuthError(
        error,
        fallbackMessage: 'Erro ao obter token de acesso do Google Drive.',
      );
    }
  }

  CloudAuthException _classifyAuthError(
    Object error, {
    required String fallbackMessage,
  }) {
    if (error is GoogleSignInException &&
        error.code == GoogleSignInExceptionCode.canceled) {
      return CloudAuthException(
        'Conexão com o Google cancelada.',
        cause: error,
      );
    }

    final raw = error is GoogleSignInException
        ? '${error.description ?? ''} ${error.details ?? ''} $error'
        : error.toString();
    final upper = raw.toUpperCase();

    if (upper.contains('UNREGISTERED_ON_API_CONSOLE') ||
        upper.contains('DEVELOPER_ERROR') ||
        upper.contains('10:') ||
        upper.contains('28444') ||
        upper.contains('NOT REGISTERED')) {
      return CloudAuthException(
        'App não registrado no Google Cloud Console (UNREGISTERED_ON_API_CONSOLE). Cadastre um OAuth Client Android para o pacote com.joaovictoroas.health_samsung_scan com o SHA-1 fixo desta release, ative a Google Drive API e adicione seu e-mail em Test Users.',
        cause: error,
      );
    }

    if (upper.contains('ACCESS_DENIED') ||
        upper.contains('ORG_INTERNAL') ||
        upper.contains('TESTER')) {
      return CloudAuthException(
        'Acesso negado pela tela de consentimento OAuth. Adicione seu e-mail em Test Users no Google Cloud Console e tente novamente.',
        cause: error,
      );
    }

    if (upper.contains('7:') || upper.contains('NETWORK_ERROR')) {
      return CloudAuthException(
        'Sem conexão com a internet para conectar com o Google.',
        cause: error,
      );
    }

    final description = error is GoogleSignInException
        ? (error.description?.trim() ?? '')
        : '';
    return CloudAuthException(
      description.isNotEmpty ? description : fallbackMessage,
      cause: error,
    );
  }
}
