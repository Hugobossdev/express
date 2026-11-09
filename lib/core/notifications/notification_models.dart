import 'package:flutter/foundation.dart';

@immutable
class ParsedNotification {
  const ParsedNotification({
    required this.title,
    required this.body,
    required this.event,
    required this.action,
    required this.data,
    this.orderId,
    this.notificationId,
  });

  final String title;
  final String body;
  final String event;
  final String action;
  final Map<String, String> data;
  final String? orderId;
  final String? notificationId;
}
