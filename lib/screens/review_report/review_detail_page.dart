import 'package:material_ui/material_ui.dart';

import '../../models/report.dart';
import '../../models/review.dart';
import '../../models/transaction.dart' show formatDate;
import '../../services/review_report_api.dart';
import '../../theme.dart';
import '../../widgets/auth_guard.dart';
import '../../widgets/rating_stars.dart';
import 'report_form_page.dart';
import 'review_form_page.dart';
import 'review_report_widgets.dart';
import 'user_reviews_page.dart';

/// One ulasan, from `GET reviews/<id>/`. The author can edit or delete it.
///
/// Pops with `true` when the review was changed or deleted, so the list that
/// opened it can reload.
class ReviewDetailPage extends StatefulWidget {
  const ReviewDetailPage({super.key, required this.api, required this.reviewId});

  final ReviewReportApi api;
  final String reviewId;

  @override
  State<ReviewDetailPage> createState() => _ReviewDetailPageState();
}

class _ReviewDetailPageState extends State<ReviewDetailPage> {
  late Future<Review> _future = widget.api.fetchReview(widget.reviewId);
  bool _changed = false;
  bool _deleting = false;

  void _reload() {
    setState(() => _future = widget.api.fetchReview(widget.reviewId));
  }

  void _close() => Navigator.of(context).pop(_changed);

  Future<void> _edit(Review review) async {
    final saved = await Navigator.of(context).push<Review>(
      MaterialPageRoute(
        builder: (_) => ReviewFormPage(
          api: widget.api,
          review: review,
          itemName: review.itemName,
        ),
      ),
    );
    if (saved == null || !mounted) return;
    _changed = true;
    setState(() => _future = Future.value(saved));
  }

  Future<void> _delete(Review review) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus ulasan?',
      message:
          'Ulasan untuk ${review.itemName} akan dihapus dan rating ${review.reviewee} dihitung ulang.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    try {
      await widget.api.deleteReview(review.id);
      if (!mounted) return;
      showMessage(context, 'Ulasan dihapus.');
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showMessage(context, error.message);
    }
  }

  void _openSeller(Review review) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserReviewsPage(
          api: widget.api,
          userId: review.revieweeId!,
          username: review.reviewee,
        ),
      ),
    );
  }

  Future<void> _reportSeller(Review review) async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReportFormPage(
          api: widget.api,
          target: ReportTarget.user(
            id: review.revieweeId!,
            name: review.reviewee,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: moduleAppBar(context, 'Detail ulasan', onBack: _close),
        body: FutureBuilder<Review>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ListMessage(
                message: '${snapshot.error}',
                icon: Icons.error_outline,
                actionLabel: 'Coba lagi',
                onAction: _reload,
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _ReviewBody(
              review: snapshot.data!,
              deleting: _deleting,
              onEdit: _edit,
              onDelete: _delete,
              onOpenSeller: _openSeller,
              onReportSeller: _reportSeller,
            );
          },
        ),
      ),
    );
  }
}

class _ReviewBody extends StatelessWidget {
  const _ReviewBody({
    required this.review,
    required this.deleting,
    required this.onEdit,
    required this.onDelete,
    required this.onOpenSeller,
    required this.onReportSeller,
  });

  final Review review;
  final bool deleting;
  final ValueChanged<Review> onEdit;
  final ValueChanged<Review> onDelete;
  final ValueChanged<Review> onOpenSeller;
  final ValueChanged<Review> onReportSeller;

  @override
  Widget build(BuildContext context) {
    final hasSeller = review.revieweeId != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Row(
          children: [
            TypePill(isAdoption: review.isAdoption),
            const SizedBox(width: 8),
            if (review.isAuthor)
              const Pill(
                label: 'Ulasanmu',
                background: AppColors.infoTint,
                foreground: AppColors.info,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          review.itemName,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RatingStars(rating: review.rating, size: 28),
            Text(
              '${review.rating}/5 · ${ratingLabel(review.rating)}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
                fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            review.comment,
            style: const TextStyle(
              fontSize: 16,
              height: 1.5,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Oleh ${review.reviewer} untuk ${review.reviewee}',
          style: const TextStyle(color: AppColors.inkSoft),
        ),
        const SizedBox(height: 4),
        Text(
          'Ditulis ${formatDate(review.createdAt)}'
          '${review.wasEdited ? ' · diedit ${formatDate(review.updatedAt)}' : ''}',
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 24),
        if (review.isAuthor) ...[
          FilledButton.icon(
            onPressed: deleting ? null : () => onEdit(review),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit ulasan'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: deleting ? null : () => onDelete(review),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB53D3D),
            ),
            icon: deleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
            label: const Text('Hapus ulasan'),
          ),
          const SizedBox(height: 10),
        ],
        if (hasSeller) ...[
          OutlinedButton(
            onPressed: () => onOpenSeller(review),
            child: Text('Lihat semua ulasan ${review.reviewee}'),
          ),
          TextButton.icon(
            onPressed: () => onReportSeller(review),
            style: TextButton.styleFrom(foregroundColor: AppColors.inkSoft),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: Text('Laporkan ${review.reviewee}'),
          ),
        ],
      ],
    );
  }
}
