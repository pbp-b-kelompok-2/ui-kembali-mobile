import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/catalog_filter.dart';
import '../models/item.dart';
import '../models/transaction.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.needsLogin = false});

  final String message;
  final int? statusCode;

  /// The server answered 401/403: the user has to log in first.
  final bool needsLogin;

  @override
  String toString() => message;
}

/// Calls the Django REST Framework endpoints of the katalog module.
class KatalogApi {
  KatalogApi({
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

  /// `GET /api/v1/items/` with the same filters as the website catalog.
  Future<ItemPage> fetchItems({
    CatalogFilter filter = const CatalogFilter(),
    int page = 1,
  }) async {
    final params = {
      if (filter.query.isNotEmpty) 'q': filter.query,
      if (filter.category.isNotEmpty) 'category': filter.category,
      if (filter.type.isNotEmpty) 'type': filter.type,
      if (filter.condition.isNotEmpty) 'condition': filter.condition,
      if (filter.location.isNotEmpty) 'location': filter.location,
      if (filter.minPrice.isNotEmpty) 'min_price': filter.minPrice,
      if (filter.maxPrice.isNotEmpty) 'max_price': filter.maxPrice,
      if (filter.sort.isNotEmpty) 'sort': filter.sort,
      'page': '$page',
    };
    final json = await _get(_uri('/api/v1/items/', params));
    return ItemPage.fromJson(json);
  }

  /// `GET /api/v1/items/mine/` for the signed-in user's own barang.
  Future<ItemPage> fetchMyItems({int page = 1}) async {
    final json = await _get(_uri('/api/v1/items/mine/', {'page': '$page'}));
    return ItemPage.fromJson(json);
  }

  /// `GET /api/v1/transactions/` (login required). [type] is ADOPSI or JUAL.
  Future<TransactionPage> fetchTransactions({
    String type = '',
    int page = 1,
  }) async {
    final params = {if (type.isNotEmpty) 'type': type, 'page': '$page'};
    final json = await _get(_uri('/api/v1/transactions/', params));
    return TransactionPage.fromJson(json);
  }

  /// `GET /api/v1/items/<id>/`
  Future<Item> fetchItem(String id) async {
    final json = await _get(_uri('/api/v1/items/$id/'));
    return Item.fromJson(json);
  }

  /// `POST /api/v1/items/` to publish a new barang.
  Future<Item> createItem({
    required String name,
    required String description,
    required String category,
    required String condition,
    required String locationName,
    required String contact,
    required String transactionType,
    int? price,
    Uint8List? photoBytes,
    String? photoFilename,
  }) => _saveItem(
    method: 'POST',
    path: '/api/v1/items/',
    name: name,
    description: description,
    category: category,
    condition: condition,
    locationName: locationName,
    contact: contact,
    transactionType: transactionType,
    price: price,
    photoBytes: photoBytes,
    photoFilename: photoFilename,
  );

  /// `PATCH /api/v1/items/<id>/` to update one of the signed-in user's items.
  Future<Item> updateItem({
    required String id,
    required String name,
    required String description,
    required String category,
    required String condition,
    required String locationName,
    required String contact,
    required String transactionType,
    int? price,
    Uint8List? photoBytes,
    String? photoFilename,
  }) async {
    final path = '/api/v1/items/$id/';
    final item = await _saveItem(
      method: 'PATCH',
      path: path,
      name: name,
      description: description,
      category: category,
      condition: condition,
      locationName: locationName,
      contact: contact,
      transactionType: transactionType,
      price: price,
    );
    if (photoBytes == null) return item;

    return _updateItemPhoto(
      path: path,
      photoBytes: photoBytes,
      photoFilename: photoFilename,
    );
  }

  Future<Item> _updateItemPhoto({
    required String path,
    required Uint8List photoBytes,
    String? photoFilename,
  }) async {
    try {
      final request = http.MultipartRequest('PATCH', _uri(path))
        ..headers.addAll(_headers());
      request.files.add(
        http.MultipartFile.fromBytes(
          'photo',
          photoBytes,
          filename: photoFilename ?? 'foto-barang.jpg',
        ),
      );
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      _ensureSuccess(response);
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return Item.fromJson(json);
    } on ApiException {
      rethrow;
    } on FormatException {
      throw const ApiException('Respons server tidak valid.');
    } on Exception {
      throw const ApiException('Tidak bisa terhubung ke server.');
    }
  }

  Future<Item> _saveItem({
    required String method,
    required String path,
    required String name,
    required String description,
    required String category,
    required String condition,
    required String locationName,
    required String contact,
    required String transactionType,
    int? price,
    Uint8List? photoBytes,
    String? photoFilename,
  }) async {
    try {
      final fields = {
        'name': name,
        'description': description,
        'category': category,
        'condition': condition,
        'location_name': locationName,
        'contact': contact,
        'transaction_type': transactionType,
        if (price != null) 'price': price.toString(),
      };

      final http.BaseRequest request;
      if (photoBytes != null) {
        final multipartRequest = http.MultipartRequest(method, _uri(path))
          ..headers.addAll(_headers())
          ..fields.addAll(fields);
        multipartRequest.files.add(
          http.MultipartFile.fromBytes(
            'photo',
            photoBytes,
            filename: photoFilename ?? 'foto-barang.jpg',
          ),
        );
        request = multipartRequest;
      } else {
        request = http.Request(method, _uri(path))
          ..headers.addAll(_headers(hasJsonBody: true))
          ..body = jsonEncode({...fields, 'price': price});
      }
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      _ensureSuccess(response);
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return Item.fromJson(json);
    } on ApiException {
      rethrow;
    } on FormatException {
      throw const ApiException('Respons server tidak valid.');
    } on Exception {
      throw const ApiException('Tidak bisa terhubung ke server.');
    }
  }

  /// `DELETE /api/v1/items/<id>/` to remove one of the signed-in user's items.
  Future<void> deleteItem(String id) async {
    try {
      final response = await _client.delete(
        _uri('/api/v1/items/$id/'),
        headers: _headers(),
      );
      _ensureSuccess(response);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException('Tidak bisa terhubung ke server.');
    }
  }

  /// `POST /api/v1/items/<id>/ajukan/` to request an adoption or purchase.
  Future<void> requestItem(String id) async {
    try {
      final response = await _client.post(
        _uri('/api/v1/items/$id/ajukan/'),
        headers: _headers(hasJsonBody: true),
        body: '{}',
      );
      _ensureSuccess(response);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException('Tidak bisa terhubung ke server.');
    }
  }

  /// Accepts or rejects an incoming request from the transaction history.
  Future<void> respondToRequest({
    required String id,
    required bool accept,
  }) async {
    await _sendRequestAction(id, accept ? 'terima' : 'tolak');
  }

  /// The requester cancels a waiting or accepted request.
  Future<void> cancelRequest(String id) async {
    await _sendRequestAction(id, 'batal');
  }

  /// The owner marks an accepted request as handed over.
  Future<void> completeRequest(String id) async {
    await _sendRequestAction(id, 'selesai');
  }

  /// `POST /api/v1/transactions/<id>/<action>/` for terima, tolak, batal,
  /// and selesai.
  Future<void> _sendRequestAction(String id, String action) async {
    try {
      final response = await _client.post(
        _uri('/api/v1/transactions/$id/$action/'),
        headers: _headers(hasJsonBody: true),
        body: '{}',
      );
      // The server answers 404 when the request was already decided.
      _ensureSuccess(
        response,
        notFoundMessage: 'Permintaan ini sudah diproses atau tidak ditemukan.',
      );
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException('Tidak bisa terhubung ke server.');
    }
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    try {
      final response = await _client.get(uri, headers: _headers());
      _ensureSuccess(response);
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
    String notFoundMessage = 'Barang tidak ditemukan.',
  }) {
    final statusCode = response.statusCode;
    if (statusCode >= 200 && statusCode < 300) return;

    // 401, or 403 without a token: the user is a guest and must log in.
    // 403 with a token: logged in, but not allowed (e.g. not the owner).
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
    } on FormatException {
      // Use the HTTP status when the server does not return JSON.
    }
    return null;
  }
}
