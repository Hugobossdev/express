import 'package:firebase_core/firebase_core.dart';

/// Public Firebase configuration supplied by the frontend environment.
abstract final class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: String.fromEnvironment('FIREBASE_WEB_API_KEY'),
    appId: String.fromEnvironment('FIREBASE_WEB_APP_ID'),
    messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
    projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
    authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
    storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
  );

  static bool get webConfigured =>
      web.apiKey.isNotEmpty &&
      web.appId.isNotEmpty &&
      web.messagingSenderId.isNotEmpty &&
      web.projectId.isNotEmpty;
}
