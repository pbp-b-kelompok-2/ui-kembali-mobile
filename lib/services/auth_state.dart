import 'package:flutter/foundation.dart';

import 'auth_api.dart';

export 'auth_api.dart' show AuthException;

/// Holds the in-memory token for the current mobile session.
class AuthState extends ChangeNotifier {
  AuthState({AuthApi? api, String? initialToken})
    : _api = api ?? AuthApi(),
      _token = initialToken;

  final AuthApi _api;
  String? _token;
  bool _isBusy = false;

  String? get token => _token;
  bool get isAuthenticated => _token != null;
  bool get isBusy => _isBusy;

  Future<void> signIn() async {
    if (_isBusy) return;

    _setBusy(true);
    try {
      _token = await _api.obtainToken();
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> signOut() async {
    final currentToken = _token;
    if (currentToken == null) return;

    try {
      await _api.logout(token: currentToken);
    } finally {
      _token = null;
      notifyListeners();
    }
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }
}
