// Firebase project: cargo-setu-32b83 (console.firebase.google.com).
// Android values filled in 2026-10-20 from the console's google-services.json
// for package com.example.cargo_setu, entered by hand here rather than via
// `flutterfire configure` since this setup doesn't use the Gradle plugin /
// google-services.json file at build time. These are public app identifiers,
// not secrets — safe to commit, same as the Angular app's FIREBASE_* keys in
// code-setu-app-ui/src/assets/env.js.
//
// PushService checks `currentPlatform.apiKey.isEmpty` before ever calling
// Firebase.initializeApp, so the still-blank ios/web blocks below disable
// push cleanly on those platforms instead of crashing.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      // This project has no web target; return a blank (disabled) config
      // rather than throwing, so a stray web build doesn't crash.
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for this platform.',
        );
    }
  }

  // ── Android app registered in the Firebase console for applicationId
  //    com.example.cargo_setu (android/app/build.gradle.kts) — update the
  //    applicationId there first (and re-register in Firebase) if this app
  //    ships under a different id.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAQTHGmZuFZjYit_YTdns-AsQvbHCMJVHk',
    appId: '1:342597079143:android:2f05339779b4351f09c4c2',
    messagingSenderId: '342597079143',
    projectId: 'cargo-setu-32b83',
    storageBucket: 'cargo-setu-32b83.firebasestorage.app',
  );

  // iOS has not been scaffolded for this project yet (no ios/ directory).
  // Run `flutter create --platforms=ios .` and `flutterfire configure`
  // when iOS support is added.
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: '',
    appId: '',
    messagingSenderId: '',
    projectId: '',
    iosBundleId: '',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: '',
    appId: '',
    messagingSenderId: '',
    projectId: '',
  );
}
