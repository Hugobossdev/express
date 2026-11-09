import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/state/session_controller.dart';

import 'fixtures/mock_repositories.dart';

void main() {
  test(
    'email toggle is offered only when the backend operates the channel',
    () async {
      final auth = MockAuthRepository();
      final session = SessionController(
        auth: auth,
        delivery: MockDeliveryRepository(),
      )..isAuthenticated = true;
      await session.loadNotificationPreferences();
      expect(session.preferencesReady, isTrue);
      expect(session.emailChannelAvailable, isFalse);
      expect(session.smsChannelAvailable, isFalse);

      auth.channels = const {
        'inApp': true,
        'push': true,
        'email': true,
        'sms': false,
      };
      await session.loadNotificationPreferences();
      expect(session.emailChannelAvailable, isTrue);
      expect(session.smsChannelAvailable, isFalse);
    },
  );

  test('email preference is persisted under the backend key', () async {
    final auth = MockAuthRepository()..channels = const {'email': true};
    final session = SessionController(
      auth: auth,
      delivery: MockDeliveryRepository(),
    )..isAuthenticated = true;
    await session.loadNotificationPreferences();
    await session.saveNotificationPreference('email', false);
    expect(session.notificationPreferences['email'], isFalse);
    expect((await auth.fetchNotificationPreferences())['email'], isFalse);
  });
}
