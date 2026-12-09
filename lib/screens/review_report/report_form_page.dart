import 'package:material_ui/material_ui.dart';

import '../../models/report.dart';
import '../../services/review_report_api.dart';
import '../../theme.dart';
import 'review_report_widgets.dart';

/// "Laporkan barang/pengguna", or edit a laporan that is still PENDING.
///
/// Create mode needs [target]; edit mode needs [report]. Pops with the saved
/// [Report].
class ReportFormPage extends StatefulWidget {
  const ReportFormPage({super.key, required this.api, this.target, this.report})
    : assert(target != null || report != null);

  final ReviewReportApi api;
  final ReportTarget? target;
  final Report? report;

  bool get isEditing => report != null;

  @override
  State<ReportFormPage> createState() => _ReportFormPageState();
}

class _ReportFormPageState extends State<ReportFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _description = TextEditingController(
    text: widget.report?.description ?? '',
  );
  late String? _category = widget.report?.category;
  bool _saving = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  String get _targetLabel =>
      widget.report?.targetLabel ?? widget.target!.label;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final description = _description.text.trim();
      final report = widget.isEditing
          ? await widget.api.updateReport(
              id: widget.report!.id,
              category: _category!,
              description: description,
            )
          : await widget.api.createReport(
              target: widget.target!,
              category: _category!,
              description: description,
            );
      if (!mounted) return;
      showMessage(
        context,
        widget.isEditing
            ? 'Laporan diperbarui.'
            : 'Laporan terkirim. Pantau statusnya di Laporan saya.',
      );
      Navigator.of(context).pop(report);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isItem = widget.report?.isAboutItem ?? widget.target!.isItem;
    return Scaffold(
      appBar: moduleAppBar(
        context,
        widget.isEditing
            ? 'Edit laporan'
            : isItem
            ? 'Laporkan barang'
            : 'Laporkan pengguna',
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  Icon(
                    isItem ? Icons.inventory_2_outlined : Icons.person_outline,
                    color: AppColors.inkSoft,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _targetLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.infoTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Laporan bersifat privat: hanya kamu dan petugas yang dapat '
                'membacanya. Pihak yang dilaporkan tidak diberi tahu identitasmu.',
                style: TextStyle(color: AppColors.info, height: 1.4),
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              key: const ValueKey('report-category'),
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Kategori masalah',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(),
              ),
              items: [
                for (final entry in reportCategories.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) => setState(() => _category = value),
              validator: (value) =>
                  value == null ? 'Pilih kategori laporan.' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('report-description'),
              controller: _description,
              minLines: 5,
              maxLines: 10,
              maxLength: reportDescriptionMaxLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Jelaskan masalahnya',
                hintText:
                    'Apa yang terjadi, kapan, dan bukti yang bisa diperiksa petugas.',
                alignLabelWithHint: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.length < reportDescriptionMinLength) {
                  return 'Deskripsi minimal $reportDescriptionMinLength karakter.';
                }
                if (text.length > reportDescriptionMaxLength) {
                  return 'Deskripsi maksimal $reportDescriptionMaxLength karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Laporan masih bisa diubah atau dihapus selama belum diperiksa. '
              'Maksimal 5 laporan per jam.',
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
                  : Text(widget.isEditing ? 'Simpan perubahan' : 'Kirim laporan'),
            ),
          ],
        ),
      ),
    );
  }
}
