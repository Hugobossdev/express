import '../models/cart_models.dart';
import 'http_api_client.dart';

class CustomerReview {
  CustomerReview.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      rating = j['rating'] as int,
      comment = j['comment'] as String,
      orderId = j['orderId'] as String?,
      productName = j['productName'] as String?,
      status = j['status'] as String?,
      createdAt = DateTime.parse(j['createdAt'] as String);
  final String id, comment;
  final String? orderId, productName, status;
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
    String? productId,
    String? cursor,
  }) async {
    final data = await api.get(
      '${mine ? '/me/reviews' : '/reviews'}?limit=20${productId == null ? '' : '&productId=$productId'}${cursor == null ? '' : '&cursor=$cursor'}',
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
  ) => _send('/orders/$orderId/review', rating, comment, key);

  Future<CustomerReview> submitDish(
    String orderId,
    String lineId,
    int rating,
    String comment,
    String key,
  ) => _send(
    '/orders/$orderId/items/${Uri.encodeComponent(lineId)}/review',
    rating,
    comment,
    key,
  );

  Future<CustomerReview> _send(
    String path,
    int rating,
    String comment,
    String key,
  ) async => CustomerReview.fromJson(
    Map<String, dynamic>.from(
      await api.post(
        path,
        authenticated: true,
        idempotencyKey: key,
        body: {'rating': rating, 'comment': comment},
      ),
    ),
  );
}
