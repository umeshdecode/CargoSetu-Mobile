import 'dart:convert';
import 'dart:developer';

import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:cargo_setu/options/option_controller.dart';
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
  final isCLicked = false.obs;
  final isPasswordVisible = false.obs;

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
      AppSnackbar.warning("Username & Password required");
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
        fallbackMessage: "Invalid email or password",
      );
      if (dataMap == null) {
        return;
      }

      final loginRes = LoginResponse.fromJson(dataMap);

      /// SAVE FULL SESSION (token + roles + permissions)
      await _saveSessionAndCheckCompany(loginRes);
    } on DioException catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Login Failed, Try after Some time");
      AppSnackbar.error(msg);
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Login Failed, Try after Some time");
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
    if (mobileNumberController.text.isEmpty) {
      AppSnackbar.warning("Mobile number required");
      return;
    }

    isLoading.value = true;
    try {
      final response = await _provider.sendOtp(fullMobileNumber);
      if (response.statusCode == 200) {
        otpSent.value = true;
        // The backend might return mockOtp in response for testing
        final mockOtp = response.data is Map ? response.data['mockOtp'] : null;
        if (mockOtp != null) {
          AppSnackbar.info("Your mock OTP is: $mockOtp", title: "OTP Sent");
        } else {
          AppSnackbar.success("OTP sent successfully");
        }
      }
    } on DioException catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Failed to send OTP");
      AppSnackbar.error(msg);
    } catch (e) {
      AppSnackbar.error(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> verifyOtp() async {
    if (otpController.text.isEmpty || otpController.text.length != 6) {
      AppSnackbar.warning("Please enter a valid 6-digit OTP");
      return;
    }

    isLoading.value = true;
    try {
      final response = await _provider.verifyOtp(
        fullMobileNumber,
        otpController.text,
      );
      final dataMap = _extractLoginPayload(
        response.data,
        fallbackMessage: "Invalid or expired OTP",
      );
      if (dataMap == null) {
        return;
      }
      final loginRes = LoginResponse.fromJson(dataMap);

      /// SAVE FULL SESSION (token + roles + permissions)
      await _saveSessionAndCheckCompany(loginRes);
    } on DioException catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Invalid or expired OTP");
      AppSnackbar.error(msg);
    } catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: "Invalid or expired OTP");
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
    super.onClose();
  }
}
