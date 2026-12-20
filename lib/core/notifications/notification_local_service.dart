import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Canal Android par défaut : même valeur dans le manifeste et la charge FCM du backend.
const miadounouChannelId = 'miadounou_updates';

class NotificationLocalService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            miadounouChannelId,
            'Miadounou',
            description: 'Mises à jour de commande',
            importance: Importance.defaultImportance,
          ),
        );
  }

  Future<void> show(ParsedLocalNotification notification) => _plugin.show(
    notification.id.hashCode,
    notification.title,
    notification.body,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        miadounouChannelId,
        'Miadounou',
        channelDescription: 'Mises à jour de commande',
      ),
      iOS: DarwinNotificationDetails(),
    ),
  );
}

class ParsedLocalNotification {
  const ParsedLocalNotification({
    required this.id,
    required this.title,
    required this.body,
  });
  final String id;
  final String title;
  final String body;
}
