/// One ulasan from `/api/v1/review-report/` (see review_report/serializers.py).
///
/// The reviewer is always the requester of a finished transaction and the
/// reviewee is the item owner; the server derives both from the transaction.
class Review {
  const Review({
    required this.id,
    required this.transactionId,
    required this.itemId,
    required this.itemName,
    required this.transactionType,
    required this.reviewer,
    required this.reviewee,
    required this.revieweeId,
    required this.isAuthor,
    required this.rating,
    required this.comment,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String transactionId;
  final String itemId;
  final String itemName;
  final String transactionType; // ADOPSI | JUAL
  final String reviewer;
  final String reviewee;
  final int? revieweeId;
  final bool isAuthor; // the signed-in user wrote this review
  final int rating; // 1..5
  final String comment;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isAdoption => transactionType == 'ADOPSI';
  bool get wasEdited => updatedAt.difference(createdAt).inSeconds > 1;

  factory Review.fromJson(Map<String, dynamic> json) {
    final created = DateTime.parse(json['created_at'] as String).toLocal();
    return Review(
      id: json['id'] as String,
      transactionId: json['transaction'] as String? ?? '',
      itemId: json['item_id'] as String? ?? '',
      itemName: json['item_name'] as String? ?? '',
      transactionType: json['transaction_type'] as String? ?? 'ADOPSI',
      reviewer: json['reviewer'] as String? ?? '',
      reviewee: json['reviewee'] as String? ?? '',
      revieweeId: (json['reviewee_id'] as num?)?.toInt(),
      isAuthor: json['is_author'] as bool? ?? false,
      rating: (json['rating'] as num).toInt(),
      comment: json['comment'] as String? ?? '',
      createdAt: created,
      updatedAt: json['updated_at'] == null
          ? created
          : DateTime.parse(json['updated_at'] as String).toLocal(),
    );
  }
}

/// Average rating and number of reviews a seller received.
class RatingSummary {
  const RatingSummary({required this.average, required this.count});

  final double? average; // null when there is no review yet
  final int count;

  bool get isEmpty => count == 0 || average == null;

  /// "4,5" (Indonesian decimal comma), or "-" when there is no review.
  String get averageLabel =>
      isEmpty ? '-' : average!.toStringAsFixed(1).replaceAll('.', ',');

  factory RatingSummary.fromJson(Map<String, dynamic> json) {
    return RatingSummary(
      average: (json['average'] as num?)?.toDouble(),
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The paginated envelope `{count, page, num_pages, results}`.
///
/// `GET users/<id>/reviews/` also sends `owner` and `summary`.
class ReviewPage {
  const ReviewPage({
    required this.count,
    required this.page,
    required this.numPages,
    required this.results,
    this.ownerUsername,
    this.summary,
  });

  final int count;
  final int page;
  final int numPages;
  final List<Review> results;
  final String? ownerUsername;
  final RatingSummary? summary;

  bool get hasMore => page < numPages;

  factory ReviewPage.fromJson(Map<String, dynamic> json) {
    final owner = json['owner'];
    final summary = json['summary'];
    return ReviewPage(
      count: (json['count'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      numPages: (json['num_pages'] as num?)?.toInt() ?? 1,
      results: (json['results'] as List<dynamic>)
          .map((row) => Review.fromJson(row as Map<String, dynamic>))
          .toList(),
      ownerUsername: owner is Map<String, dynamic>
          ? owner['username'] as String?
          : null,
      summary: summary is Map<String, dynamic>
          ? RatingSummary.fromJson(summary)
          : null,
    );
  }
}

/// Labels for the review filters, same choices as the website.
const reviewTransactionTypes = {
  '': 'Semua jenis',
  'ADOPSI': 'Adopsi',
  'JUAL': 'Pembelian',
};

/// Limits from review_report.serializers.ReviewInputSerializer.
const reviewCommentMinLength = 10;
const reviewCommentMaxLength = 1000;
