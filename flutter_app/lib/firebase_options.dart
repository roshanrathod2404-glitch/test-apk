import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase & Cloud Firestore configuration for SmartFit Wellness.
///
/// Project ID: `smartfit-1`
/// Firestore Database ID: `(default)`
///
/// Android app (`com.smartfit.wellness`) is registered and configured below
/// from `google-services.json`.
///
/// STILL TO DO:
/// - iOS: register an iOS app (`com.smartfit.wellness`) in Firebase Console and
///   replace `PASTE_IOS_APP_ID_HERE` with its App ID.
/// - Web: only needed if you run the app in a browser. Register a Web app and
///   replace `PASTE_WEB_APP_ID_HERE`.
/// - Google Sign-In: enable the Google provider, add the SHA-1 fingerprint to
///   the Android app, re-download `google-services.json`, then paste the
///   `client_type: 3` OAuth client ID into `kGoogleOAuthClientId`.
const String kFirebaseProjectId = String.fromEnvironment(
  'FIREBASE_PROJECT_ID',
  defaultValue: 'smartfit-1',
);

/// `(default)` is the standard Firestore database of the project.
const String kFirestoreDatabaseId = String.fromEnvironment(
  'FIREBASE_DATABASE_ID',
  defaultValue: '(default)',
);

const String kFirebaseApiKey = 'AIzaSyB5m3meSvWIGYH5Sfy8g3Sou4pteR3NeqU';
const String kFirebaseMessagingSenderId = '970532333307';
const String kFirebaseAuthDomain = 'smartfit-1.firebaseapp.com';
const String kFirebaseStorageBucket = 'smartfit-1.firebasestorage.app';

/// Empty until Google Sign-In is configured (see STILL TO DO above).
const String kGoogleOAuthClientId = '';

const String kIosBundleId = 'com.smartfit.wellness';

class DefaultFirebaseOptions {
  DefaultFirebaseOptions._();

  static const String projectId = kFirebaseProjectId;
  static const String databaseId = kFirestoreDatabaseId;
  static const String oAuthClientId = kGoogleOAuthClientId;

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return web;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for Linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: String.fromEnvironment(
      'FIREBASE_WEB_API_KEY',
      defaultValue: kFirebaseApiKey,
    ),
    appId: String.fromEnvironment(
      'FIREBASE_WEB_APP_ID',
      defaultValue: '1:970532333307:web:PASTE_WEB_APP_ID_HERE',
    ),
    messagingSenderId: String.fromEnvironment(
      'FIREBASE_MESSAGING_SENDER_ID',
      defaultValue: kFirebaseMessagingSenderId,
    ),
    projectId: kFirebaseProjectId,
    authDomain: String.fromEnvironment(
      'FIREBASE_AUTH_DOMAIN',
      defaultValue: kFirebaseAuthDomain,
    ),
    storageBucket: String.fromEnvironment(
      'FIREBASE_STORAGE_BUCKET',
      defaultValue: kFirebaseStorageBucket,
    ),
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: String.fromEnvironment(
      'FIREBASE_ANDROID_API_KEY',
      defaultValue: kFirebaseApiKey,
    ),
    appId: String.fromEnvironment(
      'FIREBASE_ANDROID_APP_ID',
      defaultValue: '1:970532333307:android:95996992c425257f9d325e',
    ),
    messagingSenderId: String.fromEnvironment(
      'FIREBASE_MESSAGING_SENDER_ID',
      defaultValue: kFirebaseMessagingSenderId,
    ),
    projectId: kFirebaseProjectId,
    storageBucket: String.fromEnvironment(
      'FIREBASE_STORAGE_BUCKET',
      defaultValue: kFirebaseStorageBucket,
    ),
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: String.fromEnvironment(
      'FIREBASE_IOS_API_KEY',
      defaultValue: kFirebaseApiKey,
    ),
    appId: String.fromEnvironment(
      'FIREBASE_IOS_APP_ID',
      defaultValue: '1:970532333307:ios:PASTE_IOS_APP_ID_HERE',
    ),
    messagingSenderId: String.fromEnvironment(
      'FIREBASE_MESSAGING_SENDER_ID',
      defaultValue: kFirebaseMessagingSenderId,
    ),
    projectId: kFirebaseProjectId,
    storageBucket: String.fromEnvironment(
      'FIREBASE_STORAGE_BUCKET',
      defaultValue: kFirebaseStorageBucket,
    ),
    iosClientId: String.fromEnvironment(
      'FIREBASE_IOS_CLIENT_ID',
      defaultValue: kGoogleOAuthClientId,
    ),
    iosBundleId: String.fromEnvironment(
      'FIREBASE_IOS_BUNDLE_ID',
      defaultValue: kIosBundleId,
    ),
  );

  static const FirebaseOptions macos = ios;
}
