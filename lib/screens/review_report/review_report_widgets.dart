import 'package:material_ui/material_ui.dart';

import '../../models/report.dart';
import '../../models/review.dart';
import '../../models/transaction.dart' show formatDate;
import '../../theme.dart';
import '../../widgets/rating_stars.dart';

/// Small building blocks shared by the Ulasan & Laporan screens.

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Yes/no dialog; returns true only when the user confirms.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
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
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB53D3D),
                  minimumSize: const Size(0, 44),
                )
              : FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Title bar used by every pushed page of the module.
PreferredSizeWidget moduleAppBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
  VoidCallback? onBack,
  PreferredSizeWidget? bottom,
}) {
  return AppBar(
    automaticallyImplyLeading: false,
    leading: IconButton(
      tooltip: 'Kembali',
      icon: const Icon(Icons.chevron_left, size: 30),
      onPressed: onBack ?? () => Navigator.of(context).maybePop(),
    ),
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
    ),
    actions: actions,
    bottom: bottom,
  );
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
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

const _danger = Color(0xFFB53D3D);
const _dangerTint = Color(0xFFFBEAEA);
const _warn = Color(0xFF8A5A00);
const _warnTint = Color(0xFFFFF3D1);

/// Colour-coded report status, same meaning as on the website.
class ReportStatusPill extends StatelessWidget {
  const ReportStatusPill({super.key, required this.status, this.label});

  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'PENDING' => (_warnTint, _warn),
      'IN_REVIEW' => (AppColors.infoTint, AppColors.info),
      'RESOLVED' => (AppColors.greenTint, AppColors.greenDark),
      'REJECTED' => (_dangerTint, _danger),
      _ => (AppColors.line, AppColors.inkSoft),
    };
    return Pill(
      label: label ?? reportStatuses[status] ?? status,
      background: background,
      foreground: foreground,
    );
  }
}

class TypePill extends StatelessWidget {
  const TypePill({super.key, required this.isAdoption});

  final bool isAdoption;

  @override
  Widget build(BuildContext context) => Pill(
    label: isAdoption ? 'Adopsi' : 'Pembelian',
    background: isAdoption ? AppColors.greenTint : AppColors.yellow,
    foreground: isAdoption ? AppColors.greenDark : AppColors.ink,
  );
}

/// White rounded card that fits the rest of the app.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(14), child: child),
      ),
    );
  }
}

/// One ulasan in a list.
class ReviewCard extends StatelessWidget {
  const ReviewCard({
    super.key,
    required this.review,
    this.onTap,
    this.showReviewee = false,
  });

  final Review review;
  final VoidCallback? onTap;

  /// "Untuk raka" (Ulasan Saya) instead of "Oleh bagas" (seller page).
  final bool showReviewee;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RatingStars(rating: review.rating),
              const SizedBox(width: 8),
              Text(
                '${review.rating}/5',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              TypePill(isAdoption: review.isAdoption),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            review.itemName,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            review.comment,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.inkSoft,
              height: 1.4,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${showReviewee ? 'Untuk ${review.reviewee}' : 'Oleh ${review.reviewer}'}'
            ' · ${formatDate(review.createdAt)}'
            '${review.wasEdited ? ' · diedit' : ''}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// One laporan in "Laporan saya".
class ReportCard extends StatelessWidget {
  const ReportCard({super.key, required this.report, this.onTap});

  final Report report;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                report.isAboutItem
                    ? Icons.inventory_2_outlined
                    : Icons.person_outline,
                size: 18,
                color: AppColors.inkSoft,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  report.targetLabel,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              ReportStatusPill(
                status: report.status,
                label: report.statusLabel,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            report.categoryLabel,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            report.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.inkSoft, height: 1.4),
          ),
          const SizedBox(height: 10),
          Text(
            'Dikirim ${formatDate(report.createdAt)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Centered message for loading, empty and error states of a list.
class ListMessage extends StatelessWidget {
  const ListMessage({
    super.key,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 40, color: AppColors.muted),
            const SizedBox(height: 12),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 15),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Row of choice chips for list filters.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in options.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: entry.key == selected,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: entry.key == selected
                      ? AppColors.greenDark
                      : AppColors.inkSoft,
                ),
                selectedColor: AppColors.greenTint,
                backgroundColor: AppColors.surface,
                side: const BorderSide(color: AppColors.line),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                onSelected: (_) => onSelected(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}
