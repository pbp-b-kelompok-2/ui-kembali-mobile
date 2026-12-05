import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ui_kembali_mobile/models/user_profile.dart';
import 'package:ui_kembali_mobile/services/api_client.dart';

/// Holds the in-memory authentication token for the current session.
class AuthState extends ChangeNotifier {
  AuthState(this._apiClient, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenStorageKey = 'drf_auth_token';

  final ApiClient _apiClient;
  final FlutterSecureStorage _storage;
  String? _token;
  UserProfile? _profile;
  bool _isBusy = false;

  String? get token => _token;
  bool get isLoggedIn => _token?.isNotEmpty == true;
  bool get isBusy => _isBusy;
  UserProfile? get profile => _profile;

  Future<void> restoreSession() async {
    try {
      _token = await _storage.read(key: _tokenStorageKey);
    } catch (_) {
      _token = null;
    }
    _apiClient.setToken(_token);
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    if (!isLoggedIn) return;
    try {
      _profile = await _apiClient.fetchProfile();
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        _token = null;
        _profile = null;
        _apiClient.setToken(null);
        try {
          await _storage.delete(key: _tokenStorageKey);
        } catch (_) {
          // The in-memory session is still cleared if secure storage is unavailable.
        }
      }
    } catch (_) {
      // Keep the local session when the server is temporarily unreachable.
    }
    notifyListeners();
  }

  Future<void> login() async {
    if (_isBusy || isLoggedIn) return;
    _isBusy = true;
    notifyListeners();
    try {
      final newToken = await _apiClient.authenticateWithSso();
      try {
        await _storage.write(key: _tokenStorageKey, value: newToken);
      } catch (_) {
        try {
          await _apiClient.logout(token: newToken);
        } catch (_) {
          // Best-effort revoke if secure persistence fails.
        }
        rethrow;
      }
      _apiClient.setToken(newToken);
      _token = newToken;
      try {
        _profile = await _apiClient.fetchProfile();
      } catch (_) {
        _profile = null;
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final current = _token;
    if (current == null || current.isEmpty || _isBusy) return;
    _isBusy = true;
    notifyListeners();

    try {
      await _apiClient.logout(token: current);
    } finally {
      _token = null;
      _profile = null;
      _apiClient.setToken(null);
      try {
        await _storage.delete(key: _tokenStorageKey);
      } finally {
        _isBusy = false;
        notifyListeners();
      }
    }
  }
}
