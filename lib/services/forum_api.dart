import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/forum_post.dart';

class ForumApiException implements Exception {
  const ForumApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ForumApi {
  ForumApi({
    http.Client? client,
    String? baseUrl,
    String? Function()? tokenProvider,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? apiBaseUrl,
       _tokenProvider = tokenProvider;

  final http.Client _client;
  final String _baseUrl;
  final String? Function()? _tokenProvider;

  Map<String, String> _headers({bool hasJsonBody = false}) {
    final token = _tokenProvider?.call();
    return {
      'Accept': 'application/json',
      if (hasJsonBody) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Token $token',
    };
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$_baseUrl$path').replace(queryParameters: query);

  Future<List<ForumPost>> fetchPosts({String search = ''}) async {
    final query = <String, String>{
      if (search.trim().isNotEmpty) 'search': search.trim(),
    };
    final data = await _get(_uri('/api/forum/posts/', query));
    return _asList(data)
        .map((item) => ForumPost.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<ForumPost>> fetchSavedPosts({String search = ''}) async {
    final query = <String, String>{
      if (search.trim().isNotEmpty) 'search': search.trim(),
    };
    final data = await _get(_uri('/api/forum/posts/saved/', query));
    return _asList(data)
        .map((item) => ForumPost.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<ForumPost> fetchPost(int id) async {
    final data = await _get(_uri('/api/forum/posts/$id/'));
    return ForumPost.fromJson(data);
  }

  Future<ForumPost> createPost({
    required String title,
    required String content,
    required String category,
    List<({String name, Uint8List bytes})> attachments = const [],
  }) async {
    if (attachments.isNotEmpty) {
      return _savePostWithAttachments(
        title: title,
        content: content,
        category: category,
        attachments: attachments,
      );
    }
    try {
      final response = await _client.post(
        _uri('/api/forum/posts/'),
        headers: _headers(hasJsonBody: true),
        body: jsonEncode({
          'title': title,
          'content': content,
          'category': category,
        }),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw ForumApiException(
          'Silakan masuk terlebih dahulu untuk membuat postingan.',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode != 201) {
        throw ForumApiException(
          'Postingan gagal dibuat (HTTP ${response.statusCode}).',
        );
      }
      return ForumPost.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } on ForumApiException {
      rethrow;
    } on FormatException {
      throw const ForumApiException('Respons server bukan JSON yang valid.');
    } catch (_) {
      throw const ForumApiException('Tidak bisa terhubung ke server Forum.');
    }
  }

  Future<ForumPost> updatePost({
    required int id,
    required String title,
    required String content,
    required String category,
    List<({String name, Uint8List bytes})> attachments = const [],
  }) async {
    if (attachments.isNotEmpty) {
      return _savePostWithAttachments(
        id: id,
        title: title,
        content: content,
        category: category,
        attachments: attachments,
      );
    }
    final data = await _mutate(
      'PATCH',
      _uri('/api/forum/posts/$id/'),
      body: {'title': title, 'content': content, 'category': category},
    );
    return ForumPost.fromJson(data as Map<String, dynamic>);
  }

  Future<ForumPost> _savePostWithAttachments({
    int? id,
    required String title,
    required String content,
    required String category,
    required List<({String name, Uint8List bytes})> attachments,
  }) async {
    try {
      final request = http.MultipartRequest(
        id == null ? 'POST' : 'PATCH',
        _uri(id == null ? '/api/forum/posts/' : '/api/forum/posts/$id/'),
      );
      request.headers.addAll(_headers());
      request.fields.addAll({
        'title': title,
        'content': content,
        'category': category,
      });
      for (var i = 0; i < attachments.length; i++) {
        final attachment = attachments[i];
        request.files.add(http.MultipartFile.fromBytes(
          'uploaded_attachments[$i]',
          attachment.bytes,
          filename: attachment.name,
        ));
      }
      final streamed = await _client.send(request);
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw ForumApiException(
          'Silakan masuk terlebih dahulu untuk mengelola postingan.',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode != (id == null ? 201 : 200)) {
        throw ForumApiException(
          'Postingan gagal disimpan (HTTP ${response.statusCode}).',
        );
      }
      return ForumPost.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } on ForumApiException {
      rethrow;
    } on FormatException {
      throw const ForumApiException('Respons server bukan JSON yang valid.');
    } catch (_) {
      throw const ForumApiException('Tidak bisa terhubung ke server Forum.');
    }
  }

  Future<void> deletePost(int id) async {
    await _mutate('DELETE', _uri('/api/forum/posts/$id/'));
  }

  Future<void> togglePostLike(int id) async {
    await _mutate('POST', _uri('/api/forum/posts/$id/like/'));
  }

  Future<void> togglePostSave(int id) async {
    await _mutate('POST', _uri('/api/forum/posts/$id/save/'));
  }

  Future<List<ForumComment>> fetchComments(int postId) async {
    final data = await _get(_uri('/api/forum/comments/', {'post': '$postId'}));
    return _asList(data)
        .map((item) => ForumComment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<ForumComment> createComment({
    required int postId,
    required String content,
    int? parentId,
  }) async {
    try {
      final response = await _client.post(
        _uri('/api/forum/comments/'),
        headers: _headers(hasJsonBody: true),
        body: jsonEncode({
          'post': postId,
          'content': content,
          'parent': ?parentId,
        }),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw ForumApiException(
          'Silakan masuk terlebih dahulu untuk mengirim komentar.',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode != 201) {
        throw ForumApiException(
          'Komentar gagal dikirim (HTTP ${response.statusCode}).',
        );
      }
      return ForumComment.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } on ForumApiException {
      rethrow;
    } on FormatException {
      throw const ForumApiException('Respons server bukan JSON yang valid.');
    } catch (_) {
      throw const ForumApiException('Tidak bisa terhubung ke server Forum.');
    }
  }

  Future<ForumComment> updateComment({
    required int id,
    required String content,
  }) async {
    final data = await _mutate(
      'PATCH',
      _uri('/api/forum/comments/$id/'),
      body: {'content': content},
    );
    return ForumComment.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteComment(int id) async {
    await _mutate('DELETE', _uri('/api/forum/comments/$id/'));
  }

  Future<dynamic> _mutate(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final headers = _headers(hasJsonBody: body != null);
      final encodedBody = body == null ? null : jsonEncode(body);
      final response = switch (method) {
        'POST' => await _client.post(uri, headers: headers, body: encodedBody),
        'PATCH' => await _client.patch(
          uri,
          headers: headers,
          body: encodedBody,
        ),
        'DELETE' => await _client.delete(uri, headers: headers),
        _ => throw ArgumentError.value(method, 'method'),
      };
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw ForumApiException(
          'Silakan masuk atau periksa izin akunmu.',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ForumApiException(
          'Permintaan Forum gagal (HTTP ${response.statusCode}).',
        );
      }
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on ForumApiException {
      rethrow;
    } on FormatException {
      throw const ForumApiException('Respons server bukan JSON yang valid.');
    } catch (_) {
      throw const ForumApiException('Tidak bisa terhubung ke server Forum.');
    }
  }

  List<dynamic> _asList(dynamic data) {
    if (data is List<dynamic>) return data;
    if (data is Map<String, dynamic> && data['results'] is List<dynamic>) {
      return data['results'] as List<dynamic>;
    }
    throw const ForumApiException('Format respons Forum tidak dikenali.');
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    try {
      final response = await _client.get(uri, headers: _headers());
      if (response.statusCode == 404) {
        throw const ForumApiException('Diskusi tidak ditemukan.');
      }
      if (response.statusCode != 200) {
        throw ForumApiException('Server membalas HTTP ${response.statusCode}.');
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
      // List responses are wrapped so callers can share the same JSON parser.
      if (decoded is List<dynamic>) return {'results': decoded};
      throw const ForumApiException('Format respons Forum tidak dikenali.');
    } on ForumApiException {
      rethrow;
    } on FormatException {
      throw const ForumApiException('Respons server bukan JSON yang valid.');
    } catch (_) {
      throw const ForumApiException('Tidak bisa terhubung ke server Forum.');
    }
  }
}
