import 'dart:convert';

import 'package:http/http.dart' as http;

/// An error returned by the API, such as `JOB_TAKEN`, or `NETWORK` when it was not reached.
class ApiException implements Exception {
  const ApiException(this.code, {this.statusCode});

  final String code;
  final int? statusCode;

  @override
  String toString() => 'ApiException($code, $statusCode)';
}

/// Keeps the login token between app starts.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class ApiClient {
  ApiClient({required this.baseUrl, required this.tokens, http.Client? client})
    : _http = client ?? http.Client();

  final Uri baseUrl;
  final TokenStore tokens;
  final http.Client _http;

  /// Called when the server no longer accepts the stored token.
  void Function()? onUnauthorized;

  Future<Map<String, Object?>> send(String method, String path, {Object? body}) async {
    final request = http.Request(method, baseUrl.resolve(path));
    final token = await tokens.read();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(const Duration(seconds: 20)),
      );
    } on Exception {
      throw const ApiException('NETWORK');
    }

    Object? json;
    try {
      json = response.body.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('INTERNAL', statusCode: response.statusCode);
    }

    if (response.statusCode >= 400) {
      // A wrong login code is also 401, but says nothing about the stored token.
      final code = json is Map ? '${json['error']}' : 'INTERNAL';
      if (code == 'UNAUTHORIZED') {
        await tokens.clear();
        onUnauthorized?.call();
      }
      throw ApiException(code, statusCode: response.statusCode);
    }
    return json is Map<String, Object?> ? json : const {};
  }
}
