import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/catalog_filter.dart';
import '../../models/item.dart';
import '../../services/katalog_api.dart';
import '../../theme.dart';

class CreateItemPage extends StatefulWidget {
  const CreateItemPage({super.key, required this.api, this.item});

  final KatalogApi api;
  final Item? item;

  @override
  State<CreateItemPage> createState() => _CreateItemPageState();
}

class _CreateItemPageState extends State<CreateItemPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _contactController = TextEditingController();
  final _priceController = TextEditingController();

  String _category = 'BUKU';
  String _condition = 'BAIK';
  String _transactionType = 'ADOPSI';
  bool _isSubmitting = false;
  Uint8List? _photoBytes;
  String? _photoFilename;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item == null) return;

    _nameController.text = item.name;
    _descriptionController.text = item.description;
    _locationController.text = item.locationName;
    _contactController.text = item.contact ?? '';
    _priceController.text = item.price?.toString() ?? '';
    // The API sends the codes (BUKU, BAIK, ...) that the dropdowns need.
    // Keep the defaults when a code is missing or unknown.
    if (item.category.isNotEmpty && categoryLabels.containsKey(item.category)) {
      _category = item.category;
    }
    if (item.condition.isNotEmpty &&
        conditionLabels.containsKey(item.condition)) {
      _condition = item.condition;
    }
    _transactionType = item.transactionType;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _contactController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final existingItem = widget.item;
      final savedItem = existingItem == null
          ? await widget.api.createItem(
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim(),
              category: _category,
              condition: _condition,
              locationName: _locationController.text.trim(),
              contact: _contactController.text.trim(),
              transactionType: _transactionType,
              price: _transactionType == 'JUAL'
                  ? int.parse(_priceController.text.trim())
                  : null,
              photoBytes: _photoBytes,
              photoFilename: _photoFilename,
            )
          : await widget.api.updateItem(
              id: existingItem.id,
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim(),
              category: _category,
              condition: _condition,
              locationName: _locationController.text.trim(),
              contact: _contactController.text.trim(),
              transactionType: _transactionType,
              price: _transactionType == 'JUAL'
                  ? int.parse(_priceController.text.trim())
                  : null,
              photoBytes: _photoBytes,
              photoFilename: _photoFilename,
            );
      if (!mounted) return;
      setState(() => _isSubmitting = false);

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            existingItem == null
                ? 'Barang berhasil dipasang'
                : 'Perubahan disimpan',
          ),
          content: Text(
            existingItem == null
                ? '${savedItem.name} sekarang tersedia di katalog.'
                : '${savedItem.name} berhasil diperbarui.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Selesai'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop<Item>(savedItem);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final message = error.needsLogin
          ? 'Masuk ke akun UIKembali untuk memasang barang.'
          : error.message;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
      );
      if (photo == null) return;

      final bytes = await photo.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Ukuran foto maksimal 5 MB.')),
          );
        return;
      }

      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoFilename = photo.name;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Foto tidak dapat dibuka. Coba lagi.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(widget.item == null ? 'Pasang barang' : 'Ubah barang'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Text(
                widget.item == null
                    ? 'Barangmu, manfaat baru.'
                    : 'Perbarui barangmu.',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.item == null
                    ? 'Bagikan barang yang masih layak pakai kepada warga UI.'
                    : 'Periksa kembali informasi barang sebelum menyimpan.',
                style: TextStyle(color: AppColors.inkSoft, fontSize: 14),
              ),
              const SizedBox(height: 20),
              _photoPicker(),
              const SizedBox(height: 20),
              _transactionChoice(),
              const SizedBox(height: 20),
              _fieldLabel('Nama barang'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration('Contoh: Buku biologi'),
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.length < 3) return 'Nama barang minimal 3 karakter.';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _fieldLabel('Kategori'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: _inputDecoration('Pilih kategori'),
                items: [
                  for (final entry in categoryLabels.entries.where(
                    (entry) => entry.key.isNotEmpty,
                  ))
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _category = value ?? _category),
              ),
              const SizedBox(height: 16),
              _fieldLabel('Kondisi'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _condition,
                decoration: _inputDecoration('Pilih kondisi'),
                items: [
                  for (final entry in conditionLabels.entries.where(
                    (entry) => entry.key.isNotEmpty,
                  ))
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _condition = value ?? _condition),
              ),
              const SizedBox(height: 16),
              if (_transactionType == 'JUAL') ...[
                _fieldLabel('Harga (Rp)'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  decoration: _inputDecoration('Contoh: 150000'),
                  validator: (value) {
                    if (_transactionType != 'JUAL') return null;
                    final price = int.tryParse(value?.trim() ?? '');
                    if (price == null || price < 1 || price > 100000000) {
                      return 'Masukkan harga antara Rp1 dan Rp100.000.000.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],
              _fieldLabel('Deskripsi barang'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration(
                  'Ceritakan kondisi dan kelengkapan barang',
                ),
                validator: (value) {
                  if ((value?.trim().length ?? 0) < 10) {
                    return 'Deskripsi minimal 10 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _fieldLabel('Lokasi temu'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _locationController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration('Contoh: Perpustakaan UI'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 16),
              _fieldLabel('Kontak'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _contactController,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration('Nomor WhatsApp'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.yellow,
                  foregroundColor: AppColors.ink,
                  minimumSize: const Size.fromHeight(48),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        widget.item == null
                            ? 'Pasang barang'
                            : 'Simpan perubahan',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _transactionChoice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Mau diapakan barang ini?',
            style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _transactionChip('Berikan gratis', 'ADOPSI'),
              _transactionChip('Jual dengan harga', 'JUAL'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _transactionChip(String label, String value) {
    final selected = _transactionType == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _transactionType = value),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.yellow,
      side: BorderSide(color: selected ? AppColors.yellow : AppColors.line),
      labelStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      showCheckmark: false,
    );
  }

  Widget _photoPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(
          widget.item == null
              ? 'Foto barang (opsional)'
              : 'Foto barang (pilih foto baru untuk mengganti)',
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _isSubmitting ? null : _pickPhoto,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 176,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.subtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_photoBytes != null)
                  Image.memory(_photoBytes!, fit: BoxFit.cover)
                else if (widget.item?.photoUrl.isNotEmpty == true)
                  Image.network(
                    widget.item!.photoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.muted,
                      size: 32,
                    ),
                  )
                else
                  const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined, size: 32),
                      SizedBox(height: 8),
                      Text('Ketuk untuk memilih foto'),
                      SizedBox(height: 4),
                      Text('JPG, PNG, atau WEBP · Maks. 5 MB'),
                    ],
                  ),
                if (_photoBytes != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton.filledTonal(
                      onPressed: () => setState(() {
                        _photoBytes = null;
                        _photoFilename = null;
                      }),
                      icon: const Icon(Icons.close),
                      tooltip: 'Batalkan foto baru',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(String label) => Text(
    label,
    style: const TextStyle(
      color: AppColors.ink,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    ),
  );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: AppColors.surface,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.line),
    ),
  );

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'Bagian ini wajib diisi.';
    return null;
  }
}
