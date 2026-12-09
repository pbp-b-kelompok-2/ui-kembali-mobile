import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/report.dart';
import '../models/review.dart';
import '../models/transaction.dart';
import 'katalog_api.dart' show ApiException;

export 'katalog_api.dart' show ApiException;

/// Calls the Django REST Framework endpoints of the Review & Report module,
/// under `/api/v1/review-report/` (see review_report/api_urls.py).
///
/// The business rules (who may review, report limits, PENDING-only edits)
/// live on the server; this class only sends requests and turns error
/// responses into a readable [ApiException].
class ReviewReportApi {
  ReviewReportApi({
    http.Client? client,
    String? baseUrl,
    String? Function()? tokenProvider,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? apiBaseUrl,
       _tokenProvider = tokenProvider;

  static const _prefix = '/api/v1/review-report';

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
      Uri.parse('$_baseUrl$_prefix$path').replace(
        queryParameters: query == null || query.isEmpty ? null : query,
      );

  // --- transactions & reviews -----------------------------------------------

  /// `GET transactions/`: riwayat transaksi with `review_id` / `can_review`.
  Future<TransactionPage> fetchTransactions({int page = 1}) async {
    final json = await _send('GET', _uri('/transactions/', {'page': '$page'}));
    return TransactionPage.fromJson(json!);
  }

  /// `POST transactions/<id>/review/`: review a finished transaction.
  Future<Review> createReview({
    required String transactionId,
    required int rating,
    required String comment,
  }) async {
    final json = await _send(
      'POST',
      _uri('/transactions/$transactionId/review/'),
      body: {'rating': rating, 'comment': comment},
      notFoundMessage: 'Transaksi tidak ditemukan.',
    );
    return Review.fromJson(json!);
  }

  /// `GET reviews/mine/`: Ulasan Saya. [rating] 1..5, [transactionType]
  /// ADOPSI or JUAL; empty values mean "all".
  Future<ReviewPage> fetchMyReviews({
    int? rating,
    String transactionType = '',
    int page = 1,
  }) async {
    final json = await _send(
      'GET',
      _uri('/reviews/mine/', _reviewQuery(rating, transactionType, page)),
    );
    return ReviewPage.fromJson(json!);
  }

  /// `GET users/<id>/reviews/`: public reviews a seller received, with the
  /// rating summary.
  Future<ReviewPage> fetchUserReviews(
    int userId, {
    int? rating,
    String transactionType = '',
    int page = 1,
  }) async {
    final json = await _send(
      'GET',
      _uri(
        '/users/$userId/reviews/',
        _reviewQuery(rating, transactionType, page),
      ),
      notFoundMessage: 'Pengguna tidak ditemukan.',
    );
    return ReviewPage.fromJson(json!);
  }

  /// `GET reviews/<id>/` (public).
  Future<Review> fetchReview(String id) async {
    final json = await _send(
      'GET',
      _uri('/reviews/$id/'),
      notFoundMessage: 'Ulasan tidak ditemukan.',
    );
    return Review.fromJson(json!);
  }

  /// `PATCH reviews/<id>/` (author only).
  Future<Review> updateReview({
    required String id,
    required int rating,
    required String comment,
  }) async {
    final json = await _send(
      'PATCH',
      _uri('/reviews/$id/'),
      body: {'rating': rating, 'comment': comment},
      notFoundMessage: 'Ulasan tidak ditemukan.',
    );
    return Review.fromJson(json!);
  }

  /// `DELETE reviews/<id>/` (author only).
  Future<void> deleteReview(String id) async {
    await _send(
      'DELETE',
      _uri('/reviews/$id/'),
      notFoundMessage: 'Ulasan sudah dihapus atau tidak ditemukan.',
    );
  }

  Map<String, String> _reviewQuery(int? rating, String type, int page) => {
    if (rating != null) 'rating': '$rating',
    if (type.isNotEmpty) 'transaction_type': type,
    'page': '$page',
  };

  // --- reports --------------------------------------------------------------

  /// `GET reports/`: Laporan Saya, optionally filtered by [status] or
  /// [category].
  Future<ReportPage> fetchMyReports({
    String status = '',
    String category = '',
    int page = 1,
  }) async {
    final json = await _send(
      'GET',
      _uri('/reports/', {
        if (status.isNotEmpty) 'status': status,
        if (category.isNotEmpty) 'category': category,
        'page': '$page',
      }),
    );
    return ReportPage.fromJson(json!);
  }

  /// `POST reports/`: report one barang or one pengguna.
  Future<Report> createReport({
    required ReportTarget target,
    required String category,
    required String description,
  }) async {
    final json = await _send(
      'POST',
      _uri('/reports/'),
      body: {
        'category': category,
        'description': description,
        if (target.isItem)
          'target_item': target.itemId
        else
          'target_user': target.userId,
      },
    );
    return Report.fromJson(json!);
  }

  /// `GET reports/<id>/` (reporter or moderator).
  Future<Report> fetchReport(String id) async {
    final json = await _send(
      'GET',
      _uri('/reports/$id/'),
      notFoundMessage: 'Laporan tidak ditemukan.',
    );
    return Report.fromJson(json!);
  }

  /// `PATCH reports/<id>/` (reporter, while PENDING).
  Future<Report> updateReport({
    required String id,
    required String category,
    required String description,
  }) async {
    final json = await _send(
      'PATCH',
      _uri('/reports/$id/'),
      body: {'category': category, 'description': description},
      notFoundMessage: 'Laporan tidak ditemukan.',
    );
    return Report.fromJson(json!);
  }

  /// `DELETE reports/<id>/` (reporter, while PENDING).
  Future<void> deleteReport(String id) async {
    await _send(
      'DELETE',
      _uri('/reports/$id/'),
      notFoundMessage: 'Laporan sudah dihapus atau tidak ditemukan.',
    );
  }

  // --- plumbing -------------------------------------------------------------

  /// Sends one request and returns the decoded JSON object, or null for an
  /// empty body (204 after DELETE).
  Future<Map<String, dynamic>?> _send(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    String notFoundMessage = 'Data tidak ditemukan.',
  }) async {
    try {
      final request = http.Request(method, uri)
        ..headers.addAll(_headers(hasJsonBody: body != null));
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      _ensureSuccess(response, notFoundMessage: notFoundMessage);
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on ApiException {
      rethrow;
    } on FormatException {
      throw const ApiException('Respons server tidak valid.');
    } catch (_) {
      throw const ApiException('Tidak bisa terhubung ke server.');
    }
  }

  /// Throws [ApiException] when the server response is not successful.
  void _ensureSuccess(
    http.Response response, {
    required String notFoundMessage,
  }) {
    final statusCode = response.statusCode;
    if (statusCode >= 200 && statusCode < 300) return;

    // 401, or 403 without a token: the user is a guest and must log in.
    // 403 with a token: logged in, but the rule says no (e.g. not the author).
    final token = _tokenProvider?.call();
    final isGuest = token == null || token.isEmpty;
    if (statusCode == 401 || (statusCode == 403 && isGuest)) {
      throw ApiException(
        'Masuk dulu untuk melanjutkan.',
        statusCode: statusCode,
        needsLogin: true,
      );
    }
    if (statusCode == 403) {
      throw ApiException(
        _serverMessage(response) ?? 'Kamu tidak punya akses untuk aksi ini.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 404) {
      throw ApiException(notFoundMessage, statusCode: statusCode);
    }
    // 400: invalid input, 409: a business rule (already reviewed, report
    // limit, review already started, ...). Both carry a message to show.
    final message =
        _serverMessage(response) ?? 'Server membalas HTTP $statusCode.';
    throw ApiException(message, statusCode: statusCode);
  }

  String? _serverMessage(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'] ?? decoded['message'];
        if (detail is String && detail.isNotEmpty) return detail;
        for (final value in decoded.values) {
          if (value is List && value.isNotEmpty) return value.first.toString();
          if (value is String && value.isNotEmpty) return value;
        }
      }
      if (decoded is List && decoded.isNotEmpty) return decoded.first.toString();
    } on FormatException {
      // Use the HTTP status when the server does not return JSON.
    }
    return null;
  }
}
