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
import 'notification_web_clicks.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kIsWeb && !DefaultFirebaseOptions.webConfigured) return;
  try {
    await Firebase.initializeApp(
      options: kIsWeb ? DefaultFirebaseOptions.web : null,
    );
  } catch (error) {
    debugPrint('Firebase background initialization failed: $error');
  }
}

class NotificationService {
  NotificationService({this._parser = const NotificationParser()});

  final NotificationParser _parser;
  final StreamController<ParsedNotification> _events =
      StreamController.broadcast();
  NotificationLocalService? _local;
  NotificationRouter? _router;
  ParsedNotification? _pending;
  final List<StreamSubscription<RemoteMessage>> _subscriptions = [];
  StreamSubscription<Map<String, dynamic>>? _webClicks;
  bool _initialized = false;
  bool _firebaseAvailable = false;

  Stream<ParsedNotification> get events => _events.stream;
  bool get firebaseAvailable => _firebaseAvailable;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _webClicks = webNotificationClicks().listen(
      (data) => _onOpened(RemoteMessage(data: data)),
    );

    if (kIsWeb && !DefaultFirebaseOptions.webConfigured) {
      debugPrint('Firebase Web non configuré dans l’environnement.');
      return;
    }

    try {
      await Firebase.initializeApp(
        options: kIsWeb ? DefaultFirebaseOptions.web : null,
      );
      _firebaseAvailable = true;
      _local = NotificationLocalService();
      if (!kIsWeb) {
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
        await _local!.initialize();
      }
      _subscriptions.add(FirebaseMessaging.onMessage.listen(_onForeground));
      _subscriptions.add(
        FirebaseMessaging.onMessageOpenedApp.listen(_onOpened),
      );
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

  void Function(ParsedNotification)? onOpen;

  /// Click waiting for a sign-in or profile step. Kept here because the
  /// listener is rebuilt at every session boundary.
  ParsedNotification? pendingOpen;

  void open(ParsedNotification notification) => _open(notification);

  void _open(ParsedNotification notification) {
    if (onOpen != null) {
      onOpen!(notification);
      return;
    }
    final router = _router;
    if (router == null) {
      _pending = notification;
      return;
    }
    router.open(notification);
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _webClicks?.cancel();
    await _events.close();
  }
}
