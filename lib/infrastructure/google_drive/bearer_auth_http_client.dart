import 'package:http/http.dart' as http;

class BearerAuthHttpClient extends http.BaseClient {
  BearerAuthHttpClient({required this._accessToken, http.Client? innerClient})
    : _innerClient = innerClient ?? http.Client();

  final String _accessToken;
  final http.Client _innerClient;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_accessToken';
    return _innerClient.send(request);
  }

  @override
  void close() {
    _innerClient.close();
  }
}
