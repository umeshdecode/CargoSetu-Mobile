import 'package:cargo_setu/l10n/language_picker.dart';
import 'package:cargo_setu/auth/google_auth.dart';
import 'package:cargo_setu/auth/sign_up_screen.dart';
import 'package:cargo_setu/theme/app_theme.dart';
import 'package:cargo_setu/util/coustom_text.dart';
import 'package:cargo_setu/util/textfield.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'login_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  /// This screen's own controller. A fresh one per screen so the form starts empty.
  late final LoginController _controller;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<LoginController>()) {
      Get.delete<LoginController>(force: true);
    }
    // permanent: GetX would otherwise remove it when an older '/login' route closes,
    // since both routes have the same name. dispose() removes it instead.
    _controller = Get.put(LoginController(), permanent: true);
  }

  @override
  void dispose() {
    // Only remove our own controller. When the login route is opened again (e.g. a
    // session-expiry redirect while login is already showing), the new screen's
    // initState runs before this dispose; deleting blindly removed the new screen's
    // controller and crashed it with "LoginController not found".
    if (Get.isRegistered<LoginController>() && identical(Get.find<LoginController>(), _controller)) {
      Get.delete<LoginController>(force: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      resizeToAvoidBottomInset: true,
      body: SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(
              height: height * 0.8,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF8FAFC), Color(0xFFEFF6FF)],
                ),
              ),
            ),

            /// CARD
            Positioned(
              top: MediaQuery.of(context).padding.top + 20,
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(40),
                    topRight: Radius.circular(40),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      children: [
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: LanguageSwitchButton(),
                        ),
                        const SizedBox(height: 16),

                        /// LOGO
                        Image.asset(
                          height: 150,
                          width: 150,
                          'assets/logo/transparent_logo.png',
                          fit: BoxFit.contain,
                        ),

                        Text(
                          "Smart Logistics, Seamless Delivery".tr,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const SizedBox(height: 20),

                        LoginTabsCard(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// =======================================================================
/// ========================== LOGIN TABS =================================
/// =======================================================================

class LoginTabsCard extends StatefulWidget {
  const LoginTabsCard({super.key});

  @override
  State<LoginTabsCard> createState() => _LoginTabsCardState();
}

class _LoginTabsCardState extends State<LoginTabsCard>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging ||
          _tabController.index != _tabController.previousIndex) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        /// TAB BAR
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.blue),
          ),
          padding: const EdgeInsets.all(4),
          child: TabBar(
            controller: _tabController,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: const BoxDecoration(
              color: Colors.blue,
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
            labelColor: Colors.white,
            unselectedLabelColor: Colors.blue,
            tabs: [
              Tab(text: "Mobile".tr),
              Tab(text: "Email".tr),
            ],
          ),
        ),

        const SizedBox(height: 20),

        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          child: _tabController.index == 0 ? _MobileOtpTab() : _EmailLoginTab(),
        ),

        const SizedBox(height: 24),
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SignUpScreen()),
            );
          },
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              text: "Don’t have an account? ".tr,
              style: TextStyle(color: Colors.black54),
              children: [
                TextSpan(
                  text: "Create one".tr,
                  style: TextStyle(
                    color: Colors.blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// =======================================================================
/// ======================= MOBILE OTP TAB ================================
/// =======================================================================

class _MobileOtpTab extends StatelessWidget {
  LoginController get controller => Get.find<LoginController>();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: CustomText(
              title: "Mobile Number *".tr,
              colors: AppTheme.colorBlack,
              fontSize: AppTheme.small,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        const SizedBox(height: 8),

        /// MOBILE FIELD WITH COUNTRY PICKER (locked once an OTP is sent)
        Obx(() => CoustomTextField(
          labelText: "  98765 43210",
          keyboardType: TextInputType.phone,
          maxLength: 10,
          readOnly: controller.otpSent.value,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textEditingController: controller.mobileNumberController,
          onChanged: (_) {},
          prefixIcon: InkWell(
            onTap: controller.otpSent.value
                ? null
                : () => controller.showCountryCodeDialog(context),
            child: Container(
              width: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(
                    color: Colors.grey.shade300, // 👈 divider color
                    width: 2, // 👈 divider thickness
                  ),
                ),
              ),
              child: Obx(
                () => Text(
                  controller.countryCode.value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          onTextValidator: (v) {
            if (v == null || v.isEmpty) return "Mobile number required".tr;
            if (v.length < 8) return "Invalid mobile number".tr;
            return null;
          },
        )),

        /// "OTP sent to ******3210." + change number
        Obx(() => controller.otpSent.value
            ? Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 7, top: 4),
                      child: Text(
                        controller.otpSentTo.value,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: controller.isLoading.value ? null : controller.changeNumber,
                    child: Text("Change number".tr),
                  ),
                ],
              )
            : const SizedBox.shrink()),

        const SizedBox(height: 20),

        /// SEND OTP BUTTON (NOT LOGIN)
        Obx(
          () => SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: controller.isLoading.value || controller.resendIn.value > 0
                  ? null
                  : () => controller.sendOtp(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: controller.isLoading.value && !controller.otpSent.value
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      controller.resendIn.value > 0
                          ? 'RESEND OTP IN @secss'.trParams({'secs': '${controller.resendIn.value}'})
                          : (controller.otpSent.value ? "RESEND OTP".tr : "SEND OTP".tr),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),

        /// OTP CODE ENTRY — appears once an OTP has been sent.
        Obx(
          () => controller.otpSent.value
              ? Column(
                  children: [
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                        child: CustomText(
                          title: "Enter OTP *".tr,
                          colors: AppTheme.colorBlack,
                          fontSize: AppTheme.small,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    CoustomTextField(
                      labelText: "6-digit code".tr,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textEditingController: controller.otpController,
                      onChanged: (_) {},
                      onTextValidator: (v) {
                        if (v == null || v.length != 6) return "Enter the 6-digit OTP".tr;
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: controller.isLoading.value ? null : () => controller.verifyOtp(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: controller.isLoading.value
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(
                                "VERIFY & LOGIN".tr,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// =======================================================================
/// ========================= EMAIL TAB ===================================
/// =======================================================================

class _EmailLoginTab extends StatelessWidget {
  LoginController get controller => Get.find<LoginController>();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        /// EMAIL LABEL
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: CustomText(
              title: "Email Address *".tr,
              colors: AppTheme.colorBlack,
              fontSize: AppTheme.small,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        const SizedBox(height: 8),

        CoustomTextField(
          labelText: "example@email.com".tr,
          keyboardType: TextInputType.emailAddress,
          textEditingController: controller.userNameController,
          onChanged: (_) {},
          onTextValidator: (v) =>
              v == null || !v.contains('@') ? "Invalid email".tr : null,
        ),

        const SizedBox(height: 16),

        /// PASSWORD LABEL
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: CustomText(
              title: "Password *".tr,
              colors: AppTheme.colorBlack,
              fontSize: AppTheme.small,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        const SizedBox(height: 8),

        Obx(
          () => CoustomTextField(
            labelText: "Enter password".tr,
            obscureText: !controller.isPasswordVisible.value,
            textEditingController: controller.passwordController,
            onChanged: (_) {},
            onTextValidator: (v) =>
                v == null || v.isEmpty ? "Password required".tr : null,
            suffixIcon: IconButton(
              icon: Icon(
                controller.isPasswordVisible.value
                    ? Icons.visibility
                    : Icons.visibility_off,
              ),
              onPressed: controller.togglePasswordVisibility,
            ),
          ),
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            Expanded(child: _LoginButton(title: "LOGIN".tr)),
            const SizedBox(width: 12),
            Expanded(
              child: Obx(() => OutlinedButton.icon(
                key: const Key('login-google'),
                onPressed: controller.isGoogleLoading.value
                    ? null
                    : () => GoogleAuth.continueWithGoogle(controller.isGoogleLoading),
                icon: controller.isGoogleLoading.value
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.g_mobiledata, size: 28),
                label: Text("Google".tr),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(color: Colors.grey.shade400),
                ))
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),
      ],
    );
  }
}

/// =======================================================================
/// ========================= LOGIN BUTTON ================================
/// =======================================================================

class _LoginButton extends StatelessWidget {
  final String title;
  const _LoginButton({required this.title});

  @override
  Widget build(BuildContext context) {
    final LoginController controller = Get.find<LoginController>();

    return SizedBox(
      height: 48,
      child: Obx(
        () => ElevatedButton(
          onPressed:
              (!controller.isEmailLoginEnabled.value ||
                  controller.isLoading.value)
              ? null
              : () {
                  controller.login();
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            disabledBackgroundColor: Colors.grey.shade400,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: controller.isLoading.value
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}
