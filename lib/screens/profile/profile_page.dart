import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../models/user_profile.dart';
import '../../services/auth_state.dart';
import '../../services/chat_api.dart';
import '../../services/katalog_api.dart';
import '../../services/profile_api.dart';
import '../../services/review_report_api.dart';
import '../../theme.dart';
import '../../widgets/auth_guard.dart';
import '../katalog/my_items_page.dart';
import '../review_report/review_report_page.dart';

/// Profile screen that loads the signed-in user's profile from the API.
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    this.isActive = false,
    this.onBack,
    this.onTransactions,
    this.api,
    this.chatApi,
    this.profileApi,
    this.reviewApi,
  });

  final bool isActive;
  final VoidCallback? onBack;
  final VoidCallback? onTransactions;
  final KatalogApi? api;
  final ChatApi? chatApi;
  final ProfileApi? profileApi;
  final ReviewReportApi? reviewApi;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _profileFormKey = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _phone = TextEditingController();
  final _meetingPoint = TextEditingController();
  final _bio = TextEditingController();
  UserProfile? _profile;
  Future<UserProfile?>? _profileFuture;
  Future<_ProfileStats>? _statsFuture;
  String? _loadedToken;
  bool _isSavingProfile = false;
  Uint8List? _pfpBytes;
  String? _pfpFilename;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncProfileForCurrentToken();
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _syncProfileForCurrentToken(forceReload: true);
    }
  }

  void _syncProfileForCurrentToken({bool forceReload = false}) {
    final token = context.read<AuthState>().token;
    if (token != _loadedToken || forceReload) {
      _loadedToken = token;
      if (token == null) {
        _clearProfile();
        _profileFuture = Future.value(null);
        _statsFuture = Future.value(const _ProfileStats(
          averageRating: null,
          reviewCount: 0,
          completedTransactions: 0,
        ));
      } else {
        _profileFuture = _fetchProfile();
        _statsFuture = _fetchProfileStats();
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
    final future = _fetchProfile();
    final statsFuture = _fetchProfileStats();
    setState(() {
      _profileFuture = future;
      _statsFuture = statsFuture;
    });
    try {
      await Future.wait([future, statsFuture]);
    } catch (_) {
      // FutureBuilder displays the request error.
    }
  }

  Future<_ProfileStats> _fetchProfileStats() async {
    final authState = context.read<AuthState>();
    final api = widget.reviewApi ??
        ReviewReportApi(tokenProvider: () => authState.token);
    final profile = await (_profileFuture ?? _fetchProfile());
    final firstPage = await api.fetchTransactions();
    final transactions = [...firstPage.results];
    for (var page = firstPage.page + 1; page <= firstPage.numPages; page++) {
      transactions.addAll((await api.fetchTransactions(page: page)).results);
    }

    final completed =
        transactions.where((transaction) => transaction.isFinished).length;
    final ownUserId = profile?.userId;
    if (ownUserId == null) {
      return _ProfileStats(
        averageRating: null,
        reviewCount: 0,
        completedTransactions: completed,
      );
    }

    final reviews = await api.fetchUserReviews(ownUserId);
    return _ProfileStats(
      averageRating: reviews.summary?.average,
      reviewCount: reviews.summary?.count ?? reviews.count,
      completedTransactions: completed,
    );
  }

  Future<void> _saveProfile() async {
    if (_isSavingProfile || !await ensureLoggedIn(context) || !mounted) return;

    final authState = context.read<AuthState>();
    setState(() => _isSavingProfile = true);
    try {
      final api = widget.profileApi ??
          ProfileApi(tokenProvider: () => authState.token);
      final profile = await api.editProfile(
        namaPanggilan: _nickname.text.trim(),
        noHp: _phone.text.trim(),
        titikFavorit: _meetingPoint.text.trim(),
        bio: _bio.text.trim(),
        pfpBytes: _pfpBytes,
        pfpFilename: _pfpFilename,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _profileFuture = Future.value(profile);
        _statsFuture = _fetchProfileStats();
        _nickname.text = profile.namaPanggilan;
        _phone.text = profile.noHp;
        _meetingPoint.text = profile.titikFavorit;
        _bio.text = profile.bio;
        _pfpBytes = null;
        _pfpFilename = null;
        _isSavingProfile = false;
      });
      _showMessage('Perubahan profil berhasil disimpan.');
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
    setState(() {
      _pfpBytes = null;
      _pfpFilename = photo.name;
    });
    final bytes = await photo.readAsBytes();
    if (!mounted) return;
    setState(() => _pfpBytes = bytes);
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

  Future<void> _openMyItems() async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    final authState = context.read<AuthState>();
    final api = widget.api ?? KatalogApi(tokenProvider: () => authState.token);
    final chatApi = widget.chatApi ?? ChatApi(tokenProvider: () => authState.token);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MyItemsPage(api: api, chatApi: chatApi)),
    );
  }

  Future<void> _openReviewsAndReports() async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    final authState = context.read<AuthState>();
    final api =
        widget.reviewApi ??
        ReviewReportApi(tokenProvider: () => authState.token);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReviewReportPage(api: api)),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthState>();
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _PageHeader(onBack: widget.onBack),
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
                          _IdentityCard(
                            profile: profile,
                            statsFuture: _statsFuture,
                          ),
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
                          _OutlineAction(
                            label: authState.isBusy
                                ? 'Menghubungkan...'
                                : authState.isAuthenticated
                                    ? 'Keluar dari akun'
                                    : 'Masuk dengan SSO UI',
                            onPressed: authState.isBusy
                                ? null
                                : () async {
                                    try {
                                      if (authState.isAuthenticated) {
                                        await authState.signOut();
                                        if (!mounted) return;
                                        final loggedIn = await ensureLoggedIn(context);
                                        if (!mounted) return;
                                        if (loggedIn) {
                                          _showMessage('Berhasil masuk.');
                                        } else {
                                          widget.onBack?.call();
                                        }
                                      } else {
                                        final loggedIn = await ensureLoggedIn(context);
                                        if (!mounted) return;
                                        if (loggedIn) {
                                          _showMessage('Berhasil masuk.');
                                        } else {
                                          widget.onBack?.call();
                                        }
                                      }
                                    } on AuthException catch (error) {
                                      if (mounted) _showMessage(error.message);
                                    }
                                  },
                          ),
                          const SizedBox(height: 16),
                          _OutlineAction(
                            label: 'Barang saya',
                            onPressed: _openMyItems,
                          ),
                          const SizedBox(height: 16),
                          _OutlineAction(
                            label: 'Riwayat transaksi',
                            onPressed: widget.onTransactions,
                          ),
                          const SizedBox(height: 16),
                          _OutlineAction(
                            label: 'Ulasan & laporan',
                            onPressed: _openReviewsAndReports,
                          ),
                          const SizedBox(height: 18),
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
                          const SizedBox(height: 24),
                          Form(
                            key: _profileFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                  existingUrl: _profile?.pfpUrl,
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
                                    _isSavingProfile ? 'Menyimpan...' : 'Simpan perubahan',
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
            'Profil saya',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({this.profile, this.statsFuture});

  final UserProfile? profile;
  final Future<_ProfileStats>? statsFuture;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  profile?.nama ?? 'Profil saya',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ),
              if (profile?.pfpUrl?.isNotEmpty == true) ...[
                const SizedBox(width: 12),
                ClipOval(
                  child: Image.network(
                    Uri.parse(apiBaseUrl).resolve(profile!.pfpUrl!).toString(),
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 56,
                      height: 56,
                      color: AppColors.surface,
                      alignment: Alignment.center,
                      child: const Icon(Icons.person_outline, color: AppColors.muted),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            [profile?.faculty, profile?.angkatan]
                .whereType<String>()
                .where((value) => value.isNotEmpty)
                .join(' · '),
            style: TextStyle(color: AppColors.inkSoft, fontSize: 14),
          ),
          const SizedBox(height: 12),
          FutureBuilder<_ProfileStats>(
            future: statsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox.shrink();
              }
              if (!snapshot.hasData) {
                return const _NoProfileReviewsLabel();
              }

              final stats = snapshot.data;
              final statLabels = <String>[];
              if (stats!.averageRating != null) {
                final rating = stats.averageRating!
                    .toStringAsFixed(1)
                    .replaceAll('.', ',');
                statLabels.add('$rating ${String.fromCharCode(0x2605)}');
              }
              if (stats.completedTransactions > 0) {
                statLabels.add('${stats.completedTransactions} transaksi');
              }
              if (stats.reviewCount > 0) {
                statLabels.add('${stats.reviewCount} ulasan');
              }

              if (statLabels.isEmpty) {
                return const _NoProfileReviewsLabel();
              }
              return Wrap(
                spacing: 20,
                runSpacing: 6,
                children: statLabels.map(_StatText.new).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NoProfileReviewsLabel extends StatelessWidget {
  const _NoProfileReviewsLabel();

  @override
  Widget build(BuildContext context) => const Text(
        'Belum ada ulasan',
        style: TextStyle(
          color: AppColors.greenDark,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      );
}

class _ProfileStats {
  const _ProfileStats({
    required this.averageRating,
    required this.reviewCount,
    required this.completedTransactions,
  });

  final double? averageRating;
  final int reviewCount;
  final int completedTransactions;
}

class _StatText extends StatelessWidget {
  const _StatText(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: const TextStyle(
          color: AppColors.greenDark,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      );
}

class _OutlineAction extends StatelessWidget {
  const _OutlineAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(46),
          foregroundColor: AppColors.greenDark,
          backgroundColor: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      );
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
