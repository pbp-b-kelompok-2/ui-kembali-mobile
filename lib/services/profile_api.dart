import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/user_profile.dart';

class ProfileApiException implements Exception {
  const ProfileApiException(this.message, {this.statusCode, this.needsLogin = false});

  final String message;
  final int? statusCode;
  final bool needsLogin;

  @override
  String toString() => message;
}

/// Calls the authenticated profile endpoints in `auth_ssoui.api_urls`.
class ProfileApi {
  ProfileApi({
    http.Client? client,
    String? baseUrl,
    String? Function()? tokenProvider,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? apiBaseUrl,
       _tokenProvider = tokenProvider;

  final http.Client _client;
  final String _baseUrl;
  final String? Function()? _tokenProvider;

  Map<String, String> _headers({bool hasJsonBody = false}) {
    final token = _tokenProvider?.call();
    return {
      'Accept': 'application/json',
      if (hasJsonBody) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Token $token',
    };
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  /// `GET /api/profile/` returns the signed-in user's profile.
  Future<UserProfile> fetchProfile() async {
    final json = await _get(_uri('/api/profile/'));
    return UserProfile.fromJson(json);
  }

  /// `PATCH /api/profile/edit/` updates fields allowed by ProfileEditSerializer.
  Future<UserProfile> editProfile({
    String? namaPanggilan,
    String? noHp,
    String? titikFavorit,
    String? bio,
    Uint8List? pfpBytes,
    String? pfpFilename,
  }) => _saveProfile(
    path: '/api/profile/edit/',
    namaPanggilan: namaPanggilan,
    noHp: noHp,
    titikFavorit: titikFavorit,
    bio: bio,
    pfpBytes: pfpBytes,
    pfpFilename: pfpFilename,
  );

  /// `PATCH /api/profile/fill/` completes an incomplete SSO profile.
  Future<UserProfile> completeProfile({
    String? namaPanggilan,
    String? noHp,
    String? titikFavorit,
    String? bio,
    Uint8List? pfpBytes,
    String? pfpFilename,
  }) => _saveProfile(
    path: '/api/profile/fill/',
    namaPanggilan: namaPanggilan,
    noHp: noHp,
    titikFavorit: titikFavorit,
    bio: bio,
    pfpBytes: pfpBytes,
    pfpFilename: pfpFilename,
  );

  Future<UserProfile> _saveProfile({
    required String path,
    String? namaPanggilan,
    String? noHp,
    String? titikFavorit,
    String? bio,
    Uint8List? pfpBytes,
    String? pfpFilename,
  }) async {
    try {
      final fields = <String, String>{
        if (namaPanggilan != null) 'nama_panggilan': namaPanggilan,
        if (noHp != null) 'no_hp': noHp,
        if (titikFavorit != null) 'titik_favorit': titikFavorit,
        if (bio != null) 'bio': bio,
      };

      final http.BaseRequest request;
      if (pfpBytes != null) {
        final multipart = http.MultipartRequest('PATCH', _uri(path))
          ..headers.addAll(_headers())
          ..fields.addAll(fields)
          ..files.add(http.MultipartFile.fromBytes(
            'pfp',
            pfpBytes,
            filename: pfpFilename ?? 'profile.jpg',
          ));
        request = multipart;
      } else {
        request = http.Request('PATCH', _uri(path))
          ..headers.addAll(_headers(hasJsonBody: true))
          ..body = jsonEncode(fields);
      }

      final response = await http.Response.fromStream(await _client.send(request));
      _ensureSuccess(response);
      return UserProfile.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } on ProfileApiException {
      rethrow;
    } on FormatException {
      throw const ProfileApiException('Respons server tidak valid.');
    } on Exception {
      throw const ProfileApiException('Tidak bisa terhubung ke server.');
    }
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    try {
      final response = await _client.get(uri, headers: _headers());
      _ensureSuccess(response);
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on ProfileApiException {
      rethrow;
    } on FormatException {
      throw const ProfileApiException('Respons server tidak valid.');
    } catch (_) {
      throw const ProfileApiException('Tidak bisa terhubung ke server.');
    }
  }

  void _ensureSuccess(http.Response response) {
    final statusCode = response.statusCode;
    if (statusCode >= 200 && statusCode < 300) return;

    final token = _tokenProvider?.call();
    final isGuest = token == null || token.isEmpty;
    if (statusCode == 401 || (statusCode == 403 && isGuest)) {
      throw ProfileApiException(
        'Masuk dulu untuk melanjutkan.',
        statusCode: statusCode,
        needsLogin: true,
      );
    }
    final message = _serverMessage(response) ?? 'Server membalas HTTP $statusCode.';
    throw ProfileApiException(message, statusCode: statusCode);
  }

  String? _serverMessage(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'] ?? decoded['message'];
        if (detail is String && detail.isNotEmpty) return detail;
        for (final value in decoded.values) {
          if (value is List && value.isNotEmpty) return value.first.toString();
          if (value is String && value.isNotEmpty) return value;
        }
      }
    } on FormatException {
      // Fall back to the HTTP status when the server does not return JSON.
    }
    return null;
  }
}