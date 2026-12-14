import 'dart:developer';
import 'dart:io' show Platform;
import 'dart:math' show Random;

import 'package:cargo_setu/firebase_options.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get_storage/get_storage.dart';
import 'package:get/get.dart' show Trans;

/// Multi-device FCM registration for the currently authenticated account —
/// the mobile counterpart of code-setu-app-ui's PushNotificationService.
///
/// Singleton (matches this project's ApiRequest convention), not a GetxService,
/// since it has no reactive state of its own. Every call is best-effort: a
/// missing Firebase project, denied permission, or a network error degrades
/// to a no-op/log line rather than ever crashing the app.
class PushService {
  static final PushService _instance = PushService._internal();
  factory PushService() => _instance;
  PushService._internal();

  static const String _deviceIdKey = 'PUSH_DEVICE_ID';

  final GetStorage _storage = GetStorage();

  FirebaseMessaging? _messaging;
  bool _initAttempted = false;
  bool _available = false;

  bool get _isConfigured => DefaultFirebaseOptions.currentPlatform.apiKey.isNotEmpty;

  Future<void> _ensureInitialized() async {
    if (_initAttempted) return;
    _initAttempted = true;

    if (!_isConfigured) {
      log('🔕 Firebase not configured (firebase_options.dart is blank) — push disabled.');
      return;
    }

    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      _messaging = FirebaseMessaging.instance;
      _available = true;

      // Foreground messages: the OS tray only shows a notification for a
      // backgrounded app, so a foregrounded app shows a toast instead — no
      // inbox screen is backed by this yet (NotificationsScreen is still a
      // placeholder).
      FirebaseMessaging.onMessage.listen((message) {
        final title = message.notification?.title ?? 'Notification';
        final body = message.notification?.body ?? '';
        AppSnackbar.info(body.isNotEmpty ? body : title, title: title);
      });

      // Firebase can rotate the token at any time; keep the backend in sync.
      _messaging!.onTokenRefresh.listen((token) => _sendTokenToBackend(token));

      log('🔔 Firebase Messaging initialized.');
    } catch (e) {
      log('⚠️ Firebase initialization failed, push disabled: $e');
      _available = false;
    }
  }

  /// Call from a deliberate user action (the notification bell), not on app
  /// launch — permission should be requested contextually.
  Future<void> requestPermissionAndRegister() async {
    await _ensureInitialized();
    if (!_available || _messaging == null) {
      AppSnackbar.info('Push notifications are not available on this build.'.tr);
      return;
    }
    try {
      final settings = await _messaging!.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (_isAuthorized(settings)) {
        await registerCurrentDevice();
      } else {
        AppSnackbar.info('Notification permission was not granted.'.tr);
      }
    } catch (e) {
      log('⚠️ Push permission request failed: $e');
    }
  }

  /// Call after login (and at app launch if already logged in). Silent: only
  /// re-registers if permission was already granted previously; never prompts.
  Future<void> registerCurrentDevice() async {
    await _ensureInitialized();
    if (!_available || _messaging == null) return;
    try {
      final settings = await _messaging!.getNotificationSettings();
      if (!_isAuthorized(settings)) return;

      final token = await _messaging!.getToken();
      if (token == null || token.isEmpty) return;
      await _sendTokenToBackend(token);
    } catch (e) {
      log('⚠️ Push device registration failed: $e');
    }
  }

  /// Logout hook: unregister this installation. Best-effort — errors are
  /// swallowed so a flaky network never blocks the user from logging out.
  Future<void> unregisterCurrentDevice() async {
    try {
      final deviceId = await _deviceId();
      await ApiRequest().delete(
        url: Urls.pushTokenCurrent,
        queryParams: {'deviceId': deviceId},
      );
    } catch (e) {
      log('⚠️ Push device unregister failed (ignored): $e');
    }
  }

  Future<void> _sendTokenToBackend(String token) async {
    try {
      await ApiRequest().post(
        url: Urls.pushTokens,
        data: {
          'deviceId': await _deviceId(),
          'fcmToken': token,
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
          'deviceName': Platform.isIOS ? 'iOS Device' : 'Android Device',
        },
      );
      log('🔔 Push token registered with backend.');
    } catch (e) {
      log('⚠️ Push token registration call failed: $e');
    }
  }

  bool _isAuthorized(NotificationSettings settings) {
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Stable per-installation id, generated once and kept in GetStorage —
  /// mirrors the web app's getDeviceId() in device-id.ts. Not security
  /// sensitive, just an installation identifier (upsert key for the backend).
  Future<String> _deviceId() async {
    String? id = _storage.read(_deviceIdKey);
    if (id == null || id.isEmpty) {
      final rand = Random.secure();
      id = 'mobile-${DateTime.now().millisecondsSinceEpoch}-${rand.nextInt(1 << 32)}';
      await _storage.write(_deviceIdKey, id);
    }
    return id;
  }
}
