import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../screens/login_screen.dart';
import '../services/auth_state.dart';

/// Opens [LoginScreen] when a protected action needs an authenticated user.
Future<bool> ensureLoggedIn(BuildContext context) async {
  if (context.read<AuthState>().isAuthenticated) return true;

  final loggedIn = await Navigator.of(context)
      .push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
  return loggedIn ?? false;
}
