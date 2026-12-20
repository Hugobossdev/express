import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/notifications/notification_local_service.dart';

void main() {
  test('le manifeste Android déclare le canal par défaut utilisé par le backend', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      manifest,
      contains(
        'android:name="com.google.firebase.messaging.default_notification_channel_id"',
      ),
    );
    expect(manifest, contains('android:value="$miadounouChannelId"'));
    // Le backend envoie ce même identifiant (firebase-push.provider.ts).
    expect(miadounouChannelId, 'miadounou_updates');
  });
}
