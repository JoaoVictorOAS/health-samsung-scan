import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/cloud_authenticator.dart';

class GoogleSignInAuthenticator implements CloudAuthenticator {
  GoogleSignInAuthenticator({
    GoogleSignIn? googleSignIn,
    String? serverClientId,
    List<String> scopes = const <String>[drive.DriveApi.driveFileScope],
  }) : _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
       _serverClientId = _resolveServerClientId(serverClientId),
       _scopes = List<String>.unmodifiable(scopes);

  final GoogleSignIn _googleSignIn;
  final String? _serverClientId;
  final List<String> _scopes;

  Future<void>? _initFuture;
  GoogleSignInAccount? _cachedAccount;

  static String? _resolveServerClientId(String? explicit) {
    const envClientId = String.fromEnvironment('GOOGLE_DRIVE_SERVER_CLIENT_ID');
    final candidate = (explicit ?? envClientId).trim();
    return candidate.isEmpty ? null : candidate;
  }

  Future<void> _ensureInitialized() {
    _initFuture ??= _googleSignIn.initialize(serverClientId: _serverClientId);
    return _initFuture!;
  }

  @override
  Future<CloudAccount?> getCurrentAccount() async {
    final existing = _cachedAccount;
    if (existing != null) {
      return _toDomainAccount(existing);
    }
    return signInSilently();
  }

  @override
  Future<CloudAccount?> signInSilently() async {
    try {
      await _ensureInitialized();
      final attempt = _googleSignIn.attemptLightweightAuthentication();
      final account = attempt == null ? null : await attempt;
      _cachedAccount = account;
      return account == null ? null : _toDomainAccount(account);
    } on GoogleSignInException catch (error) {
      throw CloudAuthException(
        error.description ?? 'Falha ao restaurar sessão do Google Drive.',
        cause: error,
      );
    } catch (error) {
      throw CloudAuthException(
        'Não foi possível verificar a sessão do Google Drive.',
        cause: error,
      );
    }
  }

  @override
  Future<CloudAccount> signIn() async {
    try {
      await _ensureInitialized();
      if (!_googleSignIn.supportsAuthenticate()) {
        throw const CloudAuthException(
          'Autenticação interativa do Google não suportada nesta plataforma.',
        );
      }
      final account = await _googleSignIn.authenticate(scopeHint: _scopes);
      _cachedAccount = account;
      await account.authorizationClient.authorizeScopes(_scopes);
      return _toDomainAccount(account);
    } on AppException {
      rethrow;
    } on GoogleSignInException catch (error) {
      throw CloudAuthException(
        error.description ?? 'Login com Google Drive cancelado ou recusado.',
        cause: error,
      );
    } catch (error) {
      throw CloudAuthException(
        'Falha ao conectar conta do Google Drive.',
        cause: error,
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    await _googleSignIn.signOut();
    _cachedAccount = null;
  }

  @override
  Future<String> getAccessToken({required bool interactive}) async {
    try {
      await _ensureInitialized();
      var account = _cachedAccount;
      if (account == null) {
        final attempt = _googleSignIn.attemptLightweightAuthentication();
        account = attempt == null ? null : await attempt;
        _cachedAccount = account;
      }

      if (account == null) {
        if (!interactive) {
          throw const CloudAuthException(
            'Nenhuma conta Google conectada para sincronização em segundo plano.',
          );
        }
        account = await _googleSignIn.authenticate(scopeHint: _scopes);
        _cachedAccount = account;
      }

      final silentAuthz = await account.authorizationClient
          .authorizationForScopes(_scopes);
      if (silentAuthz != null) {
        return silentAuthz.accessToken;
      }

      if (!interactive) {
        throw const CloudAuthException(
          'Permissão do Google Drive expirada. Abra o app e reconecte a conta.',
        );
      }

      final grantedAuthz = await account.authorizationClient.authorizeScopes(
        _scopes,
      );
      return grantedAuthz.accessToken;
    } on AppException {
      rethrow;
    } on GoogleSignInException catch (error) {
      throw CloudAuthException(
        error.description ?? 'Falha na autorização do Google Drive.',
        cause: error,
      );
    } catch (error) {
      throw CloudAuthException(
        'Erro ao obter token de acesso do Google Drive.',
        cause: error,
      );
    }
  }

  CloudAccount _toDomainAccount(GoogleSignInAccount account) {
    return CloudAccount(email: account.email, displayName: account.displayName);
  }
}
