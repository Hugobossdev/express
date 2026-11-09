import '../models/cart_models.dart';
import 'http_api_client.dart';

class CustomerReview {
  CustomerReview.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      rating = j['rating'] as int,
      comment = j['comment'] as String,
      orderId = j['orderId'] as String?,
      status = j['status'] as String?,
      createdAt = DateTime.parse(j['createdAt'] as String);
  final String id, comment;
  final String? orderId, status;
  final int rating;
  final DateTime createdAt;
  String get statusLabel => switch (status) {
    'PENDING' => 'En attente de modération',
    'PUBLISHED' => 'Publié',
    'REJECTED' => 'Non publié',
    'HIDDEN' => 'Masqué',
    _ => 'Client vérifié',
  };
}

class ReviewsRepository {
  ReviewsRepository(this.api);
  final HttpApiClient api;
  Future<OrderPageResult<CustomerReview>> page({
    bool mine = false,
    String? cursor,
  }) async {
    final data = await api.get(
      '${mine ? '/me/reviews' : '/reviews'}?limit=20${cursor == null ? '' : '&cursor=$cursor'}',
      authenticated: mine,
    ) as Map<String, dynamic>;
    return OrderPageResult(
      (data['items'] as List)
          .map((e) => CustomerReview.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<CustomerReview> submit(
    String orderId,
    int rating,
    String comment,
    String key,
  ) async => CustomerReview.fromJson(
    Map<String, dynamic>.from(
      await api.post(
        '/orders/$orderId/review',
        authenticated: true,
        idempotencyKey: key,
        body: {'rating': rating, 'comment': comment},
      ),
    ),
  );
}
