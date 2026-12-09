import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kembali_mobile/models/item.dart';
import 'package:ui_kembali_mobile/screens/katalog/create_item_page.dart';
import 'package:ui_kembali_mobile/screens/katalog/my_items_page.dart';
import 'package:ui_kembali_mobile/screens/transactions/transaction_history_page.dart';
import 'package:ui_kembali_mobile/services/katalog_api.dart';
import 'package:ui_kembali_mobile/theme.dart';

/// Tests for managing catalog items: edit, delete, and owner decisions.
/// The server is faked with MockClient (package:http/testing.dart).

Map<String, dynamic> _itemJson({
  String id = 'item-1',
  String type = 'JUAL',
  int? price = 50000,
  String category = 'BUKU',
}) => {
  'id': id,
  'owner': 'owen',
  'is_owner': true,
  'name': 'Buku Kalkulus',
  'description': 'Edisi 9, masih mulus.',
  'category': category,
  'category_label': 'Buku',
  'condition': 'BAIK',
  'condition_label': 'Baik',
  'photo_url': '',
  'location_name': 'Perpustakaan UI',
  'contact': '081234567890',
  'transaction_type': type,
  'price': price,
  'status': 'TERSEDIA',
};

Map<String, dynamic> _requestJson({
  required String id,
  required String role,
  String status = 'PENDING',
}) => {
  'id': id,
  'role': role,
  'counterpart': 'bagas',
  'status': status,
  'item': _itemJson(type: 'ADOPSI', price: null),
  'updated_at': '2026-10-01T05:00:00Z',
};

Map<String, dynamic> _page(List<Map<String, dynamic>> rows) => {
  'count': rows.length,
  'page': 1,
  'num_pages': 1,
  'results': rows,
};

/// A fake server that records every request it receives.
class _FakeServer {
  _FakeServer(this.respond);

  final http.Response Function(http.Request request) respond;
  final requests = <http.Request>[];

  KatalogApi api({String? token = 'test-token'}) => KatalogApi(
    baseUrl: 'http://test',
    tokenProvider: () => token,
    client: MockClient((request) async {
      requests.add(request);
      return respond(request);
    }),
  );
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Widget _app(Widget home) => MaterialApp(theme: buildAppTheme(), home: home);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('Item model', () {
    test('keeps the category and condition codes from the API', () {
      final item = Item.fromJson(_itemJson(category: 'ELEKTRONIK'));

      expect(item.category, 'ELEKTRONIK');
      expect(item.condition, 'BAIK');
    });
  });

  group('KatalogApi: edit and delete', () {
    test('updateItem without a photo sends one JSON PATCH', () async {
      // Arrange
      final server = _FakeServer(
        (_) => _json(_itemJson(type: 'ADOPSI', price: null)),
      );

      // Act: change a JUAL item into a free (ADOPSI) item.
      await server.api().updateItem(
        id: 'item-1',
        name: 'Buku Kalkulus',
        description: 'Edisi 9, masih mulus.',
        category: 'BUKU',
        condition: 'BAIK',
        locationName: 'Perpustakaan UI',
        contact: '081234567890',
        transactionType: 'ADOPSI',
      );

      // Assert
      expect(server.requests, hasLength(1));
      final request = server.requests.single;
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/v1/items/item-1/');
      expect(request.headers['Content-Type'], startsWith('application/json'));
      expect(request.headers['Authorization'], 'Token test-token');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body.containsKey('price'), isTrue);
      expect(body['price'], isNull); // a free item must clear its price
    });

    test('updateItem with a photo sends JSON first, then the photo', () async {
      final server = _FakeServer((_) => _json(_itemJson()));

      await server.api().updateItem(
        id: 'item-1',
        name: 'Buku Kalkulus',
        description: 'Edisi 9, masih mulus.',
        category: 'BUKU',
        condition: 'BAIK',
        locationName: 'Perpustakaan UI',
        contact: '081234567890',
        transactionType: 'JUAL',
        price: 50000,
        photoBytes: Uint8List.fromList([1, 2, 3]),
        photoFilename: 'foto.jpg',
      );

      expect(server.requests, hasLength(2));
      expect(
        server.requests[0].headers['Content-Type'],
        startsWith('application/json'),
      );
      expect(server.requests[1].method, 'PATCH');
      expect(
        server.requests[1].headers['Content-Type'],
        startsWith('multipart/form-data'),
      );
      expect(server.requests[1].body, contains('name="photo"'));
    });

    test('deleteItem sends DELETE with the token', () async {
      final server = _FakeServer((_) => http.Response('', 204));

      await server.api().deleteItem('item-1');

      final request = server.requests.single;
      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/v1/items/item-1/');
      expect(request.headers['Authorization'], 'Token test-token');
    });
  });

  group('KatalogApi: owner decisions', () {
    test('accept and reject call terima/ and tolak/', () async {
      final server = _FakeServer(
        (_) => _json(_requestJson(id: 'r1', role: 'owner')),
      );
      final api = server.api();

      await api.respondToRequest(id: 'r1', accept: true);
      await api.respondToRequest(id: 'r1', accept: false);

      expect(server.requests[0].method, 'POST');
      expect(server.requests[0].url.path, '/api/v1/transactions/r1/terima/');
      expect(server.requests[1].url.path, '/api/v1/transactions/r1/tolak/');
    });

    test('404 says the request was already decided', () async {
      final server = _FakeServer((_) => _json({'detail': 'Not found.'}, 404));

      await expectLater(
        server.api().respondToRequest(id: 'r1', accept: true),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Permintaan ini sudah diproses atau tidak ditemukan.',
          ),
        ),
      );
    });

    test('cancel and complete call batal/ and selesai/', () async {
      final server = _FakeServer(
        (_) => _json(_requestJson(id: 'r1', role: 'requester')),
      );
      final api = server.api();

      await api.cancelRequest('r1');
      await api.completeRequest('r1');

      expect(server.requests[0].method, 'POST');
      expect(server.requests[0].url.path, '/api/v1/transactions/r1/batal/');
      expect(server.requests[1].url.path, '/api/v1/transactions/r1/selesai/');
      expect(server.requests[1].headers['Authorization'], 'Token test-token');
    });
  });

  group('KatalogApi: 401/403 handling', () {
    test('403 for a logged-in user shows the server message', () async {
      final server = _FakeServer(
        (_) => _json({
          'detail': 'Only the owner of this item can change it.',
        }, 403),
      );

      await expectLater(
        server.api().deleteItem('item-1'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.needsLogin, 'needsLogin', isFalse)
              .having(
                (e) => e.message,
                'message',
                'Only the owner of this item can change it.',
              ),
        ),
      );
    });

    test('403 for a guest asks to log in', () async {
      final server = _FakeServer((_) => _json({'detail': 'Forbidden'}, 403));

      await expectLater(
        server.api(token: null).deleteItem('item-1'),
        throwsA(
          isA<ApiException>().having((e) => e.needsLogin, 'needsLogin', isTrue),
        ),
      );
    });
  });

  group('Screens', () {
    testWidgets('edit form sends the stored category code', (tester) async {
      _phone(tester);
      final server = _FakeServer(
        (_) => _json(_itemJson(category: 'ELEKTRONIK')),
      );
      final item = Item.fromJson(_itemJson(category: 'ELEKTRONIK'));

      await tester.pumpWidget(
        _app(CreateItemPage(api: server.api(), item: item)),
      );
      await tester.tap(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();

      final body =
          jsonDecode(server.requests.single.body) as Map<String, dynamic>;
      expect(body['category'], 'ELEKTRONIK');
      expect(find.text('Perubahan disimpan'), findsOneWidget);
    });

    testWidgets('Barang saya deletes an item after confirmation', (
      tester,
    ) async {
      _phone(tester);
      final server = _FakeServer((request) {
        if (request.method == 'DELETE') return http.Response('', 204);
        return _json(_page([_itemJson()]));
      });

      await tester.pumpWidget(_app(MyItemsPage(api: server.api())));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus barang'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus barang?'), findsOneWidget); // confirmation
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(server.requests.where((r) => r.method == 'DELETE'), hasLength(1));
      expect(find.text('Barang berhasil dihapus.'), findsOneWidget);
    });

    testWidgets('only the owner of a PENDING request can accept it', (
      tester,
    ) async {
      _phone(tester);
      final server = _FakeServer((request) {
        if (request.method == 'POST') {
          return _json(
            _requestJson(id: 'r1', role: 'owner', status: 'DITERIMA'),
          );
        }
        return _json(
          _page([
            _requestJson(id: 'r1', role: 'owner'),
            _requestJson(id: 'r2', role: 'requester'),
          ]),
        );
      });

      await tester.pumpWidget(_app(TransactionHistoryPage(api: server.api())));
      await tester.pumpAndSettle();

      // One owner row with PENDING status → one pair of decision buttons.
      expect(find.text('Terima'), findsOneWidget);
      expect(find.text('Tolak'), findsOneWidget);

      await tester.tap(find.text('Terima'));
      await tester.pumpAndSettle();
      expect(
        find.text('Permintaan lain untuk barang ini akan ditolak otomatis.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Terima').last); // the dialog button
      await tester.pumpAndSettle();

      final posts = server.requests.where((r) => r.method == 'POST');
      expect(posts.single.url.path, '/api/v1/transactions/r1/terima/');
      expect(find.text('Permintaan diterima.'), findsOneWidget);
    });

    testWidgets('owner marks an accepted request as finished', (tester) async {
      _phone(tester);
      final server = _FakeServer((request) {
        if (request.method == 'POST') {
          return _json(
            _requestJson(id: 'r1', role: 'owner', status: 'SELESAI'),
          );
        }
        return _json(
          _page([_requestJson(id: 'r1', role: 'owner', status: 'DITERIMA')]),
        );
      });

      await tester.pumpWidget(_app(TransactionHistoryPage(api: server.api())));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai selesai'));
      await tester.pumpAndSettle();
      expect(find.text('Pastikan barang sudah diserahkan ke bagas.'), findsOne);
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      final posts = server.requests.where((r) => r.method == 'POST');
      expect(posts.single.url.path, '/api/v1/transactions/r1/selesai/');
      expect(find.text('Transaksi selesai.'), findsOneWidget);
    });

    testWidgets('requester cancels a waiting request', (tester) async {
      _phone(tester);
      final server = _FakeServer((request) {
        if (request.method == 'POST') {
          return _json(
            _requestJson(id: 'r2', role: 'requester', status: 'DIBATALKAN'),
          );
        }
        return _json(_page([_requestJson(id: 'r2', role: 'requester')]));
      });

      await tester.pumpWidget(_app(TransactionHistoryPage(api: server.api())));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batalkan permintaan'));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan permintaan?'), findsOneWidget);
      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();

      final posts = server.requests.where((r) => r.method == 'POST');
      expect(posts.single.url.path, '/api/v1/transactions/r2/batal/');
      expect(find.text('Permintaan dibatalkan.'), findsOneWidget);
    });

    testWidgets('CreateItemPage transaction chips keep dark contrast text', (
      tester,
    ) async {
      _phone(tester);
      final server = _FakeServer((_) => _json(_itemJson()));

      await tester.pumpWidget(_app(CreateItemPage(api: server.api())));
      await tester.pumpAndSettle();

      ChoiceChip chipFor(String label) => tester.widget<ChoiceChip>(
        find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip)),
      );

      expect(chipFor('Berikan gratis').selected, isTrue);
      expect(chipFor('Berikan gratis').labelStyle?.color, AppColors.ink);
      expect(chipFor('Jual dengan harga').selected, isFalse);
      expect(chipFor('Jual dengan harga').labelStyle?.color, AppColors.ink);
      expect(chipFor('Jual dengan harga').backgroundColor, AppColors.surface);

      await tester.tap(find.text('Jual dengan harga'));
      await tester.pumpAndSettle();

      expect(chipFor('Berikan gratis').selected, isFalse);
      expect(chipFor('Berikan gratis').labelStyle?.color, AppColors.ink);
      expect(chipFor('Jual dengan harga').selected, isTrue);
      expect(chipFor('Jual dengan harga').labelStyle?.color, AppColors.ink);
    });

    testWidgets('finished requests show no action buttons', (tester) async {
      _phone(tester);
      final server = _FakeServer(
        (_) => _json(
          _page([
            _requestJson(id: 'r1', role: 'owner', status: 'SELESAI'),
            _requestJson(id: 'r2', role: 'requester', status: 'DITOLAK'),
            _requestJson(id: 'r3', role: 'requester', status: 'DIBATALKAN'),
          ]),
        ),
      );

      await tester.pumpWidget(_app(TransactionHistoryPage(api: server.api())));
      await tester.pumpAndSettle();

      expect(find.text('Lihat detail transaksi'), findsNWidgets(3));
      for (final label in [
        'Terima',
        'Tolak',
        'Tandai selesai',
        'Batalkan permintaan',
      ]) {
        expect(find.text(label), findsNothing);
      }
    });
  });
}
