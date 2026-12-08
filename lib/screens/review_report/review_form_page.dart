import 'package:material_ui/material_ui.dart';

import '../../models/review.dart';
import '../../services/review_report_api.dart';
import '../../theme.dart';
import '../../widgets/rating_stars.dart';
import 'review_report_widgets.dart';

/// "Beri ulasan" / "Edit ulasan" for one finished transaction.
///
/// Create mode needs [transactionId]; edit mode needs [review]. Pops with the
/// saved [Review] so the caller can refresh.
class ReviewFormPage extends StatefulWidget {
  const ReviewFormPage({
    super.key,
    required this.api,
    this.transactionId,
    this.review,
    required this.itemName,
    this.counterpart = '',
  }) : assert(transactionId != null || review != null);

  final ReviewReportApi api;
  final String? transactionId;
  final Review? review;
  final String itemName;

  /// The item owner who receives the review.
  final String counterpart;

  bool get isEditing => review != null;

  @override
  State<ReviewFormPage> createState() => _ReviewFormPageState();
}

class _ReviewFormPageState extends State<ReviewFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _comment = TextEditingController(
    text: widget.review?.comment ?? '',
  );
  late int? _rating = widget.review?.rating;
  bool _saving = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final comment = _comment.text.trim();
      final review = widget.isEditing
          ? await widget.api.updateReview(
              id: widget.review!.id,
              rating: _rating!,
              comment: comment,
            )
          : await widget.api.createReview(
              transactionId: widget.transactionId!,
              rating: _rating!,
              comment: comment,
            );
      if (!mounted) return;
      showMessage(
        context,
        widget.isEditing ? 'Ulasan diperbarui.' : 'Terima kasih, ulasan terkirim.',
      );
      Navigator.of(context).pop(review);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reviewee = widget.review?.reviewee ?? widget.counterpart;
    return Scaffold(
      appBar: moduleAppBar(
        context,
        widget.isEditing ? 'Edit ulasan' : 'Beri ulasan',
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.subtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Transaksi selesai',
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.itemName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  if (reviewee.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Ulasan untuk $reviewee',
                      style: const TextStyle(color: AppColors.greenDark),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Bagaimana pengalamanmu?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            RatingPicker(
              initialValue: _rating,
              onChanged: (value) => setState(() => _rating = value),
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: const ValueKey('review-comment'),
              controller: _comment,
              minLines: 4,
              maxLines: 8,
              maxLength: reviewCommentMaxLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Ceritakan pengalamanmu',
                hintText:
                    'Contoh: barang sesuai deskripsi, pemilik ramah dan tepat waktu.',
                alignLabelWithHint: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.length < reviewCommentMinLength) {
                  return 'Ulasan minimal $reviewCommentMinLength karakter.';
                }
                if (text.length > reviewCommentMaxLength) {
                  return 'Ulasan maksimal $reviewCommentMaxLength karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Ulasan tampil publik di profil pemilik barang. Hindari membagikan data pribadi.',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.isEditing ? 'Simpan perubahan' : 'Kirim ulasan'),
            ),
          ],
        ),
      ),
    );
  }
}
