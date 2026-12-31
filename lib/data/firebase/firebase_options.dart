import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Public connection details of the "MeenFlow Web" app. These are not secrets:
/// access is controlled by firestore.rules.
FirebaseOptions meenflowFirebaseOptions({required bool useEmulators}) {
  if (!kIsWeb) {
    throw UnsupportedError(
        'Register the Android app in Firebase before building for Android.');
  }
  return FirebaseOptions(
    apiKey: 'AIzaSyAnHsfsw-ywNLJFT5S9BtbOosEC7HLYGC0',
    authDomain: 'meenflow-8a39f.firebaseapp.com',
    // A demo- project can never reach the real one.
    projectId: useEmulators ? 'demo-meenflow' : 'meenflow-8a39f',
    storageBucket: 'meenflow-8a39f.firebasestorage.app',
    messagingSenderId: '794670788226',
    appId: '1:794670788226:web:d3717fc99f7664e5d64e9b',
  );
}
