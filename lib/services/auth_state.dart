import 'package:flutter/foundation.dart';
import 'package:ui_kembali_mobile/services/api_client.dart';

/// Holds the in-memory authentication token for the current session.
class AuthState extends ChangeNotifier {
  AuthState(this._apiClient, {String? initialToken}) : _token = initialToken {
    _apiClient.setToken(initialToken);
  }

  final ApiClient _apiClient;
  String? _token;

  String? get token => _token;
  bool get isLoggedIn => _token?.isNotEmpty == true;

  Future<void> login(String username, String password) async {
    final newToken = await _apiClient.obtainToken(username.trim(), password);
    _apiClient.setToken(newToken);
    _token = newToken;
    notifyListeners();
  }

  Future<void> logout() async {
    final current = _token;
    if (current == null || current.isEmpty) return;

    try {
      await _apiClient.logout(token: current);
    } on ApiException {
      // The local session must be cleared even if the server rejects logout.
    } finally {
      _token = null;
      _apiClient.setToken(null);
      notifyListeners();
    }
  }
}
