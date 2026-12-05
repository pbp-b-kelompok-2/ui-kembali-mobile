import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:ui_kembali_mobile/config.dart';
import 'package:ui_kembali_mobile/models/user_profile.dart';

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
  ApiClient({
    http.Client? client,
    this.baseUrl = apiBaseUrl,
    Future<String> Function(Uri authUri)? ssoLauncher,
  }) : _client = client ?? http.Client(),
       _ssoLauncher = ssoLauncher ?? _launchSso;

  final http.Client _client;
  final String baseUrl;
  final Future<String> Function(Uri authUri) _ssoLauncher;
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

  static Future<String> _launchSso(Uri authUri) => FlutterWebAuth2.authenticate(
    url: authUri.toString(),
    callbackUrlScheme: 'uikembali',
  );

  String _randomUrlSafe(int byteLength) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Complete CAS in the system browser and exchange its PKCE-bound code.
  Future<String> authenticateWithSso() async {
    final state = _randomUrlSafe(32);
    final verifier = _randomUrlSafe(48);
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final authUri = Uri.parse('$baseUrl/auth/mobile/start/').replace(
      queryParameters: {
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );
    final callback = Uri.tryParse(await _ssoLauncher(authUri));
    if (callback == null || callback.scheme != 'uikembali') {
      throw const ApiException(400, 'Callback login SSO tidak valid.');
    }
    if (callback.queryParameters['state'] != state) {
      throw const ApiException(400, 'State login SSO tidak cocok.');
    }
    final error = callback.queryParameters['error'];
    if (error != null) {
      throw ApiException(401, 'Login SSO gagal ($error).');
    }
    final code = callback.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw const ApiException(400, 'Callback SSO tidak berisi kode login.');
    }

    final response = await _client.post(
      _uri('/api/v1/auth/token/'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: jsonEncode({'code': code, 'code_verifier': verifier}),
    );
    _ensureSuccess(response);

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic> || decoded['token'] is! String) {
      throw const FormatException(
        'Respons token DRF tidak memiliki field token.',
      );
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

  Future<UserProfile> fetchProfile() async {
    final response = await _client.get(
      _uri('/api/v1/auth/profile/'),
      headers: authHeaders,
    );
    _ensureSuccess(response);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Respons profil bukan object JSON.');
    }
    return UserProfile.fromJson(decoded);
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    throw ApiException(
      response.statusCode,
      body.isEmpty ? 'HTTP ${response.statusCode}' : body,
    );
  }
}
