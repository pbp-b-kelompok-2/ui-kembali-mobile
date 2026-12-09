import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../screens/login_screen.dart';
import '../screens/profile/fill_profile_page.dart';
import '../services/auth_state.dart';
import '../services/profile_api.dart';

/// Opens [LoginScreen] when a protected action needs an authenticated user.
Future<bool> ensureLoggedIn(BuildContext context) async {
  final authState = context.read<AuthState>();
  if (!authState.isAuthenticated) {
    final loggedIn = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (loggedIn != true) return false;
  }

  // Resolve unknown status too, so leaving the login screen after a profile
  // lookup error cannot grant access to a protected action.
  if (authState.isProfileComplete == null) {
    try {
      final profile = await ProfileApi(
        tokenProvider: () => authState.token,
      ).fetchProfile();
      authState.setProfileComplete(profile.isComplete == true);
    } on ProfileApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
      return false;
    }
  }

  if (authState.isProfileComplete == true) return true;
  if (!context.mounted) return false;

  final completed = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => const FillProfilePage()),
  );
  return completed == true && authState.isProfileComplete == true;
}
