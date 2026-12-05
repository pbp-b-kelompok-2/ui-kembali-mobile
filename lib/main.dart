import 'package:material_ui/material_ui.dart';
import 'package:ui_kembali_mobile/services/api_client.dart';
import 'package:ui_kembali_mobile/services/auth_state.dart';

import 'screens/home_shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final authState = AuthState(ApiClient());
  await authState.restoreSession();
  runApp(UIKembaliApp(authState: authState));
}

class UIKembaliApp extends StatelessWidget {
  const UIKembaliApp({super.key, required this.authState});

  final AuthState authState;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UIKembali',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: HomeShell(authState: authState),
    );
  }
}
