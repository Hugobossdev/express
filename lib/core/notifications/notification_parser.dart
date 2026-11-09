import 'package:firebase_messaging/firebase_messaging.dart';

import 'notification_constants.dart';
import 'notification_models.dart';

class NotificationParser {
  const NotificationParser();

  ParsedNotification? parse(RemoteMessage message) {
    final data = <String, String>{
      for (final entry in message.data.entries) entry.key: '${entry.value}',
    };
    final action = data['action'] ?? _actionForEvent(data['event']);
    final event = data['event'] ?? 'SYSTEM_MESSAGE';
    final orderId = _uuidOrNull(data['orderId'] ?? data['entityId']);
    return ParsedNotification(
      title: message.notification?.title ?? data['title'] ?? 'Miadounou',
      body:
          message.notification?.body ??
          data['body'] ??
          'Une mise à jour est disponible.',
      event: event,
      action: action,
      data: Map.unmodifiable(data),
      orderId: orderId,
      notificationId: data['notificationId'],
    );
  }

  String _actionForEvent(String? event) => switch (event) {
    'ORDER_READY' ||
    'DRIVER_ASSIGNED' ||
    'DELIVERY_ASSIGNED' ||
    'DELIVERY_PICKED_UP' ||
    'DELIVERY_NEARBY' ||
    'ORDER_PICKED_UP' ||
    'ORDER_ON_THE_WAY' ||
    'DRIVER_NEARBY' => NotificationConstants.trackOrder,
    'ORDER_DELIVERED' ||
    'DELIVERY_DELIVERED' => NotificationConstants.rateOrder,
    'PAYMENT_FAILED' => NotificationConstants.openPayment,
    'SUPPORT_MESSAGE_RECEIVED' => NotificationConstants.openSupport,
    'PROMOTION_AVAILABLE' ||
    'COUPON_AVAILABLE' => NotificationConstants.openPromotion,
    'LOYALTY_REWARD_AVAILABLE' => NotificationConstants.openReward,
    _ => NotificationConstants.openOrder,
  };

  String? _uuidOrNull(String? value) {
    if (value == null ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
        ).hasMatch(value)) {
      return null;
    }
    return value;
  }
}
