import 'package:google_sign_in/google_sign_in.dart';

abstract interface class GoogleAuthorizationClientAdapter {
  Future<void> initialize();

  Future<String?> authorizationForScopes(List<String> scopes);

  Future<String> authorizeScopes(List<String> scopes);

  Future<void> clearAuthorizationToken(String accessToken);

  Future<void> signOut();
}

class PluginGoogleAuthorizationClientAdapter
    implements GoogleAuthorizationClientAdapter {
  PluginGoogleAuthorizationClientAdapter({GoogleSignIn? googleSignIn})
    : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;

  @override
  Future<void> initialize() {
    return _googleSignIn.initialize();
  }

  @override
  Future<String?> authorizationForScopes(List<String> scopes) async {
    final authz = await _googleSignIn.authorizationClient
        .authorizationForScopes(scopes);
    return authz?.accessToken;
  }

  @override
  Future<String> authorizeScopes(List<String> scopes) async {
    final authz = await _googleSignIn.authorizationClient.authorizeScopes(
      scopes,
    );
    return authz.accessToken;
  }

  @override
  Future<void> clearAuthorizationToken(String accessToken) {
    return _googleSignIn.authorizationClient.clearAuthorizationToken(
      accessToken: accessToken,
    );
  }

  @override
  Future<void> signOut() {
    return _googleSignIn.signOut();
  }
}
