import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/catalog_filter.dart';
import '../services/auth_state.dart';
import '../services/chat_api.dart';
import '../services/forum_api.dart';
import '../services/katalog_api.dart';
import '../services/review_report_api.dart';
import '../widgets/auth_guard.dart';
import 'forum/forum_page.dart';
import 'home_page.dart';
import 'katalog/catalog_page.dart';
import 'profile/profile_page.dart';
import 'transactions/transaction_history_page.dart';

/// Bottom navigation: Beranda, Jelajahi, Transaksi, Forum, Profil.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _beranda = 0;
  static const _jelajahi = 1;
  static const _transaksi = 2;
  static const _profil = 4;

  int _index = _beranda;
  CatalogFilter _request = const CatalogFilter();
  late final AuthState _authState = context.read<AuthState>();
  late final KatalogApi _katalogApi = KatalogApi(
    tokenProvider: () => _authState.token,
  );
  late final ChatApi _chatApi = ChatApi(tokenProvider: () => _authState.token);
  late final ForumApi _forumApi = ForumApi(tokenProvider: () => _authState.token);
  late final ReviewReportApi _reviewApi = ReviewReportApi(
    tokenProvider: () => _authState.token,
  );

  /// Beranda shortcuts: open Jelajahi with a filter already applied.
  void _explore(CatalogFilter filter) {
    setState(() {
      _request = _request
          .copyWith(
            query: filter.query,
            category: filter.category,
            type: filter.type,
            condition: filter.condition,
            location: filter.location,
            sort: filter.sort,
            minPrice: filter.minPrice,
            maxPrice: filter.maxPrice,
          )
          .explore();
      _index = _jelajahi;
    });
  }

  Future<void> _openTransactions() async {
    if (!await ensureLoggedIn(context) || !mounted) return;
    setState(() => _index = _transaksi);
  }

  Future<void> _openProfile() async {
    final isLoggedIn = await ensureLoggedIn(context);
    if (!mounted) return;
    if (!isLoggedIn) {
      setState(() => _index = _beranda);
      return;
    }
    setState(() => _index = _profil);
  }

  Future<void> _selectDestination(int value) async {
    if (value == _transaksi) {
      await _openTransactions();
      return;
    } else if (value == _profil) {
      await _openProfile();
      return;
    }
    setState(() => _index = value);
  }

  void _refreshCatalog() {
    setState(() => _request = _request.explore());
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthState>();
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomePage(
            onExplore: _explore,
            onItemCreated: _refreshCatalog,
            api: _katalogApi,
            chatApi: _chatApi,
          ),
          CatalogPage(
            api: _katalogApi,
            chatApi: _chatApi,
            request: _request,
            onBack: () => setState(() => _index = _beranda),
          ),
          authState.isAuthenticated && _index == _transaksi
              ? TransactionHistoryPage(
                  api: _katalogApi,
                  chatApi: _chatApi,
                  reviewApi: _reviewApi,
                  onBack: () => setState(() => _index = _beranda),
                )
              : const SizedBox.shrink(),
          ForumPage(api: _forumApi),
          ProfilePage(
            isActive: _index == _profil,
            api: _katalogApi,
            chatApi: _chatApi,
            reviewApi: _reviewApi,
            onBack: () => setState(() => _index = _beranda),
            onTransactions: _openTransactions,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _selectDestination,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.recycling), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Jelajahi'),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Transaksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            label: 'Forum',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
