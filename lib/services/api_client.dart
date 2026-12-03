import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ui_kembali_mobile/config.dart';

/// Exception thrown when an API request returns a non-2xx status code.
class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// HTTP client for the UIKembali Django REST Framework backend.
class ApiClient {
  ApiClient({http.Client? client, this.baseUrl = apiBaseUrl})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  String? _token;

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  /// Set or clear the DRF token used by authenticated requests.
  void setToken(String? token) {
    _token = token?.trim().isEmpty == true ? null : token?.trim();
  }

  /// Headers for JSON endpoints that accept DRF token authentication.
  Map<String, String> get authHeaders => {
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=UTF-8',
    if (_token != null) 'Authorization': 'Token $_token',
  };

  Future<String> obtainToken(String username, String password) async {
    final response = await _client.post(
      _uri('/api/v1/auth/token/'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: jsonEncode({'username': username, 'password': password}),
    );
    _ensureSuccess(response);

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic> || decoded['token'] is! String) {
      throw const FormatException('Respons token DRF tidak memiliki field token.');
    }
    final token = (decoded['token'] as String).trim();
    if (token.isEmpty) {
      throw const FormatException('Server mengembalikan token kosong.');
    }
    return token;
  }

  /// Revoke the current DRF token through the backend logout endpoint.
  Future<void> logout({String? token}) async {
    final activeToken = token ?? _token;
    if (activeToken == null || activeToken.isEmpty) return;
    final response = await _client.post(
      _uri('/api/v1/auth/logout/'),
      headers: {'Authorization': 'Token $activeToken'},
    );
    _ensureSuccess(response);
    if (_token == activeToken) _token = null;
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    throw ApiException(response.statusCode, body.isEmpty ? 'HTTP ${response.statusCode}' : body);
  }
}
