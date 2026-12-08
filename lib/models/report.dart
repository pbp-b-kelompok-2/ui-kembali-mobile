/// One private laporan from `/api/v1/review-report/reports/`.
///
/// A report targets exactly one barang or one pengguna. Only the reporter
/// (and authorised moderators) can read it; `internal_notes` is never sent.
class Report {
  const Report({
    required this.id,
    required this.category,
    required this.categoryLabel,
    required this.description,
    required this.status,
    required this.statusLabel,
    required this.targetType,
    required this.targetName,
    this.targetItemId,
    this.targetUserId,
    this.publicResult = '',
    this.canEdit = false,
    required this.createdAt,
    this.reviewedAt,
    this.resolvedAt,
  });

  final String id;
  final String category; // SCAM | PROHIBITED | MISLEADING | ...
  final String categoryLabel;
  final String description;
  final String status; // PENDING | IN_REVIEW | RESOLVED | REJECTED
  final String statusLabel;
  final String targetType; // item | user
  final String targetName; // item name or username
  final String? targetItemId;
  final int? targetUserId;
  final String publicResult; // the moderator's answer for the reporter
  final bool canEdit; // reporter, while still PENDING
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final DateTime? resolvedAt;

  bool get isAboutItem => targetType == 'item';
  bool get isPending => status == 'PENDING';
  bool get isClosed => status == 'RESOLVED' || status == 'REJECTED';

  /// "Barang · Buku Kalkulus" or "Pengguna · raka".
  String get targetLabel =>
      '${isAboutItem ? 'Barang' : 'Pengguna'} · $targetName';

  factory Report.fromJson(Map<String, dynamic> json) {
    final item = json['target_item'];
    final user = json['target_user'];
    final category = json['category'] as String? ?? 'OTHER';
    final status = json['status'] as String? ?? 'PENDING';
    return Report(
      id: json['id'] as String,
      category: category,
      categoryLabel:
          json['category_label'] as String? ??
          reportCategories[category] ??
          category,
      description: json['description'] as String? ?? '',
      status: status,
      statusLabel:
          json['status_label'] as String? ?? reportStatuses[status] ?? status,
      targetType:
          json['target_type'] as String? ?? (item != null ? 'item' : 'user'),
      targetName: item is Map<String, dynamic>
          ? item['name'] as String? ?? ''
          : user is Map<String, dynamic>
          ? user['username'] as String? ?? ''
          : '',
      targetItemId: item is Map<String, dynamic> ? '${item['id']}' : null,
      targetUserId: user is Map<String, dynamic>
          ? (user['id'] as num?)?.toInt()
          : null,
      publicResult: json['public_result'] as String? ?? '',
      canEdit: json['can_edit'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      reviewedAt: _date(json['reviewed_at']),
      resolvedAt: _date(json['resolved_at']),
    );
  }
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.parse(value).toLocal() : null;

/// Who or what a new report is about. Exactly one id is set.
class ReportTarget {
  const ReportTarget.item({required String id, required this.name})
    : itemId = id,
      userId = null;

  const ReportTarget.user({required int id, required this.name})
    : itemId = null,
      userId = id;

  final String? itemId;
  final int? userId;
  final String name;

  bool get isItem => itemId != null;

  String get label => '${isItem ? 'Barang' : 'Pengguna'} · $name';
}

class ReportPage {
  const ReportPage({
    required this.count,
    required this.page,
    required this.numPages,
    required this.results,
  });

  final int count;
  final int page;
  final int numPages;
  final List<Report> results;

  bool get hasMore => page < numPages;

  factory ReportPage.fromJson(Map<String, dynamic> json) {
    return ReportPage(
      count: (json['count'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      numPages: (json['num_pages'] as num?)?.toInt() ?? 1,
      results: (json['results'] as List<dynamic>)
          .map((row) => Report.fromJson(row as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Report.Category choices on the server, in the same order.
const reportCategories = {
  'SCAM': 'Penipuan',
  'PROHIBITED': 'Barang terlarang',
  'MISLEADING': 'Deskripsi menyesatkan',
  'HARASSMENT': 'Pelecehan',
  'SPAM': 'Spam',
  'OTHER': 'Lainnya',
};

/// Report.Status choices on the server, in moderation order.
const reportStatuses = {
  'PENDING': 'Menunggu pemeriksaan',
  'IN_REVIEW': 'Sedang diperiksa',
  'RESOLVED': 'Selesai ditangani',
  'REJECTED': 'Ditolak',
};

/// Limits from review_report.serializers.ReportUpdateSerializer.
const reportDescriptionMinLength = 20;
const reportDescriptionMaxLength = 2000;
