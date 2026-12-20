import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../nav.dart';
import '../state/engagement_controller.dart';
import '../state/order_controller.dart';
import '../state/session_controller.dart';
import 'notification_models.dart';
import 'notification_parser.dart';
import 'notification_router.dart';
import 'notification_service.dart';

/// Connects foreground delivery and notification clicks to the authenticated UI.
class NotificationListener extends StatefulWidget {
  const NotificationListener({
    super.key,
    required this.service,
    required this.child,
  });
  final NotificationService service;
  final Widget child;
  @override
  State<NotificationListener> createState() => _NotificationListenerState();
}

class _NotificationListenerState extends State<NotificationListener> {
  StreamSubscription<ParsedNotification>? _subscription;
  SessionController? _session;
  bool _wasAuthenticated = false;
  final Set<String> _seen = {};

  @override
  void initState() {
    super.initState();
    widget.service.onOpen = _opened;
    _subscription = widget.service.events.listen(_foreground);
    AppRouter.router.routerDelegate.addListener(_routeChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A new browser tab opened by the service worker carries only allowlisted data.
      final raw = AppRouter
          .router
          .routeInformationProvider
          .value
          .uri
          .queryParameters['push'];
      if (raw != null && raw.length <= 3000) {
        try {
          final data = jsonDecode(raw);
          if (data is Map<String, dynamic>) {
            final notification = const NotificationParser().parse(
              RemoteMessage(data: data),
            );
            if (notification != null) _opened(notification);
          }
        } catch (_) {
          /* Malformed external payloads do not affect startup. */
        }
      }
      widget.service.attachRouter(AppRouter.router);
      // A click kept before the sign-in that rebuilt this listener.
      _flush();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.read<SessionController>();
    if (identical(session, _session)) return;
    _session?.removeListener(_routeChanged);
    _session = session;
    _wasAuthenticated = session.isAuthenticated;
    session.addListener(_routeChanged);
  }

  void _foreground(ParsedNotification notification) {
    if (!mounted || _session?.isAuthenticated != true) return;
    final id = notification.notificationId;
    if (id != null && !_seen.add(id)) return;
    if (_seen.length > 100) _seen.remove(_seen.first);
    unawaited(context.read<EngagementController>().loadNotifications());
    // A push is a hint, never the status: re-read the order from the server so
    // every screen (list, banner, tracking) shows the real state.
    final orderId = notification.orderId;
    if (orderId != null) {
      unawaited(
        context
                .read<OrderController?>()
                ?.refreshOrder(orderId)
                .catchError((Object _) {}) ??
            Future<void>.value(),
      );
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${notification.title}\n${notification.body}'),
        action: SnackBarAction(
          label: 'Voir',
          onPressed: () => _opened(notification),
        ),
      ),
    );
  }

  void _opened(ParsedNotification notification) {
    if (!mounted) return;
    widget.service.pendingOpen = notification;
    if (_session?.isAuthenticated != true) {
      AppRouter.router.go(AppRoutes.login);
      return;
    }
    _flush();
  }

  void _routeChanged() {
    // A click kept for a profile or OTP step belongs to the account that is
    // leaving: it must not open for the next one.
    final authenticated = _session?.isAuthenticated == true;
    if (_wasAuthenticated && !authenticated) {
      widget.service.pendingOpen = null;
    }
    _wasAuthenticated = authenticated;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _flush();
    });
  }

  void _flush() {
    final notification = widget.service.pendingOpen;
    if (notification == null ||
        _session?.isAuthenticated != true ||
        _session!.needsProfile) {
      return;
    }
    final path = AppRouter.router.routeInformationProvider.value.uri.path;
    // OTP/profile screens finish their own navigation before consuming the click.
    if ([
      AppRoutes.login,
      AppRoutes.otp,
      AppRoutes.signup,
      AppRoutes.splash,
    ].contains(path)) {
      return;
    }
    widget.service.pendingOpen = null;
    final engagement = context.read<EngagementController>();
    final id = notification.notificationId;
    if (id != null) {
      unawaited(engagement.markNotificationRead(id).catchError((Object _) {}));
    }
    NotificationRouter(AppRouter.router).open(notification);
  }

  @override
  void dispose() {
    _session?.removeListener(_routeChanged);
    AppRouter.router.routerDelegate.removeListener(_routeChanged);
    // At a session boundary the next listener is created before this one is
    // disposed: only clear the handler if it is still ours.
    if (widget.service.onOpen == _opened) widget.service.onOpen = null;
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
