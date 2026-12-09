import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:ui_kembali_mobile/models/forum_post.dart';
import 'package:ui_kembali_mobile/screens/forum/forum_page.dart';
import 'package:ui_kembali_mobile/services/auth_state.dart';
import 'package:ui_kembali_mobile/services/forum_api.dart';

Map<String, dynamic> _postJson({int id = 7}) => {
  'id': id,
  'title': 'Diskusi contoh',
  'content': 'Isi diskusi contoh',
  'category': 'TANYA',
  'author': 'dimas',
  'created_at': '2026-12-01T10:00:00Z',
  'like_count': 2,
  'comment_count': 1,
  'is_liked': true,
  'is_saved': false,
  'attachments': [],
};

void main() {
  group('ForumApi', () {
    test('sends the AuthState token with write requests', () async {
      final requests = <http.Request>[];
      final api = ForumApi(
        baseUrl: 'https://example.test',
        tokenProvider: () => 'forum-token',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'POST' &&
              request.url.path.endsWith('/posts/')) {
            return http.Response(jsonEncode(_postJson()), 201);
          }
          if (request.method == 'POST') return http.Response('{}', 200);
          if (request.method == 'PATCH') {
            return http.Response(jsonEncode(_postJson()), 200);
          }
          return http.Response('', 204);
        }),
      );

      await api.createPost(title: 'Judul', content: 'Isi', category: 'TANYA');
      await api.togglePostLike(7);
      await api.togglePostSave(7);
      await api.updatePost(
        id: 7,
        title: 'Judul baru',
        content: 'Isi baru',
        category: 'TIPS',
      );
      await api.deletePost(7);
      await api.updateComment(id: 9, content: 'Komentar diperbarui');
      await api.deleteComment(9);

      expect(requests, hasLength(7));
      expect(
        requests.every(
          (request) => request.headers['Authorization'] == 'Token forum-token',
        ),
        isTrue,
      );
      expect(requests.map((request) => request.method), [
        'POST',
        'POST',
        'POST',
        'PATCH',
        'DELETE',
        'PATCH',
        'DELETE',
      ]);
    });

    test('parses a public post and its interaction state', () async {
      final api = ForumApi(
        baseUrl: 'https://example.test',
        client: MockClient(
          (_) async => http.Response(jsonEncode([_postJson()]), 200),
        ),
      );

      final posts = await api.fetchPosts();

      expect(posts.single.title, 'Diskusi contoh');
      expect(posts.single.isLiked, isTrue);
      expect(posts.single.isSaved, isFalse);
      expect(posts.single.likeCount, 2);
    });
  });

  testWidgets('ForumPage displays posts from its API', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthState(),
        child: MaterialApp(home: ForumPage(api: _ForumApiStub())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Diskusi contoh'), findsOneWidget);
    expect(find.text('dimas'), findsOneWidget);
  });
}

class _ForumApiStub extends ForumApi {
  @override
  Future<List<ForumPost>> fetchPosts({String search = ''}) async => [
    ForumPost.fromJson(_postJson()),
  ];
}
