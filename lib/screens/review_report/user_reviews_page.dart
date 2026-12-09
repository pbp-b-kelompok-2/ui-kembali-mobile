import 'package:material_ui/material_ui.dart';

import '../../models/report.dart';
import '../../models/review.dart';
import '../../services/review_report_api.dart';
import '../../theme.dart';
import '../../widgets/auth_guard.dart';
import '../../widgets/rating_stars.dart';
import 'report_form_page.dart';
import 'review_detail_page.dart';
import 'review_report_widgets.dart';

/// Public reputation of a seller: rating summary and the ulasan they
/// received, from `GET users/<id>/reviews/`.
class UserReviewsPage extends StatefulWidget {
  const UserReviewsPage({
    super.key,
    required this.api,
    required this.userId,
    this.username = '',
  });

  final ReviewReportApi api;
  final int userId;
  final String username;

  @override
  State<UserReviewsPage> createState() => _UserReviewsPageState();
}

class _UserReviewsPageState extends State<UserReviewsPage> {
  static const _ratings = <int?, String>{
    null: 'Semua',
    5: '5 ★',
    4: '4 ★',
    3: '3 ★',
    2: '2 ★',
    1: '1 ★',
  };

  final _scroll = ScrollController();
  int? _rating;
  String _type = '';
  List<Review> _rows = const [];
  late String _username = widget.username;
  RatingSummary? _summary;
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
      final result = await widget.api.fetchUserReviews(
        widget.userId,
        rating: _rating,
        transactionType: _type,
        page: _page + 1,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = [..._rows, ...result.results];
        _page = result.page;
        _hasMore = result.hasMore;
        _summary = result.summary ?? _summary;
        _username = result.ownerUsername ?? _username;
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

  Future<void> _openReview(Review review) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReviewDetailPage(api: widget.api, reviewId: review.id),
      ),
    );
    if (changed == true && mounted) _load(reset: true);
  }

  Future<void> _report() async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReportFormPage(
          api: widget.api,
          target: ReportTarget.user(id: widget.userId, name: _username),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: moduleAppBar(
        context,
        'Ulasan pengguna',
        actions: [
          IconButton(
            tooltip: 'Laporkan pengguna',
            onPressed: _report,
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _SummaryCard(username: _username, summary: _summary),
            const SizedBox(height: 16),
            FilterChips<int?>(
              options: _ratings,
              selected: _rating,
              onSelected: (value) {
                if (value == _rating) return;
                _rating = value;
                _load(reset: true);
              },
            ),
            const SizedBox(height: 8),
            FilterChips<String>(
              options: reviewTransactionTypes,
              selected: _type,
              onSelected: (value) {
                if (value == _type) return;
                _type = value;
                _load(reset: true);
              },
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
        ListMessage(
          message: _error!.message,
          icon: Icons.error_outline,
          actionLabel: 'Coba lagi',
          onAction: () => _load(reset: true),
        ),
      ];
    }
    if (_rows.isEmpty) {
      final filtered = _rating != null || _type.isNotEmpty;
      return [
        ListMessage(
          message: filtered
              ? 'Tidak ada ulasan yang cocok dengan filter ini.'
              : 'Belum ada ulasan.',
          icon: Icons.rate_review_outlined,
        ),
      ];
    }
    return [
      for (final review in _rows)
        ReviewCard(review: review, onTap: () => _openReview(review)),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.username, required this.summary});

  final String username;
  final RatingSummary? summary;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                summary?.averageLabel ?? '-',
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: AppColors.greenDark,
                  height: 1,
                ),
              ),
              const SizedBox(height: 6),
              RatingStars(rating: summary?.average ?? 0, size: 16),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  username.isEmpty ? 'Pengguna' : username,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  summary == null
                      ? 'Memuat rating...'
                      : summary.isEmpty
                      ? 'Belum ada ulasan'
                      : '${summary.count} ulasan dari transaksi selesai',
                  style: const TextStyle(color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
