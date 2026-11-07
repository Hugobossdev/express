import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

void main() {
  test('L09 real Express inbox and consent withdrawal', () async {
    final api = HttpApiClient(baseUrl: Platform.environment['L09_API_URL']!)
      ..accessToken = Platform.environment['L09_CUSTOMER_ACCESS'];
    final auth = HttpAuthRepository(api),
        engagement = HttpEngagementRepository(api);
    expect((await auth.fetchNotificationPreferences())['promotions'], isTrue);
    final notifications = await engagement.fetchNotifications();
    expect(notifications, isNotEmpty);
    for (final n in notifications.where(
      (n) => n.type == 'PROMOTION_AVAILABLE',
    )) {
      expect(n.data['action'], 'OPEN_PROMOTION');
    }
    final saved = await auth.saveNotificationPreferences({
      'promotions': false,
    }, confirmMarketingConsent: true);
    expect(saved['promotions'], isFalse);
    expect(
      (await engagement.fetchNotifications()).where(
        (n) => n.type == 'PROMOTION_AVAILABLE',
      ),
      isEmpty,
    );
  }, skip: Platform.environment['L09_API_URL'] == null);
}
