import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/auth_state.dart';
import '../services/profile_api.dart';
import '../theme.dart';

/// Opens UI SSO and returns `true` when the mobile token is ready.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isSubmitting = false;

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    try {
      final authState = context.read<AuthState>();
      await authState.signIn();
      final profile = await ProfileApi(
        tokenProvider: () => authState.token,
      ).fetchProfile();
      authState.setProfileComplete(profile.isComplete);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ProfileApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Masuk')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              const Icon(
                Icons.verified_user_outlined,
                color: AppColors.greenDark,
                size: 48,
              ),
              const SizedBox(height: 16),
              const Text(
                'Masuk dengan akun UI',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Gunakan SSO UI untuk memasang barang, mengajukan barang, dan melihat transaksi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkSoft),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.yellow,
                  foregroundColor: AppColors.ink,
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Masuk dengan SSO UI'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
