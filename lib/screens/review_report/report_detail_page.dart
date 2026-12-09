import 'package:material_ui/material_ui.dart';

import '../../models/report.dart';
import '../../models/transaction.dart' show formatDate;
import '../../services/review_report_api.dart';
import '../../theme.dart';
import 'report_form_page.dart';
import 'review_report_widgets.dart';

/// One private laporan, from `GET reports/<id>/`.
///
/// Shows the moderation progress and the public result. While the report is
/// still PENDING the reporter can edit or delete it. Pops with `true` when
/// the report changed.
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({super.key, required this.api, required this.reportId});

  final ReviewReportApi api;
  final String reportId;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  late Future<Report> _future = widget.api.fetchReport(widget.reportId);
  bool _changed = false;
  bool _deleting = false;

  void _reload() {
    setState(() => _future = widget.api.fetchReport(widget.reportId));
  }

  void _close() => Navigator.of(context).pop(_changed);

  Future<void> _edit(Report report) async {
    final saved = await Navigator.of(context).push<Report>(
      MaterialPageRoute(
        builder: (_) => ReportFormPage(api: widget.api, report: report),
      ),
    );
    if (saved == null || !mounted) return;
    _changed = true;
    setState(() => _future = Future.value(saved));
  }

  Future<void> _delete(Report report) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus laporan?',
      message: 'Laporan tentang ${report.targetName} akan dibatalkan dan dihapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    try {
      await widget.api.deleteReport(report.id);
      if (!mounted) return;
      showMessage(context, 'Laporan dihapus.');
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showMessage(context, error.message);
      // 409: moderation already started, so show the latest status.
      if (error.statusCode == 409) {
        _changed = true;
        _reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: moduleAppBar(context, 'Detail laporan', onBack: _close),
        body: FutureBuilder<Report>(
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
            final report = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                ReportStatusPill(
                  status: report.status,
                  label: report.statusLabel,
                ),
                const SizedBox(height: 14),
                Text(
                  report.categoryLabel,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  report.targetLabel,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontWeight: FontWeight.w700,
                  ),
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
                    report.description,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Progres penanganan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                _Timeline(report: report),
                if (report.publicResult.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.subtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hasil penanganan',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.greenDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          report.publicResult,
                          style: const TextStyle(
                            color: AppColors.ink,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (report.canEdit) ...[
                  FilledButton.icon(
                    onPressed: _deleting ? null : () => _edit(report),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit laporan'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _deleting ? null : () => _delete(report),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB53D3D),
                    ),
                    icon: _deleting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.delete_outline),
                    label: const Text('Hapus laporan'),
                  ),
                ] else
                  const Text(
                    'Laporan yang sudah diperiksa tidak dapat diubah atau dihapus.',
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// PENDING -> IN_REVIEW -> RESOLVED / REJECTED, with the dates we know.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) {
    final reviewing = report.status != 'PENDING';
    final closedLabel = report.status == 'REJECTED'
        ? 'Ditolak'
        : 'Selesai ditangani';
    final steps = [
      ('Laporan dikirim', report.createdAt, true),
      ('Sedang diperiksa petugas', report.reviewedAt, reviewing),
      (closedLabel, report.resolvedAt, report.isClosed),
    ];
    return Column(
      children: [
        for (final (label, date, done) in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: done ? AppColors.green : AppColors.muted,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: done ? AppColors.ink : AppColors.muted,
                      fontWeight: done ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
                if (date != null)
                  Text(
                    formatDate(date),
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
