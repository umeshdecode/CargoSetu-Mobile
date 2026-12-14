import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/company/model/company_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:cargo_setu/widgets/app_dialog.dart';
import 'package:cargo_setu/widgets/profile_view_kit.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

/// Company profile (Manage Company): a brand-coloured header with logo and quick actions,
/// what is still missing for documents, shortcuts, then folding sections for contact,
/// business & tax, address, bank, and documents & signing. Labels for coded values
/// (business type, GST registration, GTA tax mode) come from the server option lists.
class CompanyProfileScreen extends StatefulWidget {
  const CompanyProfileScreen({super.key});

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen> {
  late final CompanyController companyCtrl;
  bool _showAccountNo = false;

  @override
  void initState() {
    super.initState();
    companyCtrl = Get.isRegistered<CompanyController>() ? Get.find<CompanyController>() : Get.put(CompanyController());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      companyCtrl.fetchCurrentCompany();
      OptionController.to.load([OptionLists.businessType, OptionLists.gstRegType, OptionLists.gtaTaxMode]);
    });
  }

  void _edit() => Get.toNamed(AppRoutes.companyEdit);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          tooltip: 'Back'.tr,
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          // Navigator, not Get.back(): Get.back() only closes a visible snackbar.
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('Company profile'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: AppColors.primaryBlue),
            onPressed: _edit,
            tooltip: 'Edit company'.tr,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: Obx(() {
        final company = companyCtrl.currentCompany.value;
        final isLoading = companyCtrl.isLoading.value;
        // Re-read option labels when the lists arrive.
        OptionController.to.lists.length;

        if (company == null && isLoading) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppColors.primaryBlue),
                SizedBox(height: 16),
                Text('Loading company profile...'.tr, style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
              ],
            ),
          );
        }
        if (company == null) return _noCompany();

        return RefreshIndicator(
          onRefresh: () => companyCtrl.fetchCurrentCompany(),
          color: AppColors.primaryBlue,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: ProfileStyle.pagePadding,
            children: [
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: AppColors.primaryBlue,
                      backgroundColor: AppColors.primaryBlueLight,
                    ),
                  ),
                ),
              _header(company),
              if (company.missingProfileItems.isNotEmpty) ...[
                const SizedBox(height: ProfileStyle.gap),
                ProfileMissingCard(
                  title: 'Add these so your documents print correctly'.tr,
                  items: company.missingProfileItems.map(_missingLabel).toList(),
                  onAction: _edit,
                ),
              ],
              const SizedBox(height: ProfileStyle.gap),
              _shortcuts(),
              const SizedBox(height: ProfileStyle.gap),
              _contactSection(company),
              const SizedBox(height: ProfileStyle.gap),
              _taxSection(company),
              const SizedBox(height: ProfileStyle.gap),
              _addressSection(company),
              const SizedBox(height: ProfileStyle.gap),
              _bankSection(company),
              const SizedBox(height: ProfileStyle.gap),
              _documentsSection(company),
              const SizedBox(height: 24),
              _dangerZone(company),
            ],
          ),
        );
      }),
    );
  }

  // ── Header ─────────────────────────────────────────────

  Widget _header(CompanyModel company) {
    final brand = ProfileStyle.hexColor(company.brandColor) ?? AppColors.primaryBlue;
    final logo = company.logoUrlOrBase64;
    final gstin = company.gstNumber?.trim() ?? '';
    final location = _join([company.city, company.state], ', ');
    final call = _firstNonEmpty([company.contactNo1, company.whatsappNumber, company.contactNo2, company.landlineNo]);
    final whatsapp = company.whatsappNumber?.trim() ?? '';
    final email = company.companyEmail.trim();
    final website = company.website?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [brand, ProfileStyle.darker(brand)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: brand.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                padding: const EdgeInsets.all(6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: (logo != null && logo.isNotEmpty)
                      ? ApiImage(logo, fit: BoxFit.contain, fallback: _logoLetter(company, brand))
                      : _logoLetter(company, brand),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(company.companyName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.place_rounded, size: 14, color: Colors.white70),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(location,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: Colors.white70)),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if ((company.businessType ?? '').isNotEmpty)
                          ProfileChip(_label(OptionLists.businessType, company.businessType)!,
                              icon: Icons.local_shipping_rounded, onDark: true),
                        ProfileChip(gstin.isNotEmpty ? 'GST registered'.tr : 'No GSTIN'.tr,
                            icon: gstin.isNotEmpty ? Icons.verified_rounded : Icons.info_outline_rounded,
                            onDark: true),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ProfileQuickAction(
                  icon: Icons.call_rounded,
                  label: 'Call'.tr,
                  onTap: call == null ? null : () => _launch('tel:${_formatPhone(call)}'),
                ),
              ),
              Expanded(
                child: ProfileQuickAction(
                  icon: Icons.chat_rounded,
                  label: 'WhatsApp'.tr,
                  onTap: whatsapp.isEmpty ? null : () => _launch('https://wa.me/${_digits(whatsapp)}'),
                ),
              ),
              Expanded(
                child: ProfileQuickAction(
                  icon: Icons.mail_rounded,
                  label: 'Email'.tr,
                  onTap: email.isEmpty ? null : () => _launch('mailto:$email'),
                ),
              ),
              Expanded(
                child: ProfileQuickAction(
                  icon: Icons.language_rounded,
                  label: 'Website'.tr,
                  onTap: website.isEmpty
                      ? null
                      : () => _launch(website.startsWith('http') ? website : 'https://$website'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _logoLetter(CompanyModel company, Color brand) {
    return Center(
      child: Text(
        company.companyName.isNotEmpty ? company.companyName[0].toUpperCase() : 'C',
        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: brand),
      ),
    );
  }

  // ── Shortcuts ──────────────────────────────────────────

  Widget _shortcuts() {
    return Row(
      children: [
        Expanded(
          child: _shortcutTile(
            icon: Icons.store_mall_directory_outlined,
            title: 'Branches'.tr,
            subtitle: 'Your offices'.tr,
            onTap: () => Get.toNamed(AppRoutes.companyBranches),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _shortcutTile(
            icon: Icons.edit_note_rounded,
            title: 'Edit details'.tr,
            subtitle: 'Logo, bank'.tr,
            onTap: _edit,
          ),
        ),
      ],
    );
  }

  Widget _shortcutTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ProfileStyle.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primaryBlue, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    Text(subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
            ],
          ),
        ),
      ),
    );
  }

  // ── Sections ───────────────────────────────────────────

  Widget _contactSection(CompanyModel c) {
    final numbers = [c.whatsappNumber, c.contactNo1, c.contactNo2, c.landlineNo, c.tollFreeNumber]
        .where((n) => (n?.trim() ?? '').isNotEmpty)
        .length;
    return ProfileFoldSection(
      icon: Icons.phone_in_talk_outlined,
      title: 'Contact'.tr,
      summary: _join([
        c.companyEmail,
        if (numbers > 0) '$numbers number${numbers == 1 ? '' : 's'}',
      ]),
      initiallyOpen: true,
      children: _rows([
        ProfileInfoRow(icon: Icons.alternate_email_rounded, label: 'Email'.tr, value: c.companyEmail, copyable: true),
        ProfileInfoRow(
            icon: Icons.chat_outlined, label: 'WhatsApp'.tr, value: _phoneOrNull(c.whatsappNumber), copyable: true),
        ProfileInfoRow(
            icon: Icons.phone_iphone_rounded, label: 'Contact no. 1'.tr, value: _phoneOrNull(c.contactNo1), copyable: true),
        if ((c.contactNo2 ?? '').trim().isNotEmpty)
          ProfileInfoRow(
              icon: Icons.phone_iphone_rounded, label: 'Contact no. 2'.tr, value: _formatPhone(c.contactNo2!), copyable: true),
        if ((c.landlineNo ?? '').trim().isNotEmpty)
          ProfileInfoRow(icon: Icons.phone_rounded, label: 'Landline'.tr, value: c.landlineNo, copyable: true),
        if ((c.tollFreeNumber ?? '').trim().isNotEmpty)
          ProfileInfoRow(icon: Icons.support_agent_rounded, label: 'Toll-free'.tr, value: c.tollFreeNumber, copyable: true),
        ProfileInfoRow(icon: Icons.language_rounded, label: 'Website'.tr, value: c.website),
      ]),
    );
  }

  Widget _taxSection(CompanyModel c) {
    final gstin = c.gstNumber?.trim() ?? '';
    return ProfileFoldSection(
      icon: Icons.receipt_long_outlined,
      title: 'Business & tax'.tr,
      summary: _join([
        gstin.isNotEmpty ? 'GSTIN @gstin'.trParams({'gstin': '$gstin'}) : 'No GSTIN'.tr,
        if ((c.panNumber ?? '').isNotEmpty) 'PAN ${c.panNumber}',
      ]),
      initiallyOpen: true,
      children: _rows([
        ProfileInfoRow(
            icon: Icons.local_shipping_outlined,
            label: 'Business type'.tr,
            value: _label(OptionLists.businessType, c.businessType)),
        ProfileInfoRow(icon: Icons.gavel_rounded, label: 'Legal name'.tr, value: c.legalName),
        if ((c.tradeName ?? '').trim().isNotEmpty && c.tradeName!.trim() != c.companyName.trim())
          ProfileInfoRow(icon: Icons.storefront_outlined, label: 'Trade name'.tr, value: c.tradeName),
        ProfileInfoRow(
            icon: Icons.how_to_reg_outlined,
            label: 'GST registration'.tr,
            value: _label(OptionLists.gstRegType, c.gstRegType)),
        ProfileInfoRow(icon: Icons.qr_code_2_rounded, label: 'GSTIN', value: gstin, copyable: true),
        if ((c.stateCode ?? '').trim().isNotEmpty)
          ProfileInfoRow(icon: Icons.tag_rounded, label: 'GST state code'.tr, value: c.stateCode),
        ProfileInfoRow(icon: Icons.credit_card_outlined, label: 'PAN', value: c.panNumber, copyable: true),
        if ((c.gtaTaxMode ?? '').trim().isNotEmpty)
          ProfileInfoRow(
              icon: Icons.percent_rounded,
              label: 'GTA tax mode'.tr,
              value: _label(OptionLists.gtaTaxMode, c.gtaTaxMode)),
        if ((c.udyamNo ?? '').trim().isNotEmpty)
          ProfileInfoRow(icon: Icons.factory_outlined, label: 'Udyam no.'.tr, value: c.udyamNo, copyable: true),
      ]),
    );
  }

  Widget _addressSection(CompanyModel c) {
    final cityLine = _join([c.city, c.state], ', ');
    return ProfileFoldSection(
      icon: Icons.location_on_outlined,
      title: 'Address'.tr,
      summary: cityLine.isEmpty ? 'Not added'.tr : _join([cityLine, c.pincode], ' '),
      children: _rows([
        ProfileInfoRow(icon: Icons.home_work_outlined, label: 'Street'.tr, value: c.address),
        ProfileInfoRow(icon: Icons.location_city_rounded, label: 'City / State'.tr, value: cityLine),
        ProfileInfoRow(icon: Icons.pin_drop_outlined, label: 'Pincode'.tr, value: c.pincode),
        ProfileInfoRow(icon: Icons.public_rounded, label: 'Country'.tr, value: c.country),
        ProfileInfoRow(icon: Icons.account_tree_outlined, label: 'Main branch'.tr, value: c.mainBranch),
      ]),
    );
  }

  Widget _bankSection(CompanyModel c) {
    final acc = c.accountNo?.trim() ?? '';
    final masked = acc.length > 4 ? '•••• ${acc.substring(acc.length - 4)}' : acc;
    return ProfileFoldSection(
      icon: Icons.account_balance_outlined,
      title: 'Bank & payments'.tr,
      summary: (c.bankName ?? '').trim().isEmpty && acc.isEmpty
          ? 'Not added'.tr
          : _join([c.bankName, if (acc.isNotEmpty) masked, if ((c.upiId ?? '').isNotEmpty) 'UPI']),
      children: _rows([
        ProfileInfoRow(icon: Icons.account_balance_rounded, label: 'Bank'.tr, value: c.bankName),
        ProfileInfoRow(icon: Icons.person_outline_rounded, label: 'Account holder'.tr, value: c.accountHolder),
        ProfileInfoRow(
          icon: Icons.numbers_rounded,
          label: 'Account number'.tr,
          value: _showAccountNo ? acc : masked,
          copyable: _showAccountNo,
          trailing: acc.length > 4
              ? IconButton(
                  tooltip: _showAccountNo ? 'Hide account number'.tr : 'Show account number'.tr,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(_showAccountNo ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 19, color: AppColors.textHint),
                  onPressed: () => setState(() => _showAccountNo = !_showAccountNo),
                )
              : null,
        ),
        ProfileInfoRow(icon: Icons.code_rounded, label: 'IFSC', value: c.ifscCode, copyable: true),
        ProfileInfoRow(icon: Icons.place_outlined, label: 'Bank branch'.tr, value: c.bankBranch),
        ProfileInfoRow(icon: Icons.qr_code_rounded, label: 'UPI ID'.tr, value: c.upiId, copyable: true),
      ]),
    );
  }

  Widget _documentsSection(CompanyModel c) {
    final tiles = <(String, String?)>[
      ('Logo', c.assetViewUrl('LOGO') ?? ((c.logoBase64 ?? '').isNotEmpty ? c.logoBase64 : null)),
      ('Seal / stamp', c.assetViewUrl('SEAL') ?? c.assetViewUrl('STAMP')),
      ('Signature', c.assetViewUrl('SIGNATURE')),
    ];
    final added = tiles.where((t) => t.$2 != null).length;
    final brand = ProfileStyle.hexColor(c.brandColor);
    return ProfileFoldSection(
      icon: Icons.draw_outlined,
      title: 'Documents & signing'.tr,
      summary: _join(['$added of 3 images added', c.signatoryName]),
      initiallyOpen: added < 3,
      children: [
        Row(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _assetTile(tiles[i].$1, tiles[i].$2)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        ..._rows([
          ProfileInfoRow(
            icon: Icons.person_pin_outlined,
            label: 'Authorised signatory'.tr,
            value: _join([c.signatoryName, c.signatoryDesignation], ', '),
          ),
          ProfileInfoRow(
            icon: Icons.palette_outlined,
            label: 'Brand colour'.tr,
            value: brand == null ? null : c.brandColor!.toUpperCase(),
            trailing: brand == null
                ? null
                : Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: brand,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3)],
                    ),
                  ),
          ),
          ProfileInfoRow(icon: Icons.notes_rounded, label: 'Default terms'.tr, value: c.defaultTerms),
        ]),
      ],
    );
  }

  Widget _assetTile(String label, String? url) {
    final has = url != null;
    return GestureDetector(
      onTap: has ? null : _edit,
      child: Column(
        children: [
          Container(
            height: 78,
            width: double.infinity,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: has ? Colors.white : AppColors.bgLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: has ? ProfileStyle.border : const Color(0xFFCBD5E1)),
            ),
            child: has
                ? ApiImage(url,
                    fit: BoxFit.contain,
                    fallback: const Icon(Icons.broken_image_outlined, color: AppColors.textHint))
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined, color: AppColors.primaryBlue, size: 22),
                      SizedBox(height: 4),
                      Text('Add'.tr,
                          style: TextStyle(
                              fontSize: 11.5, color: AppColors.primaryBlue, fontWeight: FontWeight.w600)),
                    ],
                  ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(has ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 13, color: has ? AppColors.success : AppColors.textHint),
              const SizedBox(width: 4),
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dangerZone(CompanyModel company) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Delete company'.tr,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                SizedBox(height: 2),
                Text('Deactivates this company and archives its documents.'.tr,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _handleDeleteCompany(context, companyCtrl),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text('Request delete'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _noCompany() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(color: AppColors.primaryBlueLight, shape: BoxShape.circle),
              child: const Icon(Icons.business_outlined, size: 44, color: AppColors.primaryBlue),
            ),
            const SizedBox(height: 16),
            Text('No company yet'.tr,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(
              'Create your company profile to see and manage its details here.'.tr,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => companyCtrl.fetchCurrentCompany(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text('Retry'.tr),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.primaryBlue),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => Get.toNamed(AppRoutes.companyCreate),
                  icon: const Icon(Icons.add_business, size: 18),
                  label: Text('Create company'.tr),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primaryBlue),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────

  /// Puts a thin divider between rows.
  static List<Widget> _rows(List<Widget> rows) => [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const ProfileRowDivider(),
          rows[i],
        ],
      ];

  static String? _label(String list, String? code) {
    if ((code ?? '').trim().isEmpty) return null;
    return OptionController.to.labelOf(list, code);
  }

  static String _join(List<String?> parts, [String sep = ' · ']) =>
      parts.map((p) => p?.trim() ?? '').where((p) => p.isNotEmpty).join(sep);

  static String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      if ((v?.trim() ?? '').isNotEmpty) return v!.trim();
    }
    return null;
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  static String? _phoneOrNull(String? phone) => (phone?.trim() ?? '').isEmpty ? null : _formatPhone(phone!.trim());

  static String _formatPhone(String phone) {
    if (phone.startsWith('+') || phone.contains('-')) return phone;
    final d = _digits(phone);
    // 91XXXXXXXXXX -> +91 XXXXXXXXXX
    if (d.length == 12 && d.startsWith('91')) return '+91 ${d.substring(2)}';
    if (d.length > 10) return '+$d';
    return d;
  }

  Future<void> _launch(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No app found to open this'.tr), behavior: SnackBarBehavior.floating),
      );
    }
  }

  static String _missingLabel(String key) {
    switch (key) {
      case 'PINCODE':
        return 'Pincode';
      case 'BANK_DETAILS':
        return 'Bank details'.tr;
      case 'LOGO':
        return 'Logo';
      case 'SEAL':
        return 'Seal / stamp'.tr;
      case 'SIGNATURE':
        return 'Signature';
      case 'SIGNATORY_NAME':
        return 'Signatory name'.tr;
      default:
        final s = key.toLowerCase().replaceAll('_', ' ');
        return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
    }
  }

  void _handleDeleteCompany(BuildContext context, CompanyController companyCtrl) async {
    final confirmed = await AppDialog.showConfirm(
      context,
      title: 'Delete company profile?'.tr,
      message:
          'This will deactivate your company profile. All transport documents associated with this workspace will be archived.'.tr,
      positiveBtnText: 'Delete workspace'.tr,
      negativeBtnText: 'Cancel'.tr,
    );

    if (confirmed == true) {
      final id = companyCtrl.currentCompany.value?.companyId;
      if (id != null) {
        final success = await companyCtrl.deleteCompany(id);
        if (success) Get.offAllNamed(AppRoutes.dashboard);
      }
    }
  }
}
