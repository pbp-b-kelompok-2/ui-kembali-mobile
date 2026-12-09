import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../models/user_profile.dart';
import '../../services/auth_state.dart';
import '../../services/profile_api.dart';
import '../../theme.dart';

/// Required profile completion screen for a newly signed-in user.
class FillProfilePage extends StatefulWidget {
  const FillProfilePage({
    super.key,
    this.profileApi,
  });

  final ProfileApi? profileApi;

  @override
  State<FillProfilePage> createState() => _FillProfilePageState();
}

class _FillProfilePageState extends State<FillProfilePage> {
  final _profileFormKey = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _phone = TextEditingController();
  final _meetingPoint = TextEditingController();
  final _bio = TextEditingController();
  UserProfile? _profile;
  Future<UserProfile?>? _profileFuture;
  String? _loadedToken;
  bool _isSavingProfile = false;
  Uint8List? _pfpBytes;
  String? _pfpFilename;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final token = context.read<AuthState>().token;
    if (token != _loadedToken) {
      _loadedToken = token;
      if (token == null) {
        _clearProfile();
        _profileFuture = Future.value(null);
      } else {
        _profileFuture = _fetchProfile();
      }
    }
  }

  Future<UserProfile> _fetchProfile() async {
    final authState = context.read<AuthState>();
    final api =
        widget.profileApi ?? ProfileApi(tokenProvider: () => authState.token);
    final profile = await api.fetchProfile();
    if (!mounted || authState.token != _loadedToken) return profile;
    _profile = profile;
    _nickname.text = profile.namaPanggilan;
    _phone.text = profile.noHp;
    _meetingPoint.text = profile.titikFavorit;
    _bio.text = profile.bio;
    return profile;
  }

  Future<void> _refreshProfile() async {
    final token = context.read<AuthState>().token;
    if (token == null) {
      setState(() => _profileFuture = Future.value(null));
      return;
    }
    final future = _fetchProfile();
    setState(() => _profileFuture = future);
    try {
      await future;
    } catch (_) {
      // FutureBuilder displays the request error.
    }
  }

  Future<void> _saveProfile() async {
    if (_isSavingProfile || !mounted) return;

    final authState = context.read<AuthState>();
    setState(() => _isSavingProfile = true);
    try {
      final api = widget.profileApi ??
          ProfileApi(tokenProvider: () => authState.token);
      await api.completeProfile(
        namaPanggilan: _nickname.text.trim(),
        noHp: _phone.text.trim(),
        titikFavorit: _meetingPoint.text.trim(),
        bio: _bio.text.trim(),
        pfpBytes: _pfpBytes,
        pfpFilename: _pfpFilename,
      );
      final profile = await api.fetchProfile();
      if (!mounted) return;
      final isComplete = profile.isComplete == true;
      authState.setProfileComplete(isComplete);
      setState(() {
        _profile = profile;
        _profileFuture = Future.value(profile);
        _nickname.text = profile.namaPanggilan;
        _phone.text = profile.noHp;
        _meetingPoint.text = profile.titikFavorit;
        _bio.text = profile.bio;
        _pfpBytes = null;
        _pfpFilename = null;
        _isSavingProfile = false;
      });
      if (isComplete) {
        Navigator.of(context).pop(true);
      } else {
        _showMessage('Profil belum lengkap. Periksa kembali data yang diisi.');
      }
    } on ProfileApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSavingProfile = false);
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSavingProfile = false);
      _showMessage('Profil tidak bisa disimpan.');
    }
  }

  Future<void> _pickProfilePhoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (photo == null || !mounted) return;
    final bytes = await photo.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pfpBytes = bytes;
      _pfpFilename = photo.name;
    });
  }

  void _clearProfile() {
    _profile = null;
    _pfpBytes = null;
    _pfpFilename = null;
    _nickname.clear();
    _phone.clear();
    _meetingPoint.clear();
    _bio.clear();
  }

  @override
  void dispose() {
    _nickname.dispose();
    _phone.dispose();
    _meetingPoint.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _PageHeader(onBack: () => Navigator.of(context).pop(false)),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshProfile,
                child: FutureBuilder<UserProfile?>(
                  future: _profileFuture,
                  builder: (context, snapshot) {
                    final profile = snapshot.data ?? _profile;
                    return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (snapshot.connectionState == ConnectionState.waiting) ...[
                      const SizedBox(height: 12),
                      const Center(child: CircularProgressIndicator()),
                    ],
                    if (snapshot.hasError) ...[
                      const SizedBox(height: 12),
                      Text(
                        snapshot.error is ProfileApiException
                            ? (snapshot.error as ProfileApiException).message
                            : 'Profil tidak bisa dimuat.',
                        style: const TextStyle(color: AppColors.inkSoft),
                      ),
                      TextButton(
                        onPressed: _refreshProfile,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'Informasi profil',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Nama dan fakultas disinkronkan dari UI SSO.',
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 14),
                    ),
                    const SizedBox(height: 18),
                    const _ProfileLabel('Nama lengkap'),
                    const SizedBox(height: 8),
                    _ReadOnlyField(value: profile?.nama ?? '—'),
                    const SizedBox(height: 24),
                    const _ProfileLabel('Program studi'),
                    const SizedBox(height: 8),
                    _ReadOnlyField(value: profile?.faculty ?? '—'),
                    const SizedBox(height: 24),
                    const _ProfileLabel('Angkatan'),
                    const SizedBox(height: 8),
                    _ReadOnlyField(value: profile?.angkatan ?? '—'),
                    const SizedBox(height: 24),
                    Form(
                      key: _profileFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _ProfileLabel('Nama panggilan'),
                          const SizedBox(height: 8),
                          _EditableField(
                            controller: _nickname,
                            validator: (value) => value == null || value.trim().isEmpty || !RegExp(r"^(?=(?:.*[A-Za-z]){3})[A-Za-z]+(?: [A-Za-z]+)*$").hasMatch(value.trim())
                                ? 'Nama panggilan wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 24),
                          const _ProfileLabel('Nomor WhatsApp'),
                          const SizedBox(height: 8),
                          _EditableField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            validator: (value) => value == null || !RegExp(r'^(\+62|62|0)8[0-9]{8,12}$').hasMatch(value)
                                ? 'Format No Hp tidak sesuai' : null,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Nomor hanya terlihat setelah transaksi disetujui.',
                            style: TextStyle(color: AppColors.inkSoft, fontSize: 11),
                          ),
                          const SizedBox(height: 20),
                          const _ProfileLabel('Titik temu favorit'),
                          const SizedBox(height: 8),
                          _EditableField(controller: _meetingPoint),
                          const SizedBox(height: 20),
                          const _ProfileLabel('Bio'),
                          const SizedBox(height: 8),
                          _BioField(controller: _bio),
                          const SizedBox(height: 20),
                          const _ProfileLabel('Foto profil'),
                          const SizedBox(height: 8),
                          _ProfilePhotoField(
                            bytes: _pfpBytes,
                            filename: _pfpFilename,
                            existingUrl: profile?.pfpUrl,
                            onTap: _pickProfilePhoto,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.yellow,
                              foregroundColor: AppColors.ink,
                              minimumSize: const Size.fromHeight(48),
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            onPressed: _isSavingProfile
                                ? null
                                : () {
                                    if (_profileFormKey.currentState!.validate()) {
                                      _saveProfile();
                                    }
                                  },
                            child: Text(
                              _isSavingProfile ? 'Menyimpan...' : 'Lengkapi profil',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          const SizedBox(width: 8),
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new, size: 18),
            color: AppColors.greenDark,
            tooltip: 'Kembali',
          ),
          const SizedBox(width: 2),
          const Text(
            'Lengkapi profil sebelum melanjutkan',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileLabel extends StatelessWidget {
  const _ProfileLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      );
}

class _ProfilePhotoField extends StatelessWidget {
  const _ProfilePhotoField({
    required this.bytes,
    required this.filename,
    required this.existingUrl,
    required this.onTap,
  });

  final Uint8List? bytes;
  final String? filename;
  final String? existingUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: bytes != null
                      ? Image.memory(bytes!, fit: BoxFit.cover)
                      : existingUrl?.isNotEmpty == true
                          ? Image.network(
                              Uri.parse(apiBaseUrl).resolve(existingUrl!).toString(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const _PhotoInputPlaceholder(),
                            )
                          : const _PhotoInputPlaceholder(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  filename ?? 'Pilih foto profil',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.inkSoft, fontSize: 14),
                ),
              ),
              const Icon(Icons.upload_file_outlined, color: AppColors.greenDark),
            ],
          ),
        ),
      );
}

class _PhotoInputPlaceholder extends StatelessWidget {
  const _PhotoInputPlaceholder();

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: AppColors.subtle,
        child: Center(child: Icon(Icons.person_outline, color: AppColors.muted)),
      );
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) => _FieldContainer(
        child: Text(value, style: const TextStyle(color: AppColors.inkSoft, fontSize: 14)),
      );
}

class _EditableField extends StatelessWidget {
  const _EditableField({required this.controller, this.keyboardType, this.validator});

  final TextEditingController controller;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) => FormField<String>(
        initialValue: controller.text,
        validator: validator,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FieldContainer(
              child: TextField(
                controller: controller,
                keyboardType: keyboardType,
                onChanged: state.didChange,
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 14),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            SizedBox(
              height: 18,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  state.errorText ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _FieldContainer extends StatelessWidget {
  const _FieldContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 46),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );
}

class _BioField extends StatelessWidget {
  const _BioField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            TextFormField(
              controller: controller,
              minLines: 2,
              maxLines: 3,
              maxLength: 160,
              style: const TextStyle(color: AppColors.ink, fontSize: 14, height: 1.5),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                counterText: '',
              ),
            ),
          ],
        ),
      );
}

