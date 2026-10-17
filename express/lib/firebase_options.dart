import 'package:firebase_core/firebase_core.dart';

/// Public Firebase Web configuration for the Miadounou staging app.
///
/// These values identify the Firebase Web app and are safe to ship in the
/// browser. Firebase Admin credentials must never be placed in this file.
abstract final class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAEDY-4r2E25aDZfDnrrngIqsiMlmq9CQc',
    appId: '1:174145196536:web:6224cb980789cbd286460d',
    messagingSenderId: '174145196536',
    projectId: 'miadounou-staging',
    authDomain: 'miadounou-staging.firebaseapp.com',
    storageBucket: 'miadounou-staging.firebasestorage.app',
  );
}
