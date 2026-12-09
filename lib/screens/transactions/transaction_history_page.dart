import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/chat.dart';
import '../../models/review.dart';
import '../../models/transaction.dart';
import '../../services/auth_state.dart';
import '../../services/chat_api.dart';
import '../../services/katalog_api.dart';
import '../../services/review_report_api.dart';
import '../../theme.dart';
import '../chat/chat_conversation_page.dart';
import '../chat/chat_inbox_page.dart';
import '../katalog/item_detail_page.dart';
import '../review_report/review_form_page.dart';
import '../review_report/review_report_page.dart';

/// "Riwayat transaksi": every request the user made or received.
class TransactionHistoryPage extends StatefulWidget {
  const TransactionHistoryPage({
    super.key,
    this.api,
    this.chatApi,
    this.reviewApi,
    this.onBack,
  });

  final KatalogApi? api;
  final ChatApi? chatApi;
  final ReviewReportApi? reviewApi;
  final VoidCallback? onBack;

  @override
  State<TransactionHistoryPage> createState() => _TransactionHistoryPageState();
}

class _TransactionHistoryPageState extends State<TransactionHistoryPage> {
  static const _filters = {
    '': 'Semua',
    'JUAL': 'Pembelian',
    'ADOPSI': 'Adopsi',
  };

  late final KatalogApi _api = widget.api ?? KatalogApi();
  late final ChatApi _chatApi = widget.chatApi ?? ChatApi();
  final _scroll = ScrollController();

  /// Built on first use from the signed-in user's token.
  ReviewReportApi get _reviewApi {
    final given = widget.reviewApi;
    if (given != null) return given;
    final authState = context.read<AuthState>();
    return ReviewReportApi(tokenProvider: () => authState.token);
  }

  String _type = '';
  List<Transaction> _rows = const [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  ApiException? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400 && _hasMore && !_loading) _load();
    });
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _generation++;
      _page = 0;
      _hasMore = true;
      _rows = const [];
    }
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.fetchTransactions(type: _type, page: _page + 1);
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = [..._rows, ...result.results];
        _page = result.page;
        _hasMore = result.hasMore;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _select(String type) {
    if (type == _type) return;
    _type = type;
    _load(reset: true);
  }

  Future<void> _openChat(Transaction row) async {
    try {
      ChatConversation? conversation;
      if (row.isRequester) {
        conversation = await _chatApi.openConversation(row.item.id);
      } else {
        final conversations = await _chatApi.fetchConversations();
        for (final entry in conversations) {
          if (entry.itemId == row.item.id && entry.buyer == row.counterpart) {
            conversation = entry;
            break;
          }
        }
      }
      if (!mounted) return;
      if (conversation == null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Percakapan untuk transaksi ini belum tersedia.'),
            ),
          );
        return;
      }
      final activeConversation = conversation;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatConversationPage(
            conversation: activeConversation,
            item: row.item,
            chatApi: _chatApi,
            katalogApi: _api,
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error.needsLogin
                  ? 'Masuk dulu untuk membuka chat.'
                  : error.message,
            ),
          ),
        );
    }
  }

  /// Owner: accept or reject a waiting request.
  Future<void> _respondToRequest(
    Transaction row, {
    required bool accept,
  }) async {
    final confirmed = await _confirm(
      title: accept ? 'Terima permintaan?' : 'Tolak permintaan?',
      message: accept
          ? 'Permintaan lain untuk barang ini akan ditolak otomatis.'
          : 'Permintaan dari ${row.counterpart} akan ditolak.',
      confirmLabel: accept ? 'Terima' : 'Tolak',
    );
    if (!confirmed) return;
    await _runRequestAction(
      () => _api.respondToRequest(id: row.id, accept: accept),
      successMessage: accept ? 'Permintaan diterima.' : 'Permintaan ditolak.',
    );
  }

  /// Owner: the item was handed over, so the transaction is finished.
  Future<void> _completeRequest(Transaction row) async {
    final confirmed = await _confirm(
      title: 'Tandai selesai?',
      message: 'Pastikan barang sudah diserahkan ke ${row.counterpart}.',
      confirmLabel: 'Selesai',
    );
    if (!confirmed) return;
    await _runRequestAction(
      () => _api.completeRequest(row.id),
      successMessage: 'Transaksi selesai.',
    );
  }

  /// Requester: withdraw a waiting or accepted request.
  Future<void> _cancelRequest(Transaction row) async {
    final confirmed = await _confirm(
      title: 'Batalkan permintaan?',
      message: row.isPending
          ? 'Pemilik tidak perlu membalas permintaan ini lagi.'
          : 'Barang akan tersedia lagi untuk orang lain.',
      confirmLabel: 'Batalkan',
    );
    if (!confirmed) return;
    await _runRequestAction(
      () => _api.cancelRequest(row.id),
      successMessage: 'Permintaan dibatalkan.',
    );
  }

  /// Shows a yes/no dialog and returns true only when the user confirms.
  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  /// Calls the API, reloads the list, and tells the user what happened.
  Future<void> _runRequestAction(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    try {
      await action();
      if (!mounted) return;
      _load(reset: true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(successMessage)));
    } on ApiException catch (error) {
      if (!mounted) return;
      // 404: the request was already decided elsewhere, so refresh the list.
      if (error.statusCode == 404) _load(reset: true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  /// Requester of a finished transaction: write the ulasan for the owner.
  Future<void> _review(Transaction row) async {
    final saved = await Navigator.of(context).push<Review>(
      MaterialPageRoute(
        builder: (_) => ReviewFormPage(
          api: _reviewApi,
          transactionId: row.id,
          itemName: row.item.name,
          counterpart: row.counterpart,
        ),
      ),
    );
    if (saved != null && mounted) _load(reset: true);
  }

  void _openReviewsAndReports() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReviewReportPage(api: _reviewApi)),
    );
  }

  void _openInbox() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatInboxPage(api: _chatApi, katalogApi: _api),
      ),
    );
  }

  void _openDetail(Transaction row) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemDetailPage(
          item: row.item,
          api: _api,
          chatApi: _chatApi,
          reviewApi: widget.reviewApi,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.onBack == null
            ? null
            : IconButton(
                icon: const Icon(Icons.chevron_left, size: 30),
                onPressed: widget.onBack,
              ),
        title: const Text(
          'Riwayat transaksi',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Ulasan & laporan',
            onPressed: _openReviewsAndReports,
            icon: const Icon(Icons.star_outline_rounded),
          ),
          IconButton(
            tooltip: 'Pesan',
            onPressed: _openInbox,
            icon: const Icon(Icons.chat_bubble_outline),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            const Text(
              'Perjalanan barangmu',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Setiap transaksi menjaga manfaat tetap berputar.',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 14),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: InkWell(
                      onTap: () => _select(entry.key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            color: AppColors.green,
                            fontWeight: FontWeight.w800,
                            decoration: entry.key == _type
                                ? TextDecoration.underline
                                : null,
                            decorationColor: AppColors.green,
                            decorationThickness: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ..._content(),
          ],
        ),
      ),
    );
  }

  List<Widget> _content() {
    if (_rows.isEmpty && _loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_rows.isEmpty && _error != null) {
      return [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              _error!.needsLogin
                  ? 'Masuk dulu untuk melihat riwayat transaksimu.'
                  : _error!.message,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        if (!_error!.needsLogin)
          Center(
            child: TextButton(
              onPressed: () => _load(reset: true),
              child: const Text('Coba lagi'),
            ),
          ),
      ];
    }
    if (_rows.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: Text('Belum ada transaksi.')),
        ),
      ];
    }
    return [
      for (final row in _rows)
        _TransactionCard(
          row: row,
          onAction: () => row.isOpen ? _openChat(row) : _openDetail(row),
          onAccept: row.isOwner && row.isPending
              ? () => _respondToRequest(row, accept: true)
              : null,
          onReject: row.isOwner && row.isPending
              ? () => _respondToRequest(row, accept: false)
              : null,
          onComplete: row.isOwner && row.isAccepted
              ? () => _completeRequest(row)
              : null,
          onCancel: row.isRequester && row.isOpen
              ? () => _cancelRequest(row)
              : null,
          onReview: row.isRequester && row.isFinished
              ? () => _review(row)
              : null,
        ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }
}

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({
    required this.row,
    required this.onAction,
    this.onAccept,
    this.onReject,
    this.onComplete,
    this.onCancel,
    this.onReview,
  });

  final Transaction row;
  final VoidCallback onAction;
  // A null callback means "hide this button" for the current row.
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onComplete;
  final VoidCallback? onCancel;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: 16 / 7,
                child: _Photo(url: row.item.photoUrl),
              ),
            ),
            const SizedBox(height: 12),
            _StatusPill(status: row.status, label: row.statusLabel),
            const SizedBox(height: 10),
            Text(
              row.item.name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              row.summary,
              style: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onAction,
                child: Text(
                  row.isOpen ? 'Buka chat transaksi' : 'Lihat detail transaksi',
                ),
              ),
            ),
            if (onAccept != null && onReject != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onReject,
                      child: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: onAccept,
                      child: const Text('Terima'),
                    ),
                  ),
                ],
              ),
            ],
            if (onComplete != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onComplete,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Tandai selesai'),
                ),
              ),
            ],
            if (onCancel != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  child: const Text('Batalkan permintaan'),
                ),
              ),
            ],
            if (onReview != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onReview,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.yellow,
                    foregroundColor: AppColors.ink,
                  ),
                  icon: const Icon(Icons.star_outline_rounded),
                  label: const Text('Beri ulasan'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: AppColors.subtle,
      child: Center(
        child: Icon(Icons.image_outlined, color: AppColors.muted, size: 32),
      ),
    );
    if (url.isEmpty) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'SELESAI' => (AppColors.greenTint, AppColors.greenDark),
      'DITOLAK' ||
      'DIBATALKAN' => (const Color(0xFFFBEAEA), const Color(0xFFB53D3D)),
      _ => (const Color(0xFFE7F1FA), const Color(0xFF2769A8)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
