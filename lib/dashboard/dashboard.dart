import 'package:cargo_setu/business_card/controllers/card_config_controller.dart';
import 'package:cargo_setu/business_card/model/card_config_model.dart';
import 'package:cargo_setu/business_card/screens/card_customize_screen.dart';
import 'package:cargo_setu/business_card/widgets/card_capture_mixin.dart';
import 'package:cargo_setu/business_card/widgets/dynamic_business_card.dart';
import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/invoice/models/invoice_model.dart';
import 'package:cargo_setu/invoice/services/invoice_api.dart';
import 'package:cargo_setu/lr/widgets/lr_widgets.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/push_service.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/trip/screens/trip_list_screen.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Redesigned CargoSetu dashboard matching the Figma design.
///
/// Layout (top → bottom):
/// 1. AppBar: CargoSetu logo + notification bell
/// 2. Business Profile Card (dark navy)
/// 3. Stats Row (Active Trips + Pending Invoices)
/// 4. Find Loads Near Me CTA, then Post truck availability
/// 5. Customer Management tile
/// 6. Staff Management tile
/// 7. FLEET CONTROL section (Vehicles, Trip Tracking, Driver Mgmt)
/// 8. AUTO-GENERATE DOCUMENTS section (2×2 grid + Shifting Mgmt)
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Section Label ──────────────────────────
            Text(
              'YOUR BUSINESS PROFILE'.tr,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade500,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),

            // ─── Business Profile Card ─────────────────
            const _BusinessProfileCard(),
            const SizedBox(height: 18),

            // ─── Stats Row ─────────────────────────────
            const _StatsRow(),
            const SizedBox(height: 18),

            // ─── Find Loads Near Me ────────────────────
            const _FindLoadsCard(),
            const SizedBox(height: 12),

            // ─── Post truck availability ───────────────
            const PostTruckCard(),
            const SizedBox(height: 14),

            // ─── Customer Management ───────────────────
            _buildMenuTile(
              icon: Icons.people_outline,
              title: 'Customer Management'.tr,
              subtitle: 'Directory & CRM'.tr,
              onTap: () {
                Get.toNamed(AppRoutes.customerManagement);
              },
            ),
            const SizedBox(height: 10),

            // ─── Attendance (everyone) ─────────────────
            _buildMenuTile(
              icon: Icons.fingerprint,
              title: 'Attendance'.tr,
              subtitle: 'Punch in / out, holidays'.tr,
              onTap: () {
                Get.toNamed(AppRoutes.attendance);
              },
            ),
            const SizedBox(height: 10),

            // ─── Leave (everyone) ──────────────────────
            _buildMenuTile(
              icon: Icons.beach_access_outlined,
              title: 'Leave'.tr,
              subtitle: 'Apply leave, balance, comp off'.tr,
              onTap: () {
                Get.toNamed(AppRoutes.leave);
              },
            ),
            const SizedBox(height: 10),

            // ─── Staff Management ──────────────────────
            _buildMenuTile(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Staff Management'.tr,
              subtitle: 'Roles & Permissions'.tr,
              onTap: () {
                final session = Get.find<SessionService>();
                if (!session.hasPermission('STAFF', 'READ')) {
                  AppSnackbar.error('You do not have permission to view staff'.tr);
                  return;
                }
                Get.toNamed(AppRoutes.staffManagement);
              },
            ),
            const SizedBox(height: 22),

            // ─── FLEET CONTROL ─────────────────────────
            _buildSectionLabel('FLEET CONTROL'.tr),
            const SizedBox(height: 10),
            _buildFleetCard(
              icon: Icons.local_shipping_outlined,
              label: 'Vehicles'.tr,
              onTap: () {
                Get.toNamed(AppRoutes.vehicleManagement);
              },
            ),
            const SizedBox(height: 10),
            _buildFleetCard(
              icon: Icons.route_outlined,
              label: 'Trip Tracking'.tr,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TripListScreen()),
                );
              },
            ),
            const SizedBox(height: 10),
            _buildFleetCard(
              icon: Icons.badge_outlined,
              label: 'Driver Mgmt'.tr,
              onTap: () {
                Get.toNamed(AppRoutes.drivers);
              },
            ),
            const SizedBox(height: 22),

            // ─── AUTO-GENERATE DOCUMENTS ───────────────
            // Tiles follow the company's business type (packers & movers,
            // transport or both), as reported by the backend.
            _buildSectionLabel('AUTO-GENERATE DOCUMENTS'.tr),
            const SizedBox(height: 10),
            Obx(() {
              final company = Get.find<CompanyController>().currentCompany.value;
              bool has(String m) => company == null || company.hasModule(m);
              final cards = <Widget>[
                if (has('SURVEY_QUOTATION') || has('FREIGHT_QUOTATION'))
                  _buildDocCard(
                    icon: Icons.calculate_outlined,
                    label: 'Quotations'.tr,
                    onTap: () { Get.toNamed(AppRoutes.quotations); },
                  ),
                if (has('INVOICE'))
                  _buildDocCard(
                    icon: Icons.receipt_long_outlined,
                    label: 'Invoices'.tr,
                    onTap: () { Get.toNamed(AppRoutes.invoices); },
                  ),
                if (has('LR'))
                  _buildDocCard(
                    icon: Icons.description_outlined,
                    label: 'LR Copies'.tr,
                    onTap: () { Get.toNamed(AppRoutes.lrs); },
                  ),
                if (has('PACKING_LIST'))
                  _buildDocCard(
                    icon: Icons.inventory_2_outlined,
                    label: 'Packing Lists'.tr,
                    onTap: () {
                      Get.toNamed(AppRoutes.packingList);
                    },
                  ),
                if (has('CONSIGNMENT'))
                  _buildDocCard(
                    icon: Icons.local_shipping_outlined,
                    label: 'Consignments'.tr,
                    onTap: () { Get.toNamed(AppRoutes.consignments); },
                  ),
                if (has('CHALLAN'))
                  _buildDocCard(
                    icon: Icons.assignment_outlined,
                    label: 'Challans & POD'.tr,
                    onTap: () { Get.toNamed(AppRoutes.challans); },
                  ),
                if (has('INVOICE'))
                  _buildDocCard(
                    icon: Icons.description_outlined,
                    label: 'Proforma Invoices'.tr,
                    onTap: () { Get.toNamed(AppRoutes.proformas); },
                  ),
                _buildDocCard(
                  icon: Icons.currency_rupee,
                  label: 'Payment Vouchers'.tr,
                  onTap: () { Get.toNamed(AppRoutes.vouchers); },
                ),
                if (has('LR'))
                  _buildDocCard(
                    icon: Icons.route_outlined,
                    label: 'Delivery Run Sheets'.tr,
                    onTap: () { Get.toNamed(AppRoutes.runSheets); },
                  ),
                _buildDocCard(
                  icon: Icons.event_busy_outlined,
                  label: 'Fleet Documents'.tr,
                  onTap: () { Get.toNamed(AppRoutes.fleetDocuments); },
                ),
                _buildDocCard(
                  icon: Icons.report_outlined,
                  label: 'Damage Claims'.tr,
                  onTap: () { Get.toNamed(AppRoutes.damageClaims); },
                ),
              ];
              return Column(
                children: [
                  for (var i = 0; i < cards.length; i += 2) ...[
                    Row(
                      children: [
                        Expanded(child: cards[i]),
                        const SizedBox(width: 12),
                        Expanded(
                          child: i + 1 < cards.length
                              ? cards[i + 1]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (has('SHIFTING'))
                    _buildFleetCard(
                      icon: Icons.swap_horiz_outlined,
                      label: 'Shifting Mgmt'.tr,
                      onTap: () {},
                    ),
                ],
              );
            }),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ─── AppBar ────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.white,
      automaticallyImplyLeading: false,
      toolbarHeight: 56,
      titleSpacing: 16,
      title: Row(
        children: [
          // App Logo Icon
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/logo/app_icon_without_name.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, _) => const Icon(
                  Icons.local_shipping,
                  color: AppColors.primaryBlue,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Cargo'.tr,
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'Setu'.tr,
            style: TextStyle(
              color: AppColors.accentOrange,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          // The one discoverable, intentional moment this app asks for push
          // permission (contextually, not on first launch) — no inbox is
          // backed by this yet, NotificationsScreen is still a placeholder.
          onPressed: () => PushService().requestPermissionAndRegister(),
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: Color(0xFF0F172A),
            size: 24,
          ),
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: const Color(0xFFE2E8F0), height: 0.5),
      ),
    );
  }

  // ─── Section Label ─────────────────────────────────────
  Widget _buildSectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Colors.grey.shade500,
        letterSpacing: 1.2,
      ),
    );
  }

  // ─── Menu Tile (Customer / Staff) ──────────────────────
  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 22, color: const Color(0xFF334155)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right,
                  size: 20, color: Color(0xFFCBD5E1)),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Fleet Control Card ────────────────────────────────
  Widget _buildFleetCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 28, color: const Color(0xFF475569)),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Document Card (2-column grid) ─────────────────────
  Widget _buildDocCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 26, color: const Color(0xFF475569)),
              const SizedBox(height: 10),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
//  BUSINESS PROFILE CARD — customizable card with company info
// ══════════════════════════════════════════════════════════
class _BusinessProfileCard extends StatefulWidget {
  const _BusinessProfileCard();

  @override
  State<_BusinessProfileCard> createState() => _BusinessProfileCardState();
}

class _BusinessProfileCardState extends State<_BusinessProfileCard> with CardCaptureMixin {
  late final CardConfigController _cardConfigCtrl;

  @override
  void initState() {
    super.initState();
    _cardConfigCtrl = Get.put(CardConfigController(CardOwnerType.company), tag: 'company-card');
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final companyCtrl = Get.find<CompanyController>();
      final company = companyCtrl.currentCompany.value;
      final savedConfig = _cardConfigCtrl.card.value;

      final name = company?.companyName ?? 'CargoSetu';
      final config = CardConfigModel(
        template: savedConfig?.template ?? kTemplateDiagonal,
        accentColor: savedConfig?.accentColor ?? '#1E293B',
        visibleFields: savedConfig?.visibleFields ?? const {'EMAIL', 'PHONE', 'CITY', 'WEBSITE'},
        name: name,
        logoUrl: company?.logoUrlOrBase64,
        email: company?.companyEmail,
        phone: (company?.whatsappNumber ?? company?.contactNo1)?.toString(),
        city: company?.city,
        state: company?.state,
        website: company?.website,
      );

      final session = Get.find<SessionService>();
      final canCustomize = session.hasPermission('COMPANY', 'UPDATE');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepaintBoundary(
            key: cardKey,
            child: DynamicBusinessCard(config: config),
          ),

          const SizedBox(height: 16),

          // Manage Company button
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              onPressed: () => Get.toNamed(AppRoutes.companyProfile),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Manage Company'.tr,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          if (canCustomize) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Get.to(() => const CardCustomizeScreen(ownerType: CardOwnerType.company));
                  _cardConfigCtrl.load();
                },
                icon: const Icon(Icons.palette_outlined, size: 16),
                label: Text('Customize Card'.tr, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1E293B),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Download / Share Card buttons
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    onPressed: downloading
                        ? null
                        : () => downloadCard('BusinessCard_${safeFileName(name)}.png'),
                    icon: downloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1E293B)),
                          )
                        : const Icon(Icons.download_outlined, size: 16),
                    label: Text(
                      downloading ? 'Saving…'.tr : 'Download'.tr,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E293B),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    onPressed: sharing
                        ? null
                        : () => shareCard(
                              'BusinessCard_${safeFileName(name)}.png',
                              shareText: 'Here is our business card${name.isEmpty ? '' : ' - $name'}.',
                            ),
                    icon: sharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1E293B)),
                          )
                        : const Icon(Icons.share_outlined, size: 16),
                    label: Text(
                      sharing ? 'Sharing…'.tr : 'Share'.tr,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E293B),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    });
  }
}

// ══════════════════════════════════════════════════════════
//  STATS ROW — Active Trips + Pending Invoices
// ══════════════════════════════════════════════════════════
class _StatsRow extends StatefulWidget {
  const _StatsRow();

  @override
  State<_StatsRow> createState() => _StatsRowState();
}

class _StatsRowState extends State<_StatsRow> {
  InvoiceSummary? _invoices;

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  /// Open invoices from /invoice/summary. Users without invoice access just see "-".
  Future<void> _loadInvoices() async {
    try {
      final s = await InvoiceApi().summary();
      if (mounted) setState(() => _invoices = s);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final inv = _invoices;
    final overdue = (inv?.overdueCount ?? 0) > 0;
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Active Trips'.tr,
            count: '14',
            badgeText: 'In Transit'.tr,
            badgeColor: const Color(0xFFF97316),
            badgeBgColor: const Color(0xFFFFF7ED),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: () async {
              await Get.toNamed(AppRoutes.invoices);
              _loadInvoices();
            },
            child: _StatTile(
              label: 'Pending Invoices'.tr,
              count: inv == null ? '-' : '${inv.openCount}',
              badgeText: inv == null
                  ? 'Invoices'.tr
                  : overdue
                      ? '${inv.overdueCount} overdue'
                      : formatInr(inv.outstanding, whole: true),
              badgeColor: overdue ? const Color(0xFFDC3545) : const Color(0xFF2563EB),
              badgeBgColor: overdue ? const Color(0xFFFEF2F2) : const Color(0xFFEFF6FF),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String count;
  final String badgeText;
  final Color badgeColor;
  final Color badgeBgColor;

  const _StatTile({
    required this.label,
    required this.count,
    required this.badgeText,
    required this.badgeColor,
    required this.badgeBgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                count,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
//  FIND LOADS NEAR ME — Highlighted CTA card
// ══════════════════════════════════════════════════════════
class _FindLoadsCard extends StatelessWidget {
  const _FindLoadsCard();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Get.toNamed(AppRoutes.marketplace);
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.primaryBlue.withValues(alpha: 0.15),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Find Loads Near Me'.tr,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_on,
                            size: 12,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Discover active requirements in your radius.'.tr,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.arrow_forward,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
//  POST TRUCK AVAILABILITY — mark an empty truck available
// ══════════════════════════════════════════════════════════
class PostTruckCard extends StatelessWidget {
  const PostTruckCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('home-post-truck'),
        onTap: () => Get.toNamed(AppRoutes.createTruckPost),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_shipping_outlined, color: Color(0xFF047857), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Truck empty? Post it'.tr,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Mark your truck available for one route or all of India.'.tr,
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Post truck'.tr,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
