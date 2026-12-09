import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:ui_kembali_mobile/screens/profile/profile_page.dart';
import 'package:ui_kembali_mobile/services/auth_state.dart';
import 'package:ui_kembali_mobile/services/profile_api.dart';
import 'package:ui_kembali_mobile/services/review_report_api.dart';
import 'package:ui_kembali_mobile/theme.dart';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200);

Widget _app({required bool hasCompletedTransaction}) {
  final profileApi = ProfileApi(
    baseUrl: 'http://test',
    tokenProvider: () => 'test-token',
    client: MockClient((_) async => _json({
      'user_id': 7,
      'username': 'mahasiswa',
      'nama': 'Nama Mahasiswa',
      'faculty': 'Fakultas Ilmu Komputer',
      'no_hp': '081234567890',
      'angkatan': '2024',
      'nama_panggilan': 'Nadia',
      'bio': '',
      'titik_favorit': 'Perpustakaan UI',
      'is_complete': true,
    })),
  );

  final reviewApi = ReviewReportApi(
    baseUrl: 'http://test',
    tokenProvider: () => 'test-token',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/transactions/')) {
        final transactions = hasCompletedTransaction
            ? [
                {
                  'id': 'tx-1',
                  'role': 'owner',
                  'counterpart': 'Raka',
                  'status': 'SELESAI',
                  'item': {
                    'id': 'item-1',
                    'owner': 'mahasiswa',
                    'owner_id': 7,
                    'is_owner': true,
                    'name': 'Buku',
                    'description': '',
                    'category_label': 'Buku',
                    'condition_label': 'Baik',
                    'photo_url': '',
                    'location_name': 'Kampus UI',
                    'transaction_type': 'JUAL',
                    'status': 'SELESAI',
                  },
                  'updated_at': '2026-10-01T05:00:00Z',
                  'review_id': null,
                  'can_review': false,
                },
              ]
            : <Map<String, dynamic>>[];
        return _json({
          'count': transactions.length,
          'page': 1,
          'num_pages': 1,
          'results': transactions,
        });
      }

      if (request.url.path.endsWith('/users/7/reviews/')) {
        return _json({
          'count': 0,
          'page': 1,
          'num_pages': 1,
          'results': <Map<String, dynamic>>[],
          'owner': 'mahasiswa',
          'summary': {'average': null, 'count': 0},
        });
      }

      return http.Response('Not found', 404);
    }),
  );

  return ChangeNotifierProvider(
    create: (_) => AuthState(initialToken: 'test-token'),
    child: MaterialApp(
      theme: buildAppTheme(),
      home: ProfilePage(profileApi: profileApi, reviewApi: reviewApi),
    ),
  );
}

void main() {
  testWidgets('shows a statistic with a value and omits empty categories', (
    tester,
  ) async {
    await tester.pumpWidget(_app(hasCompletedTransaction: true));
    await tester.pumpAndSettle();

    expect(find.text('1 transaksi'), findsOneWidget);
    expect(find.text('0 ulasan'), findsNothing);
    expect(find.textContaining('★'), findsNothing);
    expect(find.text('-'), findsNothing);
    expect(find.text('Belum ada ulasan'), findsNothing);
  });

  testWidgets('shows the empty review message when every statistic is empty', (
    tester,
  ) async {
    await tester.pumpWidget(_app(hasCompletedTransaction: false));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada ulasan'), findsOneWidget);
    expect(find.text('-'), findsNothing);
  });
}
