import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Handles the SSO callback and the token exchange with Django.
class AuthApi {
  AuthApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  Future<String> obtainToken() async {
    try {
      final verifier = _randomValue();
      final state = _randomValue();
      final challenge = _base64Url(sha256.convert(utf8.encode(verifier)).bytes);
      final loginUri = Uri.parse('$_baseUrl/auth/mobile/start/').replace(
        queryParameters: {
          'state': state,
          'code_challenge': challenge,
          'code_challenge_method': 'S256',
        },
      );

      final callback = await FlutterWebAuth2.authenticate(
        url: loginUri.toString(),
        callbackUrlScheme: 'uikembali',
      );
      final parameters = Uri.parse(callback).queryParameters;
      if (parameters['state'] != state) {
        throw const AuthException('Sesi login tidak cocok. Coba masuk lagi.');
      }
      if (parameters.containsKey('error')) {
        throw const AuthException('Login SSO gagal. Coba masuk lagi.');
      }

      final code = parameters['code'];
      if (code == null || code.isEmpty) {
        throw const AuthException(
          'Kode login tidak ditemukan. Coba masuk lagi.',
        );
      }

      final response = await _client.post(
        Uri.parse('$_baseUrl/api/v1/auth/token/'),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'code': code, 'code_verifier': verifier}),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const AuthException(
          'Token login tidak bisa diperoleh. Coba lagi.',
        );
      }

      final payload = jsonDecode(utf8.decode(response.bodyBytes));
      if (payload is! Map<String, dynamic> || payload['token'] is! String) {
        throw const AuthException('Respons login server tidak valid.');
      }
      return payload['token'] as String;
    } on AuthException {
      rethrow;
    } on FormatException {
      throw const AuthException('Respons login server tidak valid.');
    } on Exception {
      throw const AuthException('Login gagal. Periksa koneksi lalu coba lagi.');
    }
  }

  Future<void> logout({required String token}) async {
    try {
      final response = await _client.post(
        Uri.parse('$_baseUrl/api/v1/auth/logout/'),
        headers: {'Authorization': 'Token $token'},
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const AuthException('Tidak bisa mencabut token dari server.');
      }
    } on AuthException {
      rethrow;
    } on Exception {
      throw const AuthException('Tidak bisa terhubung ke server saat keluar.');
    }
  }

  String _randomValue() {
    final bytes = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    return _base64Url(bytes);
  }

  String _base64Url(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');
}
