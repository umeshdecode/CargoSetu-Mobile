# cargo_setu

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Push Notifications (FCM) — setup required

Push is wired into the app (`lib/services/push_service.dart`) but ships disabled
until a real Firebase project exists — `lib/firebase_options.dart` currently has
blank placeholder values on purpose, so the app runs fine without one.

To turn push on:
1. Create a Firebase project (or reuse the one set up for `code-setu-app-ui`'s
   web push — same backend, same `push_notifications` feature).
2. Register this app's Android package — `com.example.cargo_setu`
   (`android/app/build.gradle.kts`'s `applicationId`; change that first if this
   app ships under a different id, and update it in Firebase to match).
3. Run `flutterfire configure` to regenerate `lib/firebase_options.dart` with
   real values, or fill them in by hand from the Firebase console
   (Project settings → Your apps).
4. `flutter pub get` (this adds `firebase_core`/`firebase_messaging`, already
   declared in `pubspec.yaml`).

No `google-services.json` or Gradle plugin is needed — `firebase_options.dart`
supplies the config programmatically.

iOS has not been scaffolded for this project (`flutter create --platforms=ios .`
hasn't been run). Push is Android-only until then.
