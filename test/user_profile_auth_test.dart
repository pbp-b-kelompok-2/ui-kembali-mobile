import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ui_kembali_mobile/models/user_profile.dart';
import 'package:ui_kembali_mobile/services/auth_api.dart';
import 'package:ui_kembali_mobile/services/auth_state.dart';
import 'package:ui_kembali_mobile/services/profile_api.dart';

Map<String, dynamic> _profileJson({bool isComplete = true}) => {
  'username': 'mahasiswa',
  'nama': 'Nama Mahasiswa',
  'peran': 'MAHASISWA',
  'faculty': 'Fakultas Ilmu Komputer',
  'pfp_url': '',
  'no_hp': '081234567890',
  'angkatan': '2024',
  'nama_panggilan': 'Nadia',
  'bio': 'Suka membaca',
  'titik_favorit': 'Perpustakaan UI',
  'is_complete': isComplete,
};

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

class _FakeAuthApi extends AuthApi {
  _FakeAuthApi({this.logoutError}) : token = 'session-token';

  final String token;
  final AuthException? logoutError;
  String? loggedOutToken;

  @override
  Future<String> obtainToken() async => token;

  @override
  Future<void> logout({required String token}) async {
    loggedOutToken = token;
    if (logoutError case final error?) throw error;
  }
}

void main() {
  group('UserProfile', () {
    test('parses profile fields and completion status', () {
      final profile = UserProfile.fromJson(_profileJson(isComplete: false));

      expect(profile.username, 'mahasiswa');
      expect(profile.namaPanggilan, 'Nadia');
      expect(profile.noHp, '081234567890');
      expect(profile.isComplete, isFalse);
    });

    test('serializes only fields accepted for profile editing', () {
      final json = UserProfile.fromJson(_profileJson()).toJson();

      expect(json, {
        'nama': 'Nama Mahasiswa',
        'no_hp': '081234567890',
        'nama_panggilan': 'Nadia',
        'bio': 'Suka membaca',
        'titik_favorit': 'Perpustakaan UI',
      });
    });
  });

  group('ProfileApi', () {
    test('fetches the signed-in profile with its token', () async {
      late http.Request request;
      final api = ProfileApi(
        baseUrl: 'http://test',
        tokenProvider: () => 'session-token',
        client: MockClient((incoming) async {
          request = incoming;
          return _json(_profileJson());
        }),
      );

      final profile = await api.fetchProfile();

      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/auth/profile/');
      expect(request.headers['Authorization'], 'Token session-token');
      expect(profile.username, 'mahasiswa');
    });

    test('edits profile fields using an authenticated JSON PATCH', () async {
      late http.Request request;
      final api = ProfileApi(
        baseUrl: 'http://test',
        tokenProvider: () => 'session-token',
        client: MockClient((incoming) async {
          request = incoming;
          return _json(_profileJson());
        }),
      );

      await api.editProfile(namaPanggilan: 'Nad', bio: 'Hobi membaca');

      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/v1/auth/profile/edit/');
      expect(request.headers['Authorization'], 'Token session-token');
      expect(jsonDecode(request.body), {
        'nama_panggilan': 'Nad',
        'bio': 'Hobi membaca',
      });
    });

    test('completes a profile with a multipart photo upload', () async {
      late http.Request request;
      final api = ProfileApi(
        baseUrl: 'http://test',
        tokenProvider: () => 'session-token',
        client: MockClient((incoming) async {
          request = incoming;
          return _json(_profileJson());
        }),
      );

      await api.completeProfile(
        namaPanggilan: 'Nadia',
        pfpBytes: Uint8List.fromList([1, 2, 3]),
        pfpFilename: 'avatar.jpg',
      );

      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/v1/auth/profile/fill/');
      expect(request.headers['Authorization'], 'Token session-token');
      expect(request.headers['Content-Type'], startsWith('multipart/form-data'));
      expect(request.body, contains('name="nama_panggilan"'));
      expect(request.body, contains('filename="avatar.jpg"'));
      expect(request.body, contains('name="pfp"'));
    });

    test('marks a guest 401 response as requiring login', () async {
      final api = ProfileApi(
        baseUrl: 'http://test',
        tokenProvider: () => null,
        client: MockClient((_) async => _json({'detail': 'Unauthorized'}, 401)),
      );

      await expectLater(
        api.fetchProfile(),
        throwsA(
          isA<ProfileApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having((error) => error.needsLogin, 'needsLogin', isTrue),
        ),
      );
    });
  });

  group('AuthState', () {
    test('signs in and exposes the returned token', () async {
      final state = AuthState(api: _FakeAuthApi());
      var notifications = 0;
      state.addListener(() => notifications++);

      await state.signIn();

      expect(state.token, 'session-token');
      expect(state.isAuthenticated, isTrue);
      expect(state.isBusy, isFalse);
      expect(notifications, 3); // busy on, token changed, busy off
    });

    test('clears the session after sign out', () async {
      final api = _FakeAuthApi();
      final state = AuthState(api: api, initialToken: 'session-token');
      state.setProfileComplete(true);

      await state.signOut();

      expect(api.loggedOutToken, 'session-token');
      expect(state.token, isNull);
      expect(state.isAuthenticated, isFalse);
      expect(state.isProfileComplete, isNull);
    });

    test('clears local session even when server logout fails', () async {
      final api = _FakeAuthApi(
        logoutError: const AuthException('logout failed'),
      );
      final state = AuthState(api: api, initialToken: 'session-token');

      await expectLater(state.signOut(), throwsA(isA<AuthException>()));

      expect(state.token, isNull);
    });
  });
}
