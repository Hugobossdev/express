import 'package:firebase_messaging/firebase_messaging.dart';

class NotificationPermissionService {
  const NotificationPermissionService();

  Future<AuthorizationStatus> requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    return settings.authorizationStatus;
  }

  Future<AuthorizationStatus> status() async =>
      (await FirebaseMessaging.instance.getNotificationSettings())
          .authorizationStatus;
}
