import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/forum_post.dart';
import '../../services/forum_api.dart';
import '../../services/auth_state.dart';
import '../../services/profile_api.dart';
import '../../theme.dart';
import '../../widgets/auth_guard.dart';

const _forumSearchDebounce = Duration(milliseconds: 350);
const _forumPageSize = 5;

class ForumPage extends StatefulWidget {
  const ForumPage({super.key, this.api});

  final ForumApi? api;

  @override
  State<ForumPage> createState() => _ForumPageState();
}

class _ForumPageState extends State<ForumPage> {
  late final ForumApi _api = widget.api ?? ForumApi();
  final _searchController = TextEditingController();
  Timer? _debounce;
  late Future<List<ForumPost>> _posts;
  final _scrollController = ScrollController();
  String _search = '';
  String _selectedCategory = '';
  String _selectedSort = 'newest';
  bool _showSavedOnly = false;
  int _currentPage = 1;
  String? _currentUsername;
  String? _observedToken;

  @override
  void initState() {
    super.initState();
    _posts = _api.fetchPosts();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _load({String? search}) {
    final nextSearch = search ?? _search;
    setState(() {
      _search = nextSearch;
      _currentPage = 1;
      _posts = _showSavedOnly
          ? _api.fetchSavedPosts(search: nextSearch)
          : _api.fetchPosts(search: nextSearch);
    });
  }

  void _onSearchChanged(String value) {
    setState(() => _currentPage = 1);
    _debounce?.cancel();
    _debounce = Timer(_forumSearchDebounce, () => _load(search: value));
  }

  Future<void> _openCreatePost() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => ForumCreatePage(api: _api)),
    );
    if (created == true && mounted) _load(search: '');
  }

  Future<void> _openPost(ForumPost post) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ForumDetailPage(
          api: _api,
          post: post,
          currentUsername: _currentUsername,
        ),
      ),
    );
    if (changed == true && mounted) _load(search: _search);
  }

  Future<void> _refresh() async {
    final future = _showSavedOnly
        ? _api.fetchSavedPosts(search: _search)
        : _api.fetchPosts(search: _search);
    setState(() => _posts = future);
    try {
      await future;
    } catch (_) {
      // FutureBuilder renders the request error state.
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = context.watch<AuthState>().token;
    if (token != _observedToken) {
      _observedToken = token;
      _currentUsername = null;
      if (token != null) {
        _loadUsername(token);
      } else if (_showSavedOnly) {
        _showSavedOnly = false;
        _posts = _api.fetchPosts(search: _search);
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Forum Komunitas'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreatePost,
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.ink,
        icon: const Icon(Icons.add),
        label: const Text('Buat postingan'),
      ),
      body: FutureBuilder<List<ForumPost>>(
        future: _posts,
        builder: (context, snapshot) {
          final allPosts = snapshot.data ?? const <ForumPost>[];
          final posts = allPosts
              .where(
                (post) =>
                    _selectedCategory.isEmpty ||
                    post.category == _selectedCategory,
              )
              .toList();
          posts.sort((a, b) {
            if (_selectedSort == 'popular') {
              final byLikes = b.likeCount.compareTo(a.likeCount);
              if (byLikes != 0) return byLikes;
            }
            final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return _selectedSort == 'oldest'
                ? aDate.compareTo(bDate)
                : bDate.compareTo(aDate);
          });
          final pageCount = posts.isEmpty
              ? 1
              : (posts.length + _forumPageSize - 1) ~/ _forumPageSize;
          final page = _currentPage > pageCount ? pageCount : _currentPage;
          final visiblePosts = posts
              .skip((page - 1) * _forumPageSize)
              .take(_forumPageSize)
              .toList();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari diskusi',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _searchController.clear();
                              _load(search: '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.line),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedCategory,
                        isExpanded: true,
                        decoration: _forumInputDecoration('Topik'),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Semua topik'),
                          ),
                          ...forumCategoryLabels.entries.map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          ),
                        ],
                        onChanged: (value) => setState(() {
                          _selectedCategory = value ?? '';
                          _currentPage = 1;
                        }),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedSort,
                        isExpanded: true,
                        decoration: _forumInputDecoration('Urutkan'),
                        items: const [
                          DropdownMenuItem(
                            value: 'newest',
                            child: Text('Terbaru'),
                          ),
                          DropdownMenuItem(
                            value: 'oldest',
                            child: Text('Terlama'),
                          ),
                          DropdownMenuItem(
                            value: 'popular',
                            child: Text('Terpopuler'),
                          ),
                        ],
                        onChanged: (value) => setState(() {
                          _selectedSort = value ?? 'newest';
                          _currentPage = 1;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(_showSavedOnly),
                  initialValue: _showSavedOnly ? 'saved' : 'all',
                  decoration: _forumInputDecoration('Daftar posting'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Semua posting')),
                    DropdownMenuItem(value: 'saved', child: Text('Tersimpan')),
                  ],
                  onChanged: (value) =>
                      unawaited(_setSavedFilter(value == 'saved')),
                ),
                const SizedBox(height: 16),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snapshot.hasError)
                  _ForumMessage(
                    icon: Icons.cloud_off_outlined,
                    message: snapshot.error is ForumApiException
                        ? (snapshot.error! as ForumApiException).message
                        : 'Forum belum dapat dimuat. Periksa koneksi dan alamat API.',
                    actionLabel: 'Coba lagi',
                    onAction: _refresh,
                  )
                else if (posts.isEmpty)
                  _ForumMessage(
                    icon: Icons.forum_outlined,
                    message: allPosts.isEmpty && _search.isEmpty
                        ? (_showSavedOnly
                              ? 'Belum ada postingan tersimpan.'
                              : 'Belum ada diskusi.')
                        : 'Tidak ada diskusi yang cocok dengan filter.',
                    actionLabel: _selectedCategory.isEmpty &&
                            _search.isEmpty &&
                            !_showSavedOnly
                        ? null
                        : 'Reset filter',
                    onAction: _selectedCategory.isEmpty &&
                            _search.isEmpty &&
                            !_showSavedOnly
                        ? null
                        : () {
                            _searchController.clear();
                            setState(() {
                              _selectedCategory = '';
                              _selectedSort = 'newest';
                              _showSavedOnly = false;
                              _currentPage = 1;
                            });
                            _load(search: '');
                          },
                  )
                else
                  ...visiblePosts.map(
                    (post) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _ForumPostCard(
                        post: post,
                        onTap: () => _openPost(post),
                      ),
                    ),
                  ),
                if (!snapshot.hasError &&
                    snapshot.connectionState != ConnectionState.waiting &&
                    posts.isNotEmpty &&
                    pageCount > 1) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Halaman sebelumnya',
                        onPressed: page > 1
                            ? () => _changePage(page - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Halaman $page dari $pageCount'),
                      IconButton(
                        tooltip: 'Halaman berikutnya',
                        onPressed: page < pageCount
                            ? () => _changePage(page + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _loadUsername(String token) async {
    try {
      final profile = await ProfileApi(tokenProvider: () => token)
          .fetchProfile();
      if (mounted && _observedToken == token) {
        setState(() => _currentUsername = profile.username);
      }
    } catch (_) {
      // Ownership controls stay hidden if the current account cannot be loaded.
    }
  }

  Future<void> _setSavedFilter(bool showSaved) async {
    if (showSaved && !await ensureLoggedIn(context)) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted) return;
    setState(() {
      _showSavedOnly = showSaved;
      _currentPage = 1;
      _posts = showSaved
          ? _api.fetchSavedPosts(search: _search)
          : _api.fetchPosts(search: _search);
    });
  }

  void _changePage(int page) {
    setState(() => _currentPage = page);
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }
}

class _ForumPostCard extends StatelessWidget {
  const _ForumPostCard({required this.post, required this.onTap});

  final ForumPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final category = forumCategoryLabels[post.category] ?? 'Lainnya';
    return Card(
      margin: EdgeInsets.zero,
      color: AppColors.surface,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.greenTint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      category,
                      style: const TextStyle(
                        color: AppColors.greenDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (post.createdAt != null)
                    Text(
                      _shortDate(post.createdAt!),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                post.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                post.content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.inkSoft, height: 1.4),
              ),
              if (post.attachments.isNotEmpty) ...[
                const SizedBox(height: 12),
                _ForumMediaGallery(
                  attachments: post.attachments,
                  compact: true,
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.person_outline,
                    size: 16,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      post.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.favorite_border,
                    size: 16,
                    color: AppColors.inkSoft,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${post.likeCount}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.mode_comment_outlined,
                    size: 16,
                    color: AppColors.inkSoft,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${post.commentCount}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ForumCreatePage extends StatefulWidget {
  const ForumCreatePage({super.key, required this.api, this.post});

  final ForumApi api;
  final ForumPost? post;

  @override
  State<ForumCreatePage> createState() => _ForumCreatePageState();
}

class _ForumCreatePageState extends State<ForumCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  String _category = 'TANYA';
  bool _submitting = false;
  String? _error;
  final List<PlatformFile> _selectedMedia = [];

  @override
  void initState() {
    super.initState();
    final post = widget.post;
    if (post != null) {
      _titleController.text = post.title;
      _contentController.text = post.content;
      _category = post.category;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!await ensureLoggedIn(context) || !mounted) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final title = _titleController.text.trim();
      final content = _contentController.text.trim();
      final attachments = <({String name, Uint8List bytes})>[];
      for (final file in _selectedMedia) {
        attachments.add((name: file.name, bytes: await file.readAsBytes()));
      }
      if (widget.post == null) {
        await widget.api.createPost(
          title: title,
          content: content,
          category: _category,
          attachments: attachments,
        );
      } else {
        await widget.api.updatePost(
          id: widget.post!.id,
          title: title,
          content: content,
          category: _category,
          attachments: attachments,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ForumApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) && mounted) {
        await ensureLoggedIn(context);
      }
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickMedia() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.any,
        dialogTitle: 'Pilih gambar atau file',
      );
      if (!mounted || files.isEmpty) return;
      setState(() {
        _selectedMedia.addAll(files);
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Forum attachment picker',
          context: ErrorDescription('while opening the file picker'),
        ),
      );
      if (mounted) {
        setState(() => _error = 'Pemilih file gagal dibuka: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.post == null ? 'Buat posting' : 'Edit posting'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              widget.post == null
                  ? 'Mulai percakapan baru'
                  : 'Perbarui diskusi',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Bagikan pertanyaan, tips, atau pengalamanmu dengan komunitas.',
              style: TextStyle(color: AppColors.inkSoft, height: 1.45),
            ),
            const SizedBox(height: 28),
            const _ForumFieldLabel('Kategori'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: _forumInputDecoration('Pilih kategori'),
              items: forumCategoryLabels.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 22),
            const _ForumFieldLabel('Judul postingan'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titleController,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: _forumInputDecoration('Tulis judul yang jelas'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Judul wajib diisi.'
                  : null,
            ),
            const SizedBox(height: 12),
            const _ForumFieldLabel('Isi diskusi'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _contentController,
              minLines: 7,
              maxLines: 10,
              textCapitalization: TextCapitalization.sentences,
              decoration: _forumInputDecoration(
                'Ceritakan hal yang ingin kamu diskusikan',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Isi diskusi wajib diisi.'
                  : null,
            ),
            const SizedBox(height: 18),
            const _ForumFieldLabel('Lampiran (opsional)'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _submitting ? null : _pickMedia,
              icon: const Icon(Icons.attach_file),
              label: const Text('Pilih satu atau beberapa gambar atau file'),
            ),
            if (_selectedMedia.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 94,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedMedia.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final file = _selectedMedia[index];
                    final extension = file.extension?.toLowerCase();
                    final isImage = {
                      'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg', 'avif'
                    }.contains(extension);
                    return Stack(
                      children: [
                        if (isImage)
                          FutureBuilder<Uint8List>(
                            future: file.readAsBytes(),
                            builder: (context, snapshot) => ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: snapshot.hasData
                                  ? Image.memory(
                                      snapshot.data!,
                                      width: 104,
                                      height: 94,
                                      fit: BoxFit.cover,
                                    )
                                  : const SizedBox(
                                      width: 104,
                                      height: 94,
                                      child: Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                            ),
                          )
                        else
                          Container(
                            width: 104,
                            height: 94,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.inkSoft),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.insert_drive_file_outlined),
                                const SizedBox(height: 4),
                                Text(
                                  file.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: IconButton.filledTonal(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 17),
                          onPressed: () => setState(() => _selectedMedia.removeAt(index)),
                        ),
                      ),
                      ],
                    );
                  },
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.yellow,
                foregroundColor: AppColors.ink,
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      widget.post == null
                          ? 'Publikasikan postingan'
                          : 'Simpan perubahan',
                    ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _submitting ? null : () => Navigator.of(context).pop(),
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForumFieldLabel extends StatelessWidget {
  const _ForumFieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
  );
}

InputDecoration _forumInputDecoration(String hint) => InputDecoration(
  hintText: hint,
  filled: true,
  fillColor: AppColors.surface,
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppColors.line),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppColors.line),
  ),
);

class ForumDetailPage extends StatefulWidget {
  const ForumDetailPage({
    super.key,
    required this.api,
    required this.post,
    this.currentUsername,
  });

  final ForumApi api;
  final ForumPost post;
  final String? currentUsername;

  @override
  State<ForumDetailPage> createState() => _ForumDetailPageState();
}

class _ForumDetailPageState extends State<ForumDetailPage> {
  late Future<ForumPost> _detail;
  late Future<List<ForumComment>> _comments;
  final _commentController = TextEditingController();
  final _commentFocusNode = FocusNode();
  final _commentComposerKey = GlobalKey();
  int? _replyTo;
  String? _replyToAuthor;
  bool _sendingComment = false;
  bool _postActionBusy = false;
  String? _commentError;
  String? _currentUsername;
  String? _observedToken;

  @override
  void initState() {
    super.initState();
    _currentUsername = widget.currentUsername;
    _observedToken = context.read<AuthState>().token;
    if (_currentUsername == null && _observedToken != null) {
      _loadCurrentUsername(_observedToken!);
    }
    _detail = widget.api.fetchPost(widget.post.id);
    _comments = widget.api.fetchComments(widget.post.id);
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty || _sendingComment) return;
    if (!await ensureLoggedIn(context) || !mounted) return;
    setState(() {
      _sendingComment = true;
      _commentError = null;
    });
    try {
      await widget.api.createComment(
        postId: widget.post.id,
        content: content,
        parentId: _replyTo,
      );
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        _replyTo = null;
        _replyToAuthor = null;
        _comments = widget.api.fetchComments(widget.post.id);
        _detail = widget.api.fetchPost(widget.post.id);
      });
    } on ForumApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await ensureLoggedIn(context);
      }
      if (mounted) setState(() => _commentError = error.message);
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  void _reloadPostAndComments() {
    setState(() {
      _detail = widget.api.fetchPost(widget.post.id);
      _comments = widget.api.fetchComments(widget.post.id);
    });
  }

  Future<void> _togglePostLike() async {
    if (!await ensureLoggedIn(context) || !mounted || _postActionBusy) return;
    setState(() => _postActionBusy = true);
    try {
      await widget.api.togglePostLike(widget.post.id);
      if (mounted) _reloadPostAndComments();
    } on ForumApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) && mounted) {
        await ensureLoggedIn(context);
      }
      if (mounted) _showActionError(error.message);
    } finally {
      if (mounted) setState(() => _postActionBusy = false);
    }
  }

  Future<void> _togglePostSave() async {
    if (!await ensureLoggedIn(context) || !mounted || _postActionBusy) return;
    setState(() => _postActionBusy = true);
    try {
      await widget.api.togglePostSave(widget.post.id);
      if (mounted) _reloadPostAndComments();
    } on ForumApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) && mounted) {
        await ensureLoggedIn(context);
      }
      if (mounted) _showActionError(error.message);
    } finally {
      if (mounted) setState(() => _postActionBusy = false);
    }
  }

  Future<void> _editPost(ForumPost post) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ForumCreatePage(api: widget.api, post: post),
      ),
    );
    if (updated == true && mounted) _reloadPostAndComments();
  }

  Future<void> _deletePost() async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    final confirmed = await _confirmDelete('postingan');
    if (!confirmed || !mounted) return;
    try {
      await widget.api.deletePost(widget.post.id);
      if (mounted) Navigator.of(context).pop(true);
    } on ForumApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) && mounted) {
        await ensureLoggedIn(context);
      }
      if (mounted) _showActionError(error.message);
    }
  }

  Future<void> _editComment(ForumComment comment) async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    final content = await _editTextDialog('Edit komentar', comment.content);
    if (content == null || !mounted) return;
    try {
      await widget.api.updateComment(id: comment.id, content: content);
      if (mounted) _reloadPostAndComments();
    } on ForumApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) && mounted) {
        await ensureLoggedIn(context);
      }
      if (mounted) _showActionError(error.message);
    }
  }

  Future<void> _deleteComment(ForumComment comment) async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    final confirmed = await _confirmDelete('komentar');
    if (!confirmed || !mounted) return;
    try {
      await widget.api.deleteComment(comment.id);
      if (mounted) _reloadPostAndComments();
    } on ForumApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) && mounted) {
        await ensureLoggedIn(context);
      }
      if (mounted) _showActionError(error.message);
    }
  }

  Future<bool> _confirmDelete(String target) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Hapus $target?'),
          content: Text('Tindakan ini tidak dapat dibatalkan.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      ) ??
      false;

  Future<String?> _editTextDialog(String title, String initialValue) async {
    final controller = TextEditingController(text: initialValue);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, minLines: 3, maxLines: 7),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) Navigator.pop(context, text);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value;
  }

  void _showActionError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadCurrentUsername(String token) async {
    try {
      final profile = await ProfileApi(tokenProvider: () => token)
          .fetchProfile();
      if (mounted && _observedToken == token) {
        setState(() => _currentUsername = profile.username);
      }
    } catch (_) {
      // Keep owner controls hidden if profile lookup fails.
    }
  }

  void _startReply(ForumComment comment) {
    setState(() {
      _replyTo = comment.id;
      _replyToAuthor = comment.author;
      _commentError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final composerContext = _commentComposerKey.currentContext;
      if (composerContext != null) {
        Scrollable.ensureVisible(
          composerContext,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignment: 1,
        );
      }
      if (mounted) _commentFocusNode.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final token = context.watch<AuthState>().token;
    if (token != _observedToken) {
      _observedToken = token;
      _currentUsername = null;
      if (token != null) _loadCurrentUsername(token);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Diskusi')),
      body: FutureBuilder<ForumPost>(
        future: _detail,
        builder: (context, postSnapshot) {
          if (postSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (postSnapshot.hasError) {
            return _ForumMessage(
              icon: Icons.cloud_off_outlined,
              message: postSnapshot.error is ForumApiException
                  ? (postSnapshot.error! as ForumApiException).message
                  : 'Detail diskusi belum dapat dimuat.',
            );
          }
          final post = postSnapshot.data ?? widget.post;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.greenTint,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text(
                    forumCategoryLabels[post.category] ?? 'Lainnya',
                    style: const TextStyle(
                      color: AppColors.greenDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                post.title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.greenTint,
                    child: Text(
                      post.author.isEmpty ? '?' : post.author[0].toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.greenDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      post.author,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (post.createdAt != null)
                    Text(
                      _shortDate(post.createdAt!),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: _postActionBusy ? null : _togglePostLike,
                    icon: Icon(
                      post.isLiked ? Icons.favorite : Icons.favorite_border,
                    ),
                    label: Text('${post.likeCount} Suka'),
                  ),
                  TextButton.icon(
                    onPressed: _postActionBusy ? null : _togglePostSave,
                    icon: Icon(
                      post.isSaved ? Icons.bookmark : Icons.bookmark_border,
                    ),
                    label: Text(post.isSaved ? 'Tersimpan' : 'Simpan'),
                  ),
                  if (_currentUsername != null &&
                      post.author == _currentUsername)
                    PopupMenuButton<String>(
                      tooltip: 'Kelola postingan',
                      onSelected: (value) {
                        if (value == 'edit') _editPost(post);
                        if (value == 'delete') _deletePost();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit postingan'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Hapus postingan'),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                margin: EdgeInsets.zero,
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    post.content,
                    style: const TextStyle(color: AppColors.ink, height: 1.5),
                  ),
                ),
              ),
              if (post.attachments.isNotEmpty) ...[
                const SizedBox(height: 16),
                _ForumMediaGallery(attachments: post.attachments),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Text(
                    'Komentar',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '(${post.commentCount})',
                    style: const TextStyle(color: AppColors.inkSoft),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FutureBuilder<List<ForumComment>>(
                future: _comments,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Text(
                      snapshot.error is ForumApiException
                          ? (snapshot.error! as ForumApiException).message
                          : 'Komentar belum dapat dimuat.',
                      style: const TextStyle(color: AppColors.inkSoft),
                    );
                  }
                  final comments = snapshot.data ?? const <ForumComment>[];
                  if (comments.isEmpty) {
                    return const Text(
                      'Belum ada komentar.',
                      style: TextStyle(color: AppColors.inkSoft),
                    );
                  }
                  final commentsById = <int, ForumComment>{
                    for (final comment in comments) comment.id: comment,
                  };
                  final repliesByParent = <int, List<ForumComment>>{};
                  for (final comment in comments) {
                    final parentId = comment.parentId;
                    if (parentId != null &&
                        commentsById.containsKey(parentId)) {
                      repliesByParent
                          .putIfAbsent(parentId, () => [])
                          .add(comment);
                    }
                  }
                  final roots = comments
                      .where(
                        (comment) =>
                            comment.parentId == null ||
                            !commentsById.containsKey(comment.parentId),
                      )
                      .toList();
                  return Column(
                    children: roots
                        .map(
                          (comment) => _ForumCommentThread(
                            comment: comment,
                            replies: repliesByParent[comment.id] ?? const [],
                            repliesByParent: repliesByParent,
                            onReply: _startReply,
                            currentUsername: _currentUsername,
                            onEdit: _editComment,
                            onDelete: _deleteComment,
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              KeyedSubtree(
                key: _commentComposerKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 18),
                    if (_replyTo != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Membalas ${_replyToAuthor ?? 'Pengguna'}',
                                style: const TextStyle(
                                  color: AppColors.greenDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => setState(() {
                                _replyTo = null;
                                _replyToAuthor = null;
                              }),
                              icon: const Icon(Icons.close, size: 18),
                              label: const Text('Batal'),
                            ),
                          ],
                        ),
                      ),
                    TextField(
                      controller: _commentController,
                      focusNode: _commentFocusNode,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: _forumInputDecoration(
                        _replyTo == null ? 'Tulis komentar' : 'Tulis balasan',
                      ),
                    ),
                    if (_commentError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _commentError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _sendingComment ? null : _sendComment,
                        icon: _sendingComment
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send),
                        label: Text(
                          _replyTo == null ? 'Kirim komentar' : 'Kirim balasan',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ForumCommentThread extends StatefulWidget {
  const _ForumCommentThread({
    super.key,
    required this.comment,
    required this.replies,
    required this.repliesByParent,
    required this.onReply,
    required this.currentUsername,
    required this.onEdit,
    required this.onDelete,
  });

  final ForumComment comment;
  final List<ForumComment> replies;
  final Map<int, List<ForumComment>> repliesByParent;
  final ValueChanged<ForumComment> onReply;
  final String? currentUsername;
  final ValueChanged<ForumComment> onEdit;
  final ValueChanged<ForumComment> onDelete;

  @override
  State<_ForumCommentThread> createState() => _ForumCommentThreadState();
}

class _ForumCommentThreadState extends State<_ForumCommentThread> {
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    final hasReplies = widget.replies.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.greenTint,
                  child: Text(
                    widget.comment.author.isEmpty
                        ? '?'
                        : widget.comment.author[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.greenDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.comment.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (widget.comment.createdAt != null) ...[
                            const SizedBox(width: 7),
                            Text(
                              _shortDate(widget.comment.createdAt!),
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(widget.comment.content),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          TextButton(
                            onPressed: () => widget.onReply(widget.comment),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            child: const Text('Balas'),
                          ),
                          if (widget.comment.likeCount > 0)
                            Text(
                              '♥ ${widget.comment.likeCount}',
                              style: const TextStyle(
                                color: AppColors.inkSoft,
                                fontSize: 12,
                              ),
                            ),
                          if (widget.currentUsername != null &&
                              widget.comment.author == widget.currentUsername)
                            PopupMenuButton<String>(
                              tooltip: 'Kelola komentar',
                              onSelected: (value) {
                                if (value == 'edit') {
                                  widget.onEdit(widget.comment);
                                }
                                if (value == 'delete') {
                                  widget.onDelete(widget.comment);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit komentar'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Hapus komentar'),
                                ),
                              ],
                            ),
                          if (hasReplies)
                            TextButton.icon(
                              onPressed: () =>
                                  setState(() => _collapsed = !_collapsed),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              icon: Icon(
                                _collapsed
                                    ? Icons.chevron_right
                                    : Icons.expand_more,
                                size: 18,
                              ),
                              label: Text('${widget.replies.length} balasan'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (hasReplies && !_collapsed)
            Padding(
              padding: const EdgeInsets.only(left: 18),
              child: Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.only(left: 12),
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: AppColors.line, width: 2),
                  ),
                ),
                child: Column(
                  children: widget.replies.map<Widget>((reply) {
                    return _ForumCommentThread(
                      key: ValueKey(reply.id),
                      comment: reply,
                      replies: widget.repliesByParent[reply.id] ?? const [],
                      repliesByParent: widget.repliesByParent,
                      onReply: widget.onReply,
                      currentUsername: widget.currentUsername,
                      onEdit: widget.onEdit,
                      onDelete: widget.onDelete,
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ForumMediaGallery extends StatelessWidget {
  const _ForumMediaGallery({required this.attachments, this.compact = false});

  final List<ForumAttachment> attachments;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final visibleAttachments = compact ? attachments.take(1) : attachments;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: visibleAttachments
          .where((attachment) => attachment.url.isNotEmpty)
          .map((attachment) {
            if (!attachment.isImage) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  onTap: () => _openForumAttachment(context, attachment),
                  leading: const Icon(
                    Icons.attach_file,
                    color: AppColors.green,
                  ),
                  title: Text(
                    attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: const Text('Ketuk untuk membuka lampiran'),
                  trailing: const Icon(Icons.open_in_new),
                ),
              );
            }
            final image = Image.network(
              attachment.url,
              width: double.infinity,
              height: compact ? 180 : 260,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return SizedBox(
                  height: compact ? 180 : 260,
                  child: const Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (context, error, stackTrace) => Container(
                height: compact ? 180 : 260,
                color: AppColors.subtle,
                alignment: Alignment.center,
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.muted,
                      size: 32,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Gambar tidak dapat dimuat',
                      style: TextStyle(color: AppColors.inkSoft),
                    ),
                  ],
                ),
              ),
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Material(
                  color: AppColors.subtle,
                  child: compact
                      ? image
                      : InkWell(
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => _ForumImageViewer(
                                url: attachment.url,
                                name: attachment.name,
                              ),
                            ),
                          ),
                          child: image,
                        ),
                ),
              ),
            );
          })
          .toList(),
    );
  }
}

Future<void> _openForumAttachment(
  BuildContext context,
  ForumAttachment attachment,
) async {
  final uri = Uri.tryParse(attachment.url);
  var opened = false;
  if (uri != null) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lampiran tidak dapat dibuka.')),
    );
  }
}

class _ForumImageViewer extends StatelessWidget {
  const _ForumImageViewer({required this.url, required this.name});

  final String url;
  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
    body: Center(
      child: InteractiveViewer(
        minScale: 0.8,
        maxScale: 5,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) => progress == null
              ? child
              : const CircularProgressIndicator(color: Colors.white),
          errorBuilder: (context, error, stackTrace) => const Icon(
            Icons.broken_image_outlined,
            color: Colors.white,
            size: 48,
          ),
        ),
      ),
    ),
  );
}

class _ForumMessage extends StatelessWidget {
  const _ForumMessage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.inkSoft),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

String _shortDate(DateTime date) {
  final local = date.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$day/$month/${local.year}';
}
