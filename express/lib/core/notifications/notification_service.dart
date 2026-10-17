import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../firebase_options.dart';
import 'notification_local_service.dart';
import 'notification_models.dart';
import 'notification_parser.dart';
import 'notification_router.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: kIsWeb ? DefaultFirebaseOptions.web : null,
    );
  } catch (error) {
    debugPrint('Firebase background initialization failed: $error');
  }
}

class NotificationService {
  NotificationService({NotificationParser parser = const NotificationParser()})
      : _parser = parser;

  final NotificationParser _parser;
  final StreamController<ParsedNotification> _events =
      StreamController.broadcast();
  NotificationLocalService? _local;
  NotificationRouter? _router;
  ParsedNotification? _pending;
  bool _initialized = false;
  bool _firebaseAvailable = false;

  Stream<ParsedNotification> get events => _events.stream;
  bool get firebaseAvailable => _firebaseAvailable;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await Firebase.initializeApp(
        options: kIsWeb ? DefaultFirebaseOptions.web : null,
      );
      _firebaseAvailable = true;
      _local = NotificationLocalService();
      if (!kIsWeb) {
        FirebaseMessaging.onBackgroundMessage(
            firebaseMessagingBackgroundHandler);
        await _local!.initialize();
      }
      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _pending = _parser.parse(initial);
    } catch (error) {
      _firebaseAvailable = false;
      debugPrint('Firebase Messaging unavailable: $error');
    }
  }

  void attachRouter(GoRouter router) {
    _router = NotificationRouter(router);
    final pending = _pending;
    _pending = null;
    if (pending != null) _open(pending);
  }

  void _onForeground(RemoteMessage message) {
    final parsed = _parser.parse(message);
    if (parsed == null) return;
    // Foreground messages are exposed to the UI stream; no duplicate system notification is shown.
    _events.add(parsed);
  }

  void _onOpened(RemoteMessage message) {
    final parsed = _parser.parse(message);
    if (parsed != null) _open(parsed);
  }

  void _open(ParsedNotification notification) {
    final router = _router;
    if (router == null) {
      _pending = notification;
      return;
    }
    router.open(notification);
  }

  Future<void> dispose() async {
    await _events.close();
  }
}
