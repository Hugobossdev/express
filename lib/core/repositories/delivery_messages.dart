import 'http_api_client.dart';

/// Delivery statuses during which the customer and the assigned courier can
/// write to each other. The server decides; this only hides a dead entry.
const deliveryMessagingStatuses = {
  'ASSIGNED',
  'TO_PICKUP',
  'AT_PICKUP',
  'PICKED_UP',
  'TO_DROPOFF',
  'ARRIVED',
};

class DeliveryChatMessage {
  const DeliveryChatMessage({
    required this.id,
    required this.fromMe,
    required this.body,
    required this.createdAt,
  });
  final String id;
  final bool fromMe;
  final String body;
  final DateTime createdAt;

  static DeliveryChatMessage? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'], body = json['body'], fromMe = json['fromMe'];
    final createdAt = DateTime.tryParse('${json['createdAt']}');
    if (id is! String || body is! String || fromMe is! bool) return null;
    if (createdAt == null) return null;
    return DeliveryChatMessage(
      id: id,
      fromMe: fromMe,
      body: body,
      createdAt: createdAt,
    );
  }
}

class DeliveryChat {
  const DeliveryChat({required this.open, required this.messages});
  final bool open;
  final List<DeliveryChatMessage> messages;
}

/// Customer side of `GET|POST /orders/:id/messages`.
class DeliveryMessagesApi {
  DeliveryMessagesApi(this.api);
  final HttpApiClient api;

  Future<DeliveryChat> fetch(String orderId) async {
    final payload = await api.get(
      '/orders/$orderId/messages',
      authenticated: true,
    );
    if (payload is! Map<String, dynamic> || payload['open'] is! bool) {
      throw const ApiException('Messages invalides dans la réponse serveur.');
    }
    final raw = payload['messages'];
    return DeliveryChat(
      open: payload['open'] as bool,
      messages: [
        if (raw is List)
          for (final item in raw) ?DeliveryChatMessage.fromJson(item),
      ],
    );
  }

  /// [key] stays the same when the same text is retried, so a lost answer
  /// never posts the message twice.
  Future<DeliveryChatMessage> send(
    String orderId,
    String body,
    String key,
  ) async {
    final payload = await api.post(
      '/orders/$orderId/messages',
      body: {'body': body},
      authenticated: true,
      idempotencyKey: key,
    );
    final message = DeliveryChatMessage.fromJson(payload);
    if (message == null) {
      throw const ApiException('Message invalide dans la réponse serveur.');
    }
    return message;
  }
}
