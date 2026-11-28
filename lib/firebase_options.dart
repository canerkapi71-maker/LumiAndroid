// Generated for the APM Züccaciye Android app from google-services.json.
// This app is configured for Android builds through GitHub Actions.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    throw UnsupportedError(
      'DefaultFirebaseOptions are not configured for this platform.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC3A6IoyJGWkZvb8xACbhl3vGSfigwYUFM',
    appId: '1:1030195541595:android:00d808a06279122069317e',
    messagingSenderId: '1030195541595',
    projectId: 'apm-zuccaciye',
    storageBucket: 'apm-zuccaciye.firebasestorage.app',
  );
}
