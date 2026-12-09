import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:ui_kembali_mobile/models/item.dart';
import 'package:ui_kembali_mobile/models/report.dart';
import 'package:ui_kembali_mobile/models/review.dart';
import 'package:ui_kembali_mobile/models/transaction.dart';
import 'package:ui_kembali_mobile/screens/katalog/item_detail_page.dart';
import 'package:ui_kembali_mobile/screens/review_report/report_detail_page.dart';
import 'package:ui_kembali_mobile/screens/review_report/report_form_page.dart';
import 'package:ui_kembali_mobile/screens/review_report/review_form_page.dart';
import 'package:ui_kembali_mobile/screens/review_report/review_report_page.dart';
import 'package:ui_kembali_mobile/screens/review_report/user_reviews_page.dart';
import 'package:ui_kembali_mobile/screens/transactions/transaction_history_page.dart';
import 'package:ui_kembali_mobile/services/auth_state.dart';
import 'package:ui_kembali_mobile/services/katalog_api.dart';
import 'package:ui_kembali_mobile/services/review_report_api.dart';
import 'package:ui_kembali_mobile/theme.dart';

/// Tests for the Review & Report module (Muhammad Rifky Padjri).
/// The Django server is faked with MockClient (package:http/testing.dart).

Map<String, dynamic> _itemJson({
  String type = 'JUAL',
  bool isOwner = false,
  int? ownerId,
}) => {
  'id': 'item-1',
  'owner': 'raka',
  'owner_id': ?ownerId,
  'is_owner': isOwner,
  'name': 'Buku Kalkulus',
  'description': 'Edisi 9, masih mulus.',
  'category': 'BUKU',
  'category_label': 'Buku',
  'condition': 'BAIK',
  'condition_label': 'Baik',
  'photo_url': '',
  'location_name': 'Perpustakaan UI',
  'transaction_type': type,
  'price': type == 'JUAL' ? 50000 : null,
  'status': 'SELESAI',
};

Map<String, dynamic> _reviewJson({
  String id = 'rev-1',
  int rating = 5,
  bool isAuthor = true,
}) => {
  'id': id,
  'transaction': 'tx-1',
  'item_id': 'item-1',
  'item_name': 'Buku Kalkulus',
  'transaction_type': 'JUAL',
  'reviewer': 'bagas',
  'reviewee': 'raka',
  'reviewee_id': 7,
  'is_author': isAuthor,
  'rating': rating,
  'comment': 'Barang sesuai deskripsi, pemilik ramah.',
  'created_at': '2026-10-01T05:00:00Z',
  'updated_at': '2026-10-01T05:00:00Z',
};

Map<String, dynamic> _reportJson({
  String id = 'rep-1',
  String status = 'PENDING',
  bool canEdit = true,
  bool aboutItem = true,
}) => {
  'id': id,
  'category': 'SCAM',
  'category_label': 'Penipuan',
  'description': 'Penjual meminta transfer di luar aplikasi lalu menghilang.',
  'status': status,
  'status_label': reportStatuses[status],
  'target_type': aboutItem ? 'item' : 'user',
  'target_item': aboutItem ? {'id': 'item-1', 'name': 'Buku Kalkulus'} : null,
  'target_user': aboutItem ? null : {'id': 7, 'username': 'raka'},
  'public_result': status == 'RESOLVED' ? 'Akun pemilik sudah diperingatkan.' : '',
  'can_edit': canEdit,
  'created_at': '2026-10-02T05:00:00Z',
  'updated_at': '2026-10-02T05:00:00Z',
  'reviewed_at': status == 'PENDING' ? null : '2026-10-03T05:00:00Z',
  'resolved_at': status == 'RESOLVED' ? '2026-10-04T05:00:00Z' : null,
};

Map<String, dynamic> _transactionJson({
  required String id,
  String role = 'requester',
  String status = 'SELESAI',
  String? reviewId,
  bool canReview = false,
}) => {
  'id': id,
  'role': role,
  'counterpart': 'raka',
  'status': status,
  'item': _itemJson(),
  'updated_at': '2026-10-01T05:00:00Z',
  'review_id': reviewId,
  'can_review': canReview,
};

Map<String, dynamic> _page(
  List<Map<String, dynamic>> rows, {
  Map<String, dynamic>? extra,
}) => {
  'count': rows.length,
  'page': 1,
  'num_pages': 1,
  'results': rows,
  ...?extra,
};

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

/// A fake server that records every request it receives.
class _FakeServer {
  _FakeServer(this.respond);

  final http.Response Function(http.Request request) respond;
  final requests = <http.Request>[];

  MockClient get client => MockClient((request) async {
    requests.add(request);
    return respond(request);
  });

  ReviewReportApi api({String? token = 'test-token'}) => ReviewReportApi(
    baseUrl: 'http://test',
    tokenProvider: () => token,
    client: client,
  );

  Map<String, dynamic> body(int index) =>
      jsonDecode(requests[index].body) as Map<String, dynamic>;
}

Widget _app(Widget home) => ChangeNotifierProvider(
  create: (_) => AuthState(
    initialToken: 'test-token',
    initialProfileComplete: true,
  ),
  child: MaterialApp(theme: buildAppTheme(), home: home),
);

/// Opens [page] on top of a simple home, so the page can pop a result.
Widget _pushed(Widget page, {void Function(Object?)? onResult}) => _app(
  Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () async {
            final result = await Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => page));
            onResult?.call(result);
          },
          child: const Text('open'),
        ),
      ),
    ),
  ),
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('models', () {
    test('Review parses the transaction-derived identities', () {
      final review = Review.fromJson(_reviewJson(rating: 4));

      expect(review.rating, 4);
      expect(review.reviewer, 'bagas');
      expect(review.reviewee, 'raka');
      expect(review.revieweeId, 7);
      expect(review.isAdoption, isFalse);
      expect(review.wasEdited, isFalse);
    });

    test('ReviewPage reads the seller summary', () {
      final page = ReviewPage.fromJson(
        _page(
          [_reviewJson()],
          extra: {
            'owner': {'id': 7, 'username': 'raka'},
            'summary': {'average': 4.5, 'count': 2},
          },
        ),
      );

      expect(page.ownerUsername, 'raka');
      expect(page.summary!.averageLabel, '4,5');
      expect(page.summary!.count, 2);
    });

    test('an empty summary shows a dash', () {
      final summary = RatingSummary.fromJson({'average': null, 'count': 0});

      expect(summary.isEmpty, isTrue);
      expect(summary.averageLabel, '-');
    });

    test('Report knows its single target', () {
      final aboutUser = Report.fromJson(_reportJson(aboutItem: false));
      final aboutItem = Report.fromJson(_reportJson(status: 'RESOLVED'));

      expect(aboutUser.isAboutItem, isFalse);
      expect(aboutUser.targetUserId, 7);
      expect(aboutUser.targetLabel, 'Pengguna · raka');
      expect(aboutItem.targetItemId, 'item-1');
      expect(aboutItem.isClosed, isTrue);
      expect(aboutItem.publicResult, isNotEmpty);
    });

    test('Transaction reads review_id and can_review when present', () {
      final reviewed = Transaction.fromJson(
        _transactionJson(id: 'tx-1', reviewId: 'rev-1'),
      );
      final plain = Transaction.fromJson({
        ..._transactionJson(id: 'tx-2'),
      }..remove('can_review'));

      expect(reviewed.hasReview, isTrue);
      expect(plain.canReview, isFalse);
      expect(plain.hasReview, isFalse);
    });

    test('Item owner_id is optional', () {
      expect(Item.fromJson(_itemJson(ownerId: 7)).ownerId, 7);
      expect(Item.fromJson(_itemJson()).ownerId, isNull);
    });
  });

  group('ReviewReportApi', () {
    test('fetchUserReviews sends filters and the token', () async {
      final server = _FakeServer(
        (_) => _json(
          _page(
            [_reviewJson()],
            extra: {
              'summary': {'average': 5, 'count': 1},
            },
          ),
        ),
      );

      final page = await server.api().fetchUserReviews(
        7,
        rating: 5,
        transactionType: 'JUAL',
      );

      final request = server.requests.single;
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/review-report/users/7/reviews/');
      expect(request.url.queryParameters, {
        'rating': '5',
        'transaction_type': 'JUAL',
        'page': '1',
      });
      expect(request.headers['Authorization'], 'Token test-token');
      expect(page.summary!.count, 1);
    });

    test('createReview posts rating and comment as JSON', () async {
      final server = _FakeServer((_) => _json(_reviewJson(), 201));

      await server.api().createReview(
        transactionId: 'tx-1',
        rating: 5,
        comment: 'Barang sesuai deskripsi.',
      );

      final request = server.requests.single;
      expect(request.method, 'POST');
      expect(
        request.url.path,
        '/api/v1/review-report/transactions/tx-1/review/',
      );
      expect(request.headers['Content-Type'], startsWith('application/json'));
      expect(server.body(0), {
        'rating': 5,
        'comment': 'Barang sesuai deskripsi.',
      });
    });

    test('409 shows the business rule from the server', () async {
      final server = _FakeServer(
        (_) => _json({
          'detail': 'Transaksi ini sudah diulas. Edit ulasan yang ada.',
        }, 409),
      );

      expect(
        () => server.api().createReview(
          transactionId: 'tx-1',
          rating: 5,
          comment: 'Barang sesuai deskripsi.',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.message, 'message', contains('sudah diulas')),
        ),
      );
    });

    test('400 shows the first field error', () async {
      final server = _FakeServer(
        (_) => _json({
          'comment': ['Pastikan field ini memiliki paling sedikit 10 karakter.'],
        }, 400),
      );

      expect(
        () => server.api().updateReview(id: 'rev-1', rating: 3, comment: 'x'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('10 karakter'),
          ),
        ),
      );
    });

    test('403 without a token asks the user to log in', () async {
      final server = _FakeServer((_) => _json({'detail': 'no'}, 403));

      expect(
        () => server.api(token: null).fetchMyReviews(),
        throwsA(
          isA<ApiException>().having((e) => e.needsLogin, 'needsLogin', true),
        ),
      );
    });

    test('createReport sends exactly one target', () async {
      final server = _FakeServer((_) => _json(_reportJson(), 201));
      final api = server.api();

      await api.createReport(
        target: const ReportTarget.item(id: 'item-1', name: 'Buku'),
        category: 'SCAM',
        description: 'Penjual meminta transfer di luar aplikasi.',
      );
      await api.createReport(
        target: const ReportTarget.user(id: 7, name: 'raka'),
        category: 'HARASSMENT',
        description: 'Mengirim pesan kasar berkali-kali lewat chat.',
      );

      expect(server.requests.first.url.path, '/api/v1/review-report/reports/');
      expect(server.body(0)['target_item'], 'item-1');
      expect(server.body(0).containsKey('target_user'), isFalse);
      expect(server.body(1)['target_user'], 7);
      expect(server.body(1).containsKey('target_item'), isFalse);
    });

    test('fetchMyReports filters by status', () async {
      final server = _FakeServer((_) => _json(_page([_reportJson()])));

      final page = await server.api().fetchMyReports(status: 'PENDING');

      expect(server.requests.single.url.queryParameters['status'], 'PENDING');
      expect(page.results.single.category, 'SCAM');
    });

    test('updateReport PATCHes and deleteReport accepts 204', () async {
      final server = _FakeServer(
        (request) => request.method == 'DELETE'
            ? http.Response('', 204)
            : _json(_reportJson()),
      );
      final api = server.api();

      await api.updateReport(
        id: 'rep-1',
        category: 'SPAM',
        description: 'Iklan yang sama dipasang berulang kali.',
      );
      await api.deleteReport('rep-1');

      expect(server.requests[0].method, 'PATCH');
      expect(server.body(0)['category'], 'SPAM');
      expect(server.requests[1].method, 'DELETE');
      expect(server.requests[1].url.path, '/api/v1/review-report/reports/rep-1/');
    });
  });

  group('ReviewFormPage', () {
    testWidgets('needs a rating and a 10-character comment', (tester) async {
      _phone(tester);
      final server = _FakeServer((_) => _json(_reviewJson(), 201));
      await tester.pumpWidget(
        _app(
          ReviewFormPage(
            api: server.api(),
            transactionId: 'tx-1',
            itemName: 'Buku Kalkulus',
            counterpart: 'raka',
          ),
        ),
      );

      await tester.enterText(find.byKey(const ValueKey('review-comment')), 'ok');
      await tester.tap(find.text('Kirim ulasan'));
      await tester.pump();

      expect(find.text('Pilih rating 1–5 bintang.'), findsOneWidget);
      expect(find.text('Ulasan minimal 10 karakter.'), findsOneWidget);
      expect(server.requests, isEmpty);
    });

    testWidgets('sends the review and pops it', (tester) async {
      _phone(tester);
      Object? result;
      final server = _FakeServer((_) => _json(_reviewJson(rating: 4), 201));
      await tester.pumpWidget(
        _pushed(
          ReviewFormPage(
            api: server.api(),
            transactionId: 'tx-1',
            itemName: 'Buku Kalkulus',
            counterpart: 'raka',
          ),
          onResult: (value) => result = value,
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Ulasan untuk raka'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rating-star-4')));
      await tester.enterText(
        find.byKey(const ValueKey('review-comment')),
        'Barang sesuai deskripsi, pemilik ramah.',
      );
      await tester.tap(find.text('Kirim ulasan'));
      await tester.pumpAndSettle();

      expect(server.body(0)['rating'], 4);
      expect(result, isA<Review>());
      expect(find.text('Terima kasih, ulasan terkirim.'), findsOneWidget);
    });
  });

  group('ReviewReportPage', () {
    testWidgets('Transaksi tab offers the right review action', (tester) async {
      _phone(tester);
      final server = _FakeServer(
        (_) => _json(
          _page([
            _transactionJson(id: 'tx-1', canReview: true),
            _transactionJson(id: 'tx-2', reviewId: 'rev-1'),
            _transactionJson(id: 'tx-3', status: 'PENDING'),
          ]),
        ),
      );

      await tester.pumpWidget(_app(ReviewReportPage(api: server.api())));
      await tester.pumpAndSettle();

      expect(
        server.requests.first.url.path,
        '/api/v1/review-report/transactions/',
      );
      expect(find.text('Beri ulasan'), findsOneWidget);
      expect(find.text('Lihat ulasan'), findsOneWidget);
      expect(
        find.text('Ulasan bisa diberikan setelah transaksi selesai.'),
        findsOneWidget,
      );
    });

    testWidgets('Ulasan saya filters by rating', (tester) async {
      _phone(tester);
      final server = _FakeServer(
        (request) => request.url.path.endsWith('/reviews/mine/')
            ? _json(_page([_reviewJson()]))
            : _json(_page([])),
      );

      await tester.pumpWidget(_app(ReviewReportPage(api: server.api())));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ulasan saya'));
      await tester.pumpAndSettle();

      expect(find.text('Untuk raka · 1 Okt 2026'), findsOneWidget);

      await tester.tap(find.text('5 ★'));
      await tester.pumpAndSettle();

      final mine = server.requests
          .where((r) => r.url.path.endsWith('/reviews/mine/'))
          .toList();
      expect(mine.last.url.queryParameters['rating'], '5');
    });

    testWidgets('Laporan saya shows the empty state', (tester) async {
      _phone(tester);
      final server = _FakeServer((_) => _json(_page([])));

      await tester.pumpWidget(
        _app(ReviewReportPage(api: server.api(), initialTab: 2)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kamu belum pernah membuat laporan.'), findsOneWidget);
    });
  });

  group('UserReviewsPage', () {
    testWidgets('shows the rating summary', (tester) async {
      _phone(tester);
      final server = _FakeServer(
        (_) => _json(
          _page(
            [_reviewJson(), _reviewJson(id: 'rev-2', rating: 4)],
            extra: {
              'owner': {'id': 7, 'username': 'raka'},
              'summary': {'average': 4.5, 'count': 2},
            },
          ),
        ),
      );

      await tester.pumpWidget(
        _app(UserReviewsPage(api: server.api(), userId: 7)),
      );
      await tester.pumpAndSettle();

      expect(find.text('raka'), findsOneWidget);
      expect(find.text('4,5'), findsOneWidget);
      expect(find.text('2 ulasan dari transaksi selesai'), findsOneWidget);
    });
  });

  group('reports', () {
    testWidgets('ReportFormPage validates and sends the item target', (
      tester,
    ) async {
      _phone(tester);
      final server = _FakeServer((_) => _json(_reportJson(), 201));
      await tester.pumpWidget(
        _pushed(
          ReportFormPage(
            api: server.api(),
            target: const ReportTarget.item(id: 'item-1', name: 'Buku Kalkulus'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kirim laporan'));
      await tester.pump();
      expect(find.text('Pilih kategori laporan.'), findsOneWidget);
      expect(find.text('Deskripsi minimal 20 karakter.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('report-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Penipuan').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('report-description')),
        'Penjual meminta transfer di luar aplikasi lalu menghilang.',
      );
      await tester.tap(find.text('Kirim laporan'));
      await tester.pumpAndSettle();

      expect(server.body(0)['category'], 'SCAM');
      expect(server.body(0)['target_item'], 'item-1');
      expect(
        find.text('Laporan terkirim. Pantau statusnya di Laporan saya.'),
        findsOneWidget,
      );
    });

    testWidgets('a PENDING report can be deleted after confirming', (
      tester,
    ) async {
      _phone(tester);
      Object? result;
      final server = _FakeServer(
        (request) => request.method == 'DELETE'
            ? http.Response('', 204)
            : _json(_reportJson()),
      );
      await tester.pumpWidget(
        _pushed(
          ReportDetailPage(api: server.api(), reportId: 'rep-1'),
          onResult: (value) => result = value,
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Edit laporan'), findsOneWidget);
      await tester.tap(find.text('Hapus laporan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(server.requests.last.method, 'DELETE');
      expect(result, isTrue);
    });

    testWidgets('a report under review is read-only and shows the result', (
      tester,
    ) async {
      _phone(tester);
      final server = _FakeServer(
        (_) => _json(_reportJson(status: 'RESOLVED', canEdit: false)),
      );
      await tester.pumpWidget(
        _app(ReportDetailPage(api: server.api(), reportId: 'rep-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hasil penanganan'), findsOneWidget);
      expect(find.text('Akun pemilik sudah diperingatkan.'), findsOneWidget);
      expect(find.text('Edit laporan'), findsNothing);
      expect(find.text('Hapus laporan'), findsNothing);
    });
  });

  group('integration with other modules', () {
    testWidgets('Riwayat transaksi offers "Beri ulasan" only to the requester '
        'of a finished transaction', (tester) async {
      _phone(tester);
      final katalog = KatalogApi(
        baseUrl: 'http://test',
        tokenProvider: () => 'test-token',
        client: MockClient(
          (_) async => _json(
            _page([
              _transactionJson(id: 'tx-1'),
              _transactionJson(id: 'tx-2', role: 'owner'),
              _transactionJson(id: 'tx-3', status: 'DITERIMA'),
            ]),
          ),
        ),
      );

      await tester.pumpWidget(_app(TransactionHistoryPage(api: katalog)));
      await tester.pumpAndSettle();

      expect(find.text('Beri ulasan'), findsOneWidget);
    });

    testWidgets('item detail lets other users report the barang', (
      tester,
    ) async {
      _phone(tester);
      final katalog = KatalogApi(
        baseUrl: 'http://test',
        client: MockClient((_) async => _json(_itemJson(ownerId: 7))),
      );
      final item = Item.fromJson(_itemJson(ownerId: 7));

      await tester.pumpWidget(
        _app(ItemDetailPage(item: item, api: katalog)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Laporkan barang'), findsOneWidget);
      expect(find.text('Laporkan pemilik'), findsOneWidget);
      expect(find.text('Lihat ulasan pemilik'), findsOneWidget);

      await tester.tap(find.text('Laporkan barang'));
      await tester.pumpAndSettle();
      expect(find.text('Barang · Buku Kalkulus'), findsOneWidget);
    });

    testWidgets('owners do not see report actions on their own barang', (
      tester,
    ) async {
      _phone(tester);
      final katalog = KatalogApi(
        baseUrl: 'http://test',
        client: MockClient((_) async => _json(_itemJson(isOwner: true))),
      );

      await tester.pumpWidget(
        _app(
          ItemDetailPage(
            item: Item.fromJson(_itemJson(isOwner: true)),
            api: katalog,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Laporkan barang'), findsNothing);
    });
  });
}
