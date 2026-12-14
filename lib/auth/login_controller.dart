import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'package:cargo_setu/network/api_request.dart';
import 'login_provider.dart';
import 'model/login_request.dart';
import 'model/login_response.dart';

class LoginController extends GetxController {
  final LoginProvider _provider = LoginProvider();
  final GetStorage storage = GetStorage();

  /// EMAIL / PASSWORD
  final userNameController = TextEditingController();
  final passwordController = TextEditingController();

  final RxBool isEmailLoginEnabled = false.obs;

  @override
  void onInit() {
    super.onInit();
    userNameController.addListener(_validateEmailLogin);
    passwordController.addListener(_validateEmailLogin);
    // Country codes come from the COUNTRY_DIAL_CODE table.
    OptionController.to.loadDialCodes().then((_) => countryCode.value = defaultDialCode());
  }

  void _validateEmailLogin() {
    isEmailLoginEnabled.value = userNameController.text.trim().isNotEmpty &&
        passwordController.text.isNotEmpty;
  }

  /// MOBILE / OTP
  final mobileNumberController = TextEditingController();
  final otpController = TextEditingController();

  /// COUNTRY CODE
  RxString countryCode = fallbackDialCode.obs;

  /// UI STATES
  final isLoading = false.obs;
  final otpSent = false.obs;

  /// Seconds until RESEND OTP is allowed (backend: resendAfterSeconds).
  final resendIn = 0.obs;

  /// "OTP sent to ******3210." from the backend.
  final otpSentTo = ''.obs;
  Timer? _resendTimer;
  final isCLicked = false.obs;
  final isPasswordVisible = false.obs;
  final isGoogleLoading = false.obs;

  void togglePasswordVisibility() {
    isPasswordVisible.value = !isPasswordVisible.value;
  }

  ////////////////////////
  /// COUNTRY PICKER
  ////////////////////////
  void showCountryCodeDialog(BuildContext context) {
    showDialCodePicker(context, onSelect: (code) {
      countryCode.value = code;
      update(); // needed if GetBuilder is used
    });
  }

  ////////////////////////
  /// LOGIN (EMAIL)
  ////////////////////////
  Future<void> login() async {
    if (userNameController.text.isEmpty || passwordController.text.isEmpty) {
      AppSnackbar.warning("Username & Password required".tr);
      return;
    }

    isLoading.value = true;

    final request = LoginRequest(
      email: userNameController.text.trim(),
      password: passwordController.text.trim(),
    );

    try {
      debugPrint("LOGIN REQUEST => ${jsonEncode(request.toJson())}");

      final response = await _provider.login(request);
      final dataMap = _extractLoginPayload(
        response.data,
        fallbackMessage: "Invalid email or password".tr,
      );
      if (dataMap == null) {
        return;
      }

      final loginRes = LoginResponse.fromJson(dataMap);

      /// SAVE FULL SESSION (token + roles + permissions)
      await _saveSessionAndCheckCompany(loginRes);
    } on DioException catch (e) {
      log('❌ Login failed: ${e.type} ${e.message} baseUrl=${Urls.baseUrl} response=${e.response?.data}');
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Login Failed, Try after Some time".tr);
      AppSnackbar.error(msg);
    } catch (e) {
      log('❌ Login failed (non-Dio): $e');
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Login Failed, Try after Some time".tr);
      AppSnackbar.error(msg);
    } finally {
      isLoading.value = false;
    }
  }

  Map<String, dynamic>? _extractLoginPayload(
    dynamic rawData, {
    required String fallbackMessage,
  }) {
    dynamic data = rawData;
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{')) {
        try {
          data = jsonDecode(trimmed);
        } catch (_) {
          AppSnackbar.error(trimmed.isNotEmpty ? trimmed : fallbackMessage);
          return null;
        }
      } else {
        AppSnackbar.error(trimmed.isNotEmpty ? trimmed : fallbackMessage);
        return null;
      }
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final token = (map['accessToken'] ?? '').toString().trim();
      if (token.isNotEmpty) {
        return map;
      }
      final errMsg = (map['responseMessage'] ??
              map['responseMessege'] ??
              map['message'] ??
              map['error'] ??
              fallbackMessage)
          .toString()
          .trim();
      AppSnackbar.error(errMsg.isNotEmpty ? errMsg : fallbackMessage);
      return null;
    }

    AppSnackbar.error(fallbackMessage);
    return null;
  }

  ////////////////////////
  /// OTP (MOBILE)
  ////////////////////////
  Future<void> sendOtp() async {
    final number = mobileNumberController.text.trim();
    if (number.isEmpty) {
      AppSnackbar.warning("Mobile number required".tr);
      return;
    }
    final digits = dialCodeDigits(countryCode.value);
    if (digits != null && number.length != digits) {
      AppSnackbar.warning("Mobile number must be @digits digits for @value".trParams({'digits': "$digits", 'value': "${countryCode.value}"}));
      return;
    }
    if (resendIn.value > 0) return;

    isLoading.value = true;
    try {
      final response = await _provider.sendOtp(countryCode.value, number);
      final data = response.data is Map ? response.data as Map : const {};
      otpSent.value = true;
      otpController.clear();
      otpSentTo.value = (data['message'] ?? 'OTP sent.'.tr).toString();
      _startResendTimer((data['resendAfterSeconds'] as num?)?.toInt() ?? 60);
      // Local backends return the code (app.auth.otp.mock); never in production.
      final mockOtp = data['mockOtp'];
      if (mockOtp != null) {
        AppSnackbar.info("Your test OTP is: @mockOtp".trParams({'mockOtp': "$mockOtp"}), title: "OTP Sent".tr);
      } else {
        AppSnackbar.success(otpSentTo.value);
      }
    } on DioException catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Failed to send OTP".tr);
      AppSnackbar.error(msg);
      final wait = RegExp(r'wait (\d+) seconds').firstMatch(msg);
      if (wait != null) _startResendTimer(int.parse(wait.group(1)!));
    } catch (e) {
      AppSnackbar.error(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  void _startResendTimer(int seconds) {
    _resendTimer?.cancel();
    resendIn.value = seconds;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (resendIn.value <= 1) {
        resendIn.value = 0;
        t.cancel();
      } else {
        resendIn.value--;
      }
    });
  }

  /// Back to the number field, e.g. to fix a typo.
  void changeNumber() {
    otpSent.value = false;
    otpSentTo.value = '';
    otpController.clear();
  }

  Future<void> verifyOtp() async {
    if (otpController.text.isEmpty || otpController.text.length != 6) {
      AppSnackbar.warning("Please enter a valid 6-digit OTP".tr);
      return;
    }

    isLoading.value = true;
    try {
      final response = await _provider.verifyOtp(
        countryCode.value,
        mobileNumberController.text.trim(),
        otpController.text,
      );
      final dataMap = _extractLoginPayload(
        response.data,
        fallbackMessage: "Invalid or expired OTP".tr,
      );
      if (dataMap == null) {
        return;
      }
      final loginRes = LoginResponse.fromJson(dataMap);

      /// SAVE FULL SESSION (token + roles + permissions)
      await _saveSessionAndCheckCompany(loginRes);
    } on DioException catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Invalid or expired OTP".tr);
      AppSnackbar.error(msg);
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Invalid or expired OTP".tr);
      AppSnackbar.error(msg);
    } finally {
      isLoading.value = false;
    }
  }

  ////////////////////////
  /// SESSION + COMPANY CHECK
  ////////////////////////

  /// Save session data and check company status, then navigate.
  Future<void> _saveSessionAndCheckCompany(LoginResponse loginRes) async {
    // Save full session via SessionService
    final session = Get.find<SessionService>();
    session.saveSession(loginRes.toJson());

    // A driver's own minimal login goes straight to their own screen — never
    // the staff dashboard's company-wide management UI.
    if (session.isDriver) {
      log('✅ Login complete. Routing to driver home.');
      Get.offAllNamed(AppRoutes.driverHome);
      return;
    }

    // Initialize CompanyController and check company status
    final companyCtrl = Get.put(CompanyController());
    await companyCtrl.fetchCurrentCompany();

    log('✅ Login complete. hasCompany=${companyCtrl.hasCompany.value}');

    // Navigate to dashboard (it will handle company check gate)
    Get.offAllNamed(AppRoutes.dashboard);
  }

  ////////////////////////
  /// HELPERS
  ////////////////////////
  String get fullMobileNumber =>
      "${countryCode.value}${mobileNumberController.text.trim()}";

  ////////////////////////
  /// CLEANUP
  ////////////////////////
  @override
  void onClose() {
    userNameController.dispose();
    passwordController.dispose();
    mobileNumberController.dispose();
    otpController.dispose();
    _resendTimer?.cancel();
    super.onClose();
  }
}
