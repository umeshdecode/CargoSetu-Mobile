import 'dart:async';
import 'dart:developer';

import 'package:cargo_setu/auth/model/login_response.dart';
import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// "Continue with Google" for login and signup.
///
/// The Google **Web** OAuth client ID is passed at build time:
/// `flutter build apk --dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com`.
/// The backend checks the ID token against the same client ID (GOOGLE_CLIENT_IDS).
class GoogleAuth {
  static const String serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// Backend `nextStep` values.
  static const String addMobile = 'ADD_MOBILE';

  static Future<void>? _init;

  static Future<void> _ensureInitialized() {
    return _init ??= GoogleSignIn.instance.initialize(serverClientId: serverClientId);
  }

  /// Opens Google's account picker and returns an ID token, or null when the
  /// user closed it. Throws a message for anything else.
  static Future<String?> pickAccountIdToken() async {
    if (serverClientId.isEmpty) {
      throw 'Google sign-in is not set up in this app build.'.tr;
    }
    await _ensureInitialized();
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw 'Google sign-in is not supported on this device.'.tr;
    }
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) throw 'Google did not return a sign-in token.'.tr;
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      log('Google sign-in failed: ${e.code} ${e.description}');
      throw 'Google sign-in failed. Please try again.'.tr;
    }
  }

  /// Full flow: pick account, log in or sign up on the backend, save the
  /// session and open the next screen. [busy] drives the button spinner.
  static Future<void> continueWithGoogle(RxBool busy) async {
    if (busy.value) return;
    busy.value = true;
    try {
      final idToken = await pickAccountIdToken();
      if (idToken == null) return; // closed the picker
      final res = await ApiRequest().post(url: Urls.googleAuth, data: {'idToken': idToken});
      final data = res.data;
      if (data is! Map || (data['accessToken'] ?? '').toString().isEmpty) {
        AppSnackbar.error(
            data is Map ? (data['responseMessage'] ?? 'Google sign-in failed'.tr).toString() : 'Google sign-in failed');
        return;
      }
      final map = Map<String, dynamic>.from(data);
      final session = Get.find<SessionService>();
      session.saveSession(LoginResponse.fromJson(map).toJson());
      await openNextScreen(map['nextStep']?.toString());
    } on DioException catch (e) {
      AppSnackbar.error(ApiRequest.formatErrorMessage(e, defaultMessage: 'Google sign-in failed'.tr));
    } catch (e) {
      AppSnackbar.error(e.toString());
    } finally {
      busy.value = false;
    }
  }

  /// ADD_MOBILE → verify a mobile first; otherwise the usual dashboard/company flow.
  static Future<void> openNextScreen(String? nextStep) async {
    if (nextStep == addMobile) {
      Get.offAllNamed(AppRoutes.addMobile);
      return;
    }
    final session = Get.find<SessionService>();
    if (session.isDriver) {
      Get.offAllNamed(AppRoutes.driverHome);
      return;
    }
    final companyCtrl = Get.put(CompanyController());
    await companyCtrl.fetchCurrentCompany();
    Get.offAllNamed(AppRoutes.dashboard);
  }

  /// Forget the chosen Google account on logout so another can be picked.
  static Future<void> signOut() async {
    if (_init == null) return;
    try {
      await _init;
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      log('Google sign-out failed (ignored): $e');
    }
  }
}
