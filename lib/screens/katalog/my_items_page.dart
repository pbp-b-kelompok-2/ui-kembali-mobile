import 'package:material_ui/material_ui.dart';

import '../../models/item.dart';
import '../../services/chat_api.dart';
import '../../services/katalog_api.dart';
import '../../theme.dart';
import '../../widgets/item_card.dart';
import 'create_item_page.dart';
import 'item_detail_page.dart';

/// Daftar barang yang dipasang oleh pengguna yang sedang masuk.
class MyItemsPage extends StatefulWidget {
  const MyItemsPage({super.key, required this.api, this.chatApi});

  final KatalogApi api;
  final ChatApi? chatApi;

  @override
  State<MyItemsPage> createState() => _MyItemsPageState();
}

class _MyItemsPageState extends State<MyItemsPage> {
  late Future<ItemPage> _future = widget.api.fetchMyItems();

  Future<void> _refresh() async {
    final future = widget.api.fetchMyItems();
    setState(() {
      _future = future;
    });
    await future.then((_) {}, onError: (_) {});
  }

  void _openItem(Item item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemDetailPage(
          item: item,
          api: widget.api,
          chatApi: widget.chatApi,
        ),
      ),
    );
  }

  // A block body: setState's callback must not return the Future.
  void _retry() {
    setState(() {
      _future = widget.api.fetchMyItems();
    });
  }

  Future<void> _editItem(Item item) async {
    final updatedItem = await Navigator.of(context).push<Item>(
      MaterialPageRoute(
        builder: (_) => CreateItemPage(api: widget.api, item: item),
      ),
    );
    if (updatedItem != null && mounted) _retry();
  }

  Future<void> _deleteItem(Item item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text('${item.name} akan dihapus dari katalog.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.api.deleteItem(item.id);
      if (!mounted) return;
      _retry();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Barang berhasil dihapus.')),
        );
    } on ApiException catch (error) {
      if (!mounted) return;
      final message = error.needsLogin
          ? 'Masuk lagi untuk menghapus barang.'
          : error.message;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Barang saya')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<ItemPage>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              final error = snapshot.error;
              final message = error is ApiException && error.needsLogin
                  ? 'Masuk dengan akun UI untuk melihat barang yang kamu pasang.'
                  : '$error';
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 96),
                  const Icon(
                    Icons.lock_outline,
                    size: 42,
                    color: AppColors.greenDark,
                  ),
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: _retry,
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ],
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final items = snapshot.data!.results;
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 96),
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 42,
                    color: AppColors.muted,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada barang yang kamu pasang.',
                    textAlign: TextAlign.center,
                  ),
                ],
              );
            }

            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return Stack(
                  children: [
                    ItemCard(item: item, onTap: () => _openItem(item)),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: AppColors.surface,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: PopupMenuButton<_ItemAction>(
                          tooltip: 'Kelola ${item.name}',
                          onSelected: (action) {
                            if (action == _ItemAction.edit) {
                              _editItem(item);
                            } else {
                              _deleteItem(item);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: _ItemAction.edit,
                              child: Text('Ubah barang'),
                            ),
                            PopupMenuItem(
                              value: _ItemAction.delete,
                              child: Text('Hapus barang'),
                            ),
                          ],
                          icon: const Icon(Icons.more_vert),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

enum _ItemAction { edit, delete }
