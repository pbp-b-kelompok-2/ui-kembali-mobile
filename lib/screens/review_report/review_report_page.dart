import 'package:material_ui/material_ui.dart';

import '../../models/report.dart';
import '../../models/review.dart';
import '../../models/transaction.dart';
import '../../services/review_report_api.dart';
import '../../theme.dart';
import 'report_detail_page.dart';
import 'review_detail_page.dart';
import 'review_form_page.dart';
import 'review_report_widgets.dart';

/// "Ulasan & laporan": the entry point of the Review & Report module.
///
/// Three tabs, like the website's secondary navigation:
/// * Transaksi: finished transactions to review (or the review already given).
/// * Ulasan saya: reviews the user wrote, filterable by rating and type.
/// * Laporan saya: the user's private reports, filterable by status.
class ReviewReportPage extends StatelessWidget {
  const ReviewReportPage({super.key, required this.api, this.initialTab = 0});

  final ReviewReportApi api;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: moduleAppBar(
          context,
          'Ulasan & laporan',
          bottom: const TabBar(
            labelColor: AppColors.greenDark,
            unselectedLabelColor: AppColors.inkSoft,
            indicatorColor: AppColors.green,
            labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            tabs: [
              Tab(text: 'Transaksi'),
              Tab(text: 'Ulasan saya'),
              Tab(text: 'Laporan saya'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _TransactionsTab(api: api),
            _MyReviewsTab(api: api),
            _MyReportsTab(api: api),
          ],
        ),
      ),
    );
  }
}

// --- Transaksi ----------------------------------------------------------------

class _TransactionsTab extends StatefulWidget {
  const _TransactionsTab({required this.api});

  final ReviewReportApi api;

  @override
  State<_TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends State<_TransactionsTab>
    with AutomaticKeepAliveClientMixin {
  int _version = 0;

  @override
  bool get wantKeepAlive => true;

  void _refresh() => setState(() => _version++);

  Future<void> _review(Transaction row) async {
    final saved = await Navigator.of(context).push<Review>(
      MaterialPageRoute(
        builder: (_) => ReviewFormPage(
          api: widget.api,
          transactionId: row.id,
          itemName: row.item.name,
          counterpart: row.counterpart,
        ),
      ),
    );
    if (saved != null && mounted) _refresh();
  }

  Future<void> _openReview(Transaction row) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ReviewDetailPage(api: widget.api, reviewId: row.reviewId!),
      ),
    );
    if (changed == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PagedList<Transaction>(
      key: ValueKey(_version),
      fetch: (page) async {
        final result = await widget.api.fetchTransactions(page: page);
        return (result.results, result.hasMore);
      },
      header: const [
        Text(
          'Ulas transaksi yang sudah selesai untuk membantu warga UI lain '
          'memilih pemilik barang yang terpercaya.',
          style: TextStyle(color: AppColors.inkSoft, height: 1.4),
        ),
        SizedBox(height: 14),
      ],
      emptyMessage: 'Belum ada transaksi.',
      emptyIcon: Icons.receipt_long_outlined,
      itemBuilder: (row) => _ReviewableTransactionCard(
        row: row,
        onReview: row.canReview ? () => _review(row) : null,
        onOpenReview: row.hasReview ? () => _openReview(row) : null,
      ),
    );
  }
}

class _ReviewableTransactionCard extends StatelessWidget {
  const _ReviewableTransactionCard({
    required this.row,
    this.onReview,
    this.onOpenReview,
  });

  final Transaction row;
  final VoidCallback? onReview;
  final VoidCallback? onOpenReview;

  String get _hint {
    if (row.hasReview) return 'Ulasan sudah diberikan.';
    if (!row.isFinished) return 'Ulasan bisa diberikan setelah transaksi selesai.';
    if (row.isOwner) return 'Pengaju transaksi yang memberi ulasan untukmu.';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final hint = _hint;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Pill(
                label: row.statusLabel,
                background: row.isFinished
                    ? AppColors.greenTint
                    : AppColors.infoTint,
                foreground: row.isFinished
                    ? AppColors.greenDark
                    : AppColors.info,
              ),
              TypePill(isAdoption: row.item.isFree),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            row.item.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            row.summary,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
          ),
          if (hint.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              hint,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          if (onReview != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onReview,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                backgroundColor: AppColors.yellow,
                foregroundColor: AppColors.ink,
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: const Icon(Icons.star_outline_rounded),
              label: const Text('Beri ulasan'),
            ),
          ],
          if (onOpenReview != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onOpenReview,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              child: const Text('Lihat ulasan'),
            ),
          ],
        ],
      ),
    );
  }
}

// --- Ulasan saya --------------------------------------------------------------

class _MyReviewsTab extends StatefulWidget {
  const _MyReviewsTab({required this.api});

  final ReviewReportApi api;

  @override
  State<_MyReviewsTab> createState() => _MyReviewsTabState();
}

class _MyReviewsTabState extends State<_MyReviewsTab>
    with AutomaticKeepAliveClientMixin {
  static const _ratings = <int?, String>{
    null: 'Semua',
    5: '5 ★',
    4: '4 ★',
    3: '3 ★',
    2: '2 ★',
    1: '1 ★',
  };

  int? _rating;
  String _type = '';
  int _version = 0;

  @override
  bool get wantKeepAlive => true;

  Future<void> _open(Review review) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReviewDetailPage(api: widget.api, reviewId: review.id),
      ),
    );
    if (changed == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final filtered = _rating != null || _type.isNotEmpty;
    return PagedList<Review>(
      key: ValueKey((_rating, _type, _version)),
      fetch: (page) async {
        final result = await widget.api.fetchMyReviews(
          rating: _rating,
          transactionType: _type,
          page: page,
        );
        return (result.results, result.hasMore);
      },
      header: [
        FilterChips<int?>(
          options: _ratings,
          selected: _rating,
          onSelected: (value) => setState(() => _rating = value),
        ),
        const SizedBox(height: 8),
        FilterChips<String>(
          options: reviewTransactionTypes,
          selected: _type,
          onSelected: (value) => setState(() => _type = value),
        ),
        const SizedBox(height: 12),
      ],
      emptyMessage: filtered
          ? 'Tidak ada ulasan yang cocok dengan filter ini.'
          : 'Kamu belum menulis ulasan. Ulasan bisa diberikan dari tab Transaksi.',
      emptyIcon: Icons.rate_review_outlined,
      itemBuilder: (review) => ReviewCard(
        review: review,
        showReviewee: true,
        onTap: () => _open(review),
      ),
    );
  }
}

// --- Laporan saya -------------------------------------------------------------

class _MyReportsTab extends StatefulWidget {
  const _MyReportsTab({required this.api});

  final ReviewReportApi api;

  @override
  State<_MyReportsTab> createState() => _MyReportsTabState();
}

class _MyReportsTabState extends State<_MyReportsTab>
    with AutomaticKeepAliveClientMixin {
  static const _statuses = {
    '': 'Semua',
    'PENDING': 'Menunggu',
    'IN_REVIEW': 'Diperiksa',
    'RESOLVED': 'Selesai',
    'REJECTED': 'Ditolak',
  };

  String _status = '';
  int _version = 0;

  @override
  bool get wantKeepAlive => true;

  Future<void> _open(Report report) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportDetailPage(api: widget.api, reportId: report.id),
      ),
    );
    if (changed == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PagedList<Report>(
      key: ValueKey((_status, _version)),
      fetch: (page) async {
        final result = await widget.api.fetchMyReports(
          status: _status,
          page: page,
        );
        return (result.results, result.hasMore);
      },
      header: [
        const Text(
          'Laporan bersifat privat. Laporkan barang dari halaman detail barang, '
          'atau laporkan pengguna dari halaman ulasannya.',
          style: TextStyle(color: AppColors.inkSoft, height: 1.4),
        ),
        const SizedBox(height: 12),
        FilterChips<String>(
          options: _statuses,
          selected: _status,
          onSelected: (value) => setState(() => _status = value),
        ),
        const SizedBox(height: 12),
      ],
      emptyMessage: _status.isEmpty
          ? 'Kamu belum pernah membuat laporan.'
          : 'Tidak ada laporan dengan status ini.',
      emptyIcon: Icons.flag_outlined,
      itemBuilder: (report) =>
          ReportCard(report: report, onTap: () => _open(report)),
    );
  }
}

// --- shared paginated list ----------------------------------------------------

/// Loads page 1 on start, the next page near the bottom, and page 1 again on
/// pull-to-refresh. Give it a new [key] to start over (e.g. a new filter).
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon,
    this.header = const [],
  });

  /// Returns one page of rows and whether there is a next page.
  final Future<(List<T>, bool)> Function(int page) fetch;
  final Widget Function(T row) itemBuilder;
  final String emptyMessage;
  final IconData? emptyIcon;
  final List<Widget> header;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  final _scroll = ScrollController();
  List<T> _rows = [];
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
      _rows = [];
    }
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (rows, hasMore) = await widget.fetch(_page + 1);
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = [..._rows, ...rows];
        _page++;
        _hasMore = hasMore;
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [...widget.header, ..._content()],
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
        ListMessage(
          message: _error!.needsLogin
              ? 'Masuk dulu untuk melihat halaman ini.'
              : _error!.message,
          icon: Icons.error_outline,
          actionLabel: _error!.needsLogin ? null : 'Coba lagi',
          onAction: () => _load(reset: true),
        ),
      ];
    }
    if (_rows.isEmpty) {
      return [ListMessage(message: widget.emptyMessage, icon: widget.emptyIcon)];
    }
    return [
      for (final row in _rows) widget.itemBuilder(row),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }
}
