import 'dart:async';

import 'package:cargo_setu/auth/google_auth.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/profile/profile_controller.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Add or change the signed-in user's mobile number, proved with an OTP.
///
/// Used after a Google sign-up ([afterSignIn] = true: continues to company
/// setup / dashboard) and for users whose number was a duplicate of another
/// account (opened from the profile; pops back with `true`).
class AddMobileScreen extends StatefulWidget {
  final bool afterSignIn;
  final String? message;

  const AddMobileScreen({super.key, this.afterSignIn = true, this.message});

  @override
  State<AddMobileScreen> createState() => _AddMobileScreenState();
}

class _AddMobileScreenState extends State<AddMobileScreen> {
  final _number = TextEditingController();
  final _otp = TextEditingController();
  String _code = fallbackDialCode;
  bool _busy = false;
  bool _sent = false;
  String _sentTo = '';
  int _resendIn = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    OptionController.to.loadDialCodes().then((_) {
      if (mounted) setState(() => _code = defaultDialCode());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _number.dispose();
    _otp.dispose();
    super.dispose();
  }

  void _startTimer(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn = _resendIn <= 1 ? 0 : _resendIn - 1);
      if (_resendIn == 0) t.cancel();
    });
  }

  String? _numberError() {
    final n = _number.text.trim();
    if (n.isEmpty) return 'Enter your mobile number'.tr;
    final digits = dialCodeDigits(_code);
    if (digits != null && n.length != digits) return 'Mobile number must be @digits digits for @code'.trParams({'digits': '$digits', 'code': '$_code'});
    return null;
  }

  Future<void> _send() async {
    final err = _numberError();
    if (err != null) return AppSnackbar.warning(err);
    setState(() => _busy = true);
    try {
      final res = await ApiRequest().post(
        url: Urls.myMobileSendOtp,
        data: {'mobileCountryCode': _code, 'mobileNumber': _number.text.trim()},
      );
      final data = res.data is Map ? res.data as Map : const {};
      setState(() {
        _sent = true;
        _sentTo = (data['message'] ?? 'OTP sent.'.tr).toString();
      });
      _otp.clear();
      _startTimer((data['resendAfterSeconds'] as num?)?.toInt() ?? 60);
      final mock = data['mockOtp'];
      mock != null ? AppSnackbar.info('Your test OTP is: @mock'.trParams({'mock': '$mock'}), title: 'OTP Sent'.tr) : AppSnackbar.success(_sentTo);
    } on DioException catch (e) {
      final msg = ApiRequest.formatErrorMessage(e, defaultMessage: 'Failed to send OTP'.tr);
      AppSnackbar.error(msg);
      final wait = RegExp(r'wait (\d+) seconds').firstMatch(msg);
      if (wait != null) _startTimer(int.parse(wait.group(1)!));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_otp.text.trim().length != 6) return AppSnackbar.warning('Enter the 6-digit OTP'.tr);
    setState(() => _busy = true);
    try {
      await ApiRequest().post(
        url: Urls.myMobileVerify,
        data: {'mobileCountryCode': _code, 'mobileNumber': _number.text.trim(), 'otpCode': _otp.text.trim()},
      );
      AppSnackbar.success('Mobile number verified'.tr);
      if (Get.isRegistered<ProfileController>()) {
        unawaited(Get.find<ProfileController>().fetchMyProfile(showLoader: false));
      }
      if (widget.afterSignIn) {
        await GoogleAuth.openNextScreen(null);
      } else {
        closeScreen(true);
      }
    } on DioException catch (e) {
      AppSnackbar.error(ApiRequest.formatErrorMessage(e, defaultMessage: 'Could not verify the OTP'.tr));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _logout() {
    Get.find<SessionService>().clearSession();
    Get.offAllNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.afterSignIn,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Your mobile number'.tr),
          automaticallyImplyLeading: !widget.afterSignIn,
          actions: [
            if (widget.afterSignIn) TextButton(onPressed: _logout, child: Text('Log out'.tr)),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.message ??
                    'Add your mobile number. We send an OTP to check it, and you can use it to log in.'.tr,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              TextField(
                key: const Key('add-mobile-number'),
                controller: _number,
                readOnly: _sent,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 15,
                decoration: InputDecoration(
                  labelText: 'Mobile number'.tr,
                  border: const OutlineInputBorder(),
                  counterText: '',
                  prefixIcon: InkWell(
                    onTap: _sent
                        ? null
                        : () => showDialCodePicker(context, onSelect: (c) => setState(() => _code = c)),
                    child: SizedBox(
                      width: 64,
                      child: Center(
                        child: Text(_code, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
              ),
              if (_sent)
                Row(
                  children: [
                    Expanded(child: Text(_sentTo, style: TextStyle(fontSize: 12, color: Colors.grey.shade700))),
                    TextButton(
                      onPressed: _busy ? null : () => setState(() => _sent = false),
                      child: Text('Change number'.tr),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _busy || _resendIn > 0 ? null : _send,
                  child: Text(_resendIn > 0
                      ? 'RESEND OTP IN @resendIns'.trParams({'resendIn': '${_resendIn}'})
                      : (_sent ? 'RESEND OTP' : 'SEND OTP')),
                ),
              ),
              if (_sent) ...[
                const SizedBox(height: 20),
                TextField(
                  key: const Key('add-mobile-otp'),
                  controller: _otp,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: '6-digit OTP'.tr,
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _verify,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('VERIFY'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
