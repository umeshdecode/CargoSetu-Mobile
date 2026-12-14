import 'package:cargo_setu/business_card/screens/my_business_card_screen.dart';
import 'package:cargo_setu/l10n/language_picker.dart';
import 'package:cargo_setu/profile/edit_profile_screen.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/profile/profile_controller.dart';
import 'package:cargo_setu/profile/widgets/mobile_needs_update.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:cargo_setu/widgets/app_dialog.dart';
import 'package:cargo_setu/widgets/profile_view_kit.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The logged-in user's own profile: a header card with photo, name and role, a short
/// "still missing" card, then folding sections for contact, work, licence and address.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = Get.isRegistered<ProfileController>() ? Get.find<ProfileController>() : Get.put(ProfileController());
  }

  Future<void> _openEdit(StaffModel staff) async {
    final result = await Get.to(() => EditProfileScreen(staff: staff));
    if (result == true) _ctrl.fetchMyProfile(showLoader: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back'.tr,
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Get.offAllNamed(AppRoutes.dashboard),
        ),
        title: Text('My profile'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          Obx(() {
            final staff = _ctrl.profile.value;
            if (staff == null) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Edit profile'.tr,
              icon: const Icon(Icons.edit_outlined, color: AppColors.primaryBlue),
              onPressed: () => _openEdit(staff),
            );
          }),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: Obx(() {
        final staff = _ctrl.profile.value;
        if (_ctrl.isLoading.value && staff == null) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primaryBlue));
        }
        if (staff == null) return _errorState();

        final missing = _missingItems(staff);
        return RefreshIndicator(
          color: AppColors.primaryBlue,
          onRefresh: () => _ctrl.fetchMyProfile(showLoader: false),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: ProfileStyle.pagePadding,
            children: [
              if (staff.mobileNeedsUpdate) MobileNeedsUpdateBanner(staff: staff),
              _header(staff),
              if (missing.isNotEmpty) ...[
                const SizedBox(height: ProfileStyle.gap),
                ProfileMissingCard(
                  title: 'Finish your profile'.tr,
                  items: missing,
                  onAction: () => _openEdit(staff),
                ),
              ],
              const SizedBox(height: ProfileStyle.gap),
              _contactSection(staff),
              const SizedBox(height: ProfileStyle.gap),
              _workSection(staff),
              if (_showLicence(staff)) ...[
                const SizedBox(height: ProfileStyle.gap),
                _licenceSection(staff),
              ],
              const SizedBox(height: ProfileStyle.gap),
              _addressSection(staff),
              const SizedBox(height: ProfileStyle.gap),
              _businessCardTile(),
              const SizedBox(height: ProfileStyle.gap),
              const LanguageTile(),
              const SizedBox(height: 24),
              _logoutButton(),
            ],
          ),
        );
      }),
    );
  }

  // ── Header ─────────────────────────────────────────────

  Widget _header(StaffModel staff) {
    final email = staff.email?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: AppColors.primaryBlue.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _openEdit(staff),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: ClipOval(
                        child: staff.photoUrl != null
                            ? ApiImage(staff.photoUrl!, fallback: _initials(staff))
                            : _initials(staff),
                      ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AppColors.accentOrange,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.photo_camera_rounded, size: 13, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(staff.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (staff.primaryRoleName != null)
                          ProfileChip(staff.primaryRoleName!, icon: Icons.verified_user_rounded, onDark: true),
                        ProfileChip(staff.isActive ? 'Active'.tr : 'Inactive'.tr,
                            icon: staff.isActive ? Icons.check_circle_rounded : Icons.pause_circle_rounded,
                            onDark: true),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
          const SizedBox(height: 12),
          _headerLine(Icons.phone_rounded, staff.fullMobile.isNotEmpty ? staff.fullMobile : 'No mobile number'.tr),
          const SizedBox(height: 8),
          _headerLine(Icons.mail_rounded, email.isNotEmpty ? email : 'No email added'.tr),
        ],
      ),
    );
  }

  Widget _headerLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white70),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }

  Widget _initials(StaffModel staff) {
    return Container(
      color: AppColors.primaryBlueLight,
      alignment: Alignment.center,
      child: Text(staff.initials,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
    );
  }

  // ── Sections ───────────────────────────────────────────

  Widget _contactSection(StaffModel staff) {
    final alt = staff.alternateMobile?.trim() ?? '';
    return ProfileFoldSection(
      icon: Icons.contact_phone_outlined,
      title: 'Contact'.tr,
      summary: _join([staff.fullMobile, staff.email]),
      initiallyOpen: true,
      children: [
        ProfileInfoRow(icon: Icons.phone_iphone_rounded, label: 'Mobile'.tr, value: staff.fullMobile, copyable: true),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.phone_forwarded_outlined, label: 'Alternate mobile'.tr, value: alt),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.alternate_email_rounded, label: 'Email'.tr, value: staff.email, copyable: true),
      ],
    );
  }

  Widget _workSection(StaffModel staff) {
    final roles = staff.roles.map((r) => r.label).where((l) => l.isNotEmpty).toList();
    return ProfileFoldSection(
      icon: Icons.work_outline_rounded,
      title: 'Work'.tr,
      summary: _join([staff.primaryRoleName, staff.department?.label]),
      initiallyOpen: true,
      children: [
        ProfileInfoRow(icon: Icons.admin_panel_settings_outlined, label: roles.length > 1 ? 'Roles'.tr : 'Role'.tr, value: roles.join(', ')),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.apartment_rounded, label: 'Department'.tr, value: staff.department?.label),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.badge_outlined, label: 'Staff type'.tr, value: _readable(staff.staffType)),
        if (staff.lastLoginAt != null) ...[
          const ProfileRowDivider(),
          ProfileInfoRow(icon: Icons.history_rounded, label: 'Last login'.tr, value: _dateTime(staff.lastLoginAt!)),
        ],
      ],
    );
  }

  Widget _licenceSection(StaffModel staff) {
    final expiry = staff.licenseExpiryDate;
    final status = _licenceStatus(expiry);
    return ProfileFoldSection(
      icon: Icons.credit_card_rounded,
      title: 'Driving licence'.tr,
      summary: _join([staff.licenseNumber, if (status != null) status.$1]),
      initiallyOpen: status != null && status.$2 != AppColors.success,
      children: [
        ProfileInfoRow(icon: Icons.numbers_rounded, label: 'Licence number'.tr, value: staff.licenseNumber, copyable: true),
        const ProfileRowDivider(),
        ProfileInfoRow(
          icon: Icons.event_rounded,
          label: 'Valid till'.tr,
          value: expiry == null ? null : _date(expiry),
          trailing: status == null ? null : ProfileChip(status.$1, color: status.$2),
        ),
      ],
    );
  }

  Widget _addressSection(StaffModel staff) {
    final address = staff.address?.trim() ?? '';
    final location = staff.locationLine;
    return ProfileFoldSection(
      icon: Icons.location_on_outlined,
      title: 'Address'.tr,
      summary: location.isNotEmpty ? location : (address.isNotEmpty ? address : 'Not added'.tr),
      children: [
        ProfileInfoRow(icon: Icons.home_outlined, label: 'Street'.tr, value: address),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.location_city_rounded, label: 'City'.tr, value: staff.city),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.map_outlined, label: 'State'.tr, value: staff.state),
        const ProfileRowDivider(),
        ProfileInfoRow(icon: Icons.pin_drop_outlined, label: 'Pincode'.tr, value: staff.pincode),
      ],
    );
  }

  Widget _businessCardTile() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Get.to(() => const MyBusinessCardScreen()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.badge_outlined, size: 20, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('My Business Card'.tr, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('Your personal digital card'.tr,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logoutButton() {
    return OutlinedButton.icon(
      onPressed: () async {
        final ok = await AppDialog.showConfirm(
          context,
          title: 'Log out?'.tr,
          message: 'You will need to sign in again to use CargoSetu on this phone.'.tr,
          positiveBtnText: 'Log out'.tr,
        );
        if (ok != true) return;
        Get.find<SessionService>().clearSession();
        Get.offAllNamed(AppRoutes.login);
      },
      icon: const Icon(Icons.logout_rounded, size: 18),
      label: Text('Log out'.tr, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.error,
        backgroundColor: Colors.white,
        side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _errorState() {
    final message = _ctrl.errorMessage.value;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.error),
            ),
            const SizedBox(height: 16),
            Text("Couldn't load your profile".tr,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(message.isNotEmpty ? message : 'Check your internet connection and try again.'.tr,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _ctrl.fetchMyProfile(),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryBlue),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text('Try again'.tr),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────

  bool _showLicence(StaffModel staff) =>
      (staff.licenseNumber?.trim().isNotEmpty ?? false) ||
      staff.licenseExpiryDate != null ||
      staff.roles.any((r) => (r.code ?? '').toUpperCase().contains('DRIVER'));

  List<String> _missingItems(StaffModel staff) => [
        if (!staff.hasProfileImage) 'Photo',
        if ((staff.email?.trim() ?? '').isEmpty) 'Email',
        if ((staff.address?.trim() ?? '').isEmpty && staff.locationLine.isEmpty) 'Address',
      ];

  /// (label, colour) for the licence expiry, or null when no date is saved.
  (String, Color)? _licenceStatus(DateTime? expiry) {
    if (expiry == null) return null;
    final today = DateUtils.dateOnly(DateTime.now());
    final days = DateUtils.dateOnly(expiry).difference(today).inDays;
    if (days < 0) return ('Expired'.tr, AppColors.error);
    if (days <= 30) {
      return (days == 1 ? 'Expires in 1 day'.tr : 'Expires in @days days'.trParams({'days': '$days'}), AppColors.warning);
    }
    return ('Valid'.tr, AppColors.success);
  }

  static String _join(List<String?> parts) =>
      parts.map((p) => p?.trim() ?? '').where((p) => p.isNotEmpty).join(' · ');

  /// "PART_TIME" -> "Part time".
  static String? _readable(String? code) {
    final c = code?.trim() ?? '';
    if (c.isEmpty) return null;
    final words = c.replaceAll('_', ' ').toLowerCase();
    return words[0].toUpperCase() + words.substring(1);
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

  static String _dateTime(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${_date(d)}, $h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}
