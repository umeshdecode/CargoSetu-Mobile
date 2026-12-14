import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/collapsible_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:get/get.dart';
import '../controllers/vehicle_management_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../controllers/driver_controller.dart';
import '../models/vehicle_assignment_model.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'driver_form_screen.dart';
import 'vehicle_form_screen.dart';
import 'vehicles_list_body.dart';
import 'drivers_list_body.dart';

/// The three fleet modules shown as swipeable, slide-transition tabs on one
/// screen: Vehicles, Drivers and Assign. See requirements this screen must
/// satisfy: default tab is Vehicles, no sub-navigation/sub-routes for the
/// tabs themselves, swipe + tap-to-switch, and a FAB that tracks the tab.
class VehicleManagementHubScreen extends StatefulWidget {
  const VehicleManagementHubScreen({super.key});

  @override
  State<VehicleManagementHubScreen> createState() => _VehicleManagementHubScreenState();
}

class _VehicleManagementHubScreenState extends State<VehicleManagementHubScreen> {
  static const int _vehiclesTab = 0;
  static const int _driversTab = 1;
  static const int _assignTab = 2;

  late final VehicleManagementController assignmentController;
  late final VehicleController vehicleController;
  late final DriverController driverController;

  final PageController _pageController = PageController();
  final RxInt _tabIndex = _vehiclesTab.obs;
  final RxBool _fabCollapsed = false.obs;

  @override
  void initState() {
    super.initState();
    // Put all three controllers up front so the module card counts are
    // available immediately; each only fetches its own data once.
    assignmentController = Get.put(VehicleManagementController());
    vehicleController = Get.put(VehicleController());
    driverController = Get.put(DriverController());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToTab(int index) {
    _tabIndex.value = index;
    _fabCollapsed.value = false;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Get.back(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Logistics Control'.tr,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Vehicle & Driver Management'.tr,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primaryBlue),
            tooltip: 'Refresh'.tr,
            onPressed: _refreshCurrentTab,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Obx(() => _buildModulesSection(_tabIndex.value)),
          ),
          Expanded(
            child: NotificationListener<UserScrollNotification>(
              onNotification: (n) {
                if (n.metrics.axis != Axis.vertical) return false;
                if (n.direction == ScrollDirection.reverse) {
                  _fabCollapsed.value = true;
                } else if (n.direction == ScrollDirection.forward &&
                    n.metrics.pixels <= n.metrics.minScrollExtent + 8) {
                  _fabCollapsed.value = false;
                }
                return false;
              },
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) {
                  _tabIndex.value = i;
                  _fabCollapsed.value = false;
                },
                children: [
                  const VehiclesListBody(),
                  const DriversListBody(),
                  _buildAssignTab(),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Obx(() => _buildFab(_tabIndex.value, _fabCollapsed.value)),
    );
  }

  void _refreshCurrentTab() {
    switch (_tabIndex.value) {
      case _vehiclesTab:
        vehicleController.loadVehicles();
        break;
      case _driversTab:
        driverController.loadDrivers();
        break;
      case _assignTab:
        assignmentController.loadAssignments();
        break;
    }
  }

  Widget _buildFab(int index, bool collapsed) {
    switch (index) {
      case _vehiclesTab:
        return CollapsibleActionButton(
          collapsed: collapsed,
          onPressed: () => Get.to(() => const VehicleFormScreen()),
          onExpand: () => _fabCollapsed.value = false,
          icon: Icons.add,
          label: 'Add Vehicle'.tr,
          backgroundColor: AppColors.primaryBlue,
        );
      case _driversTab:
        return CollapsibleActionButton(
          collapsed: collapsed,
          onPressed: () => Get.to(() => const DriverFormScreen()),
          onExpand: () => _fabCollapsed.value = false,
          icon: Icons.person_add_outlined,
          label: 'Add Driver'.tr,
          backgroundColor: const Color(0xFFF97316),
        );
      default:
        return CollapsibleActionButton(
          collapsed: collapsed,
          onPressed: () async {
            final result = await Get.toNamed(AppRoutes.assignments);
            if (result == true) {
              assignmentController.loadAssignments();
            }
          },
          onExpand: () => _fabCollapsed.value = false,
          icon: Icons.add_link,
          label: 'Assign Driver'.tr,
          backgroundColor: AppColors.primaryBlue,
        );
    }
  }

  Widget _buildModulesSection(int selectedIndex) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.apps_rounded, size: 18, color: AppColors.textSecondary),
            SizedBox(width: 8),
            Text(
              'FLEET MODULES'.tr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Obx(() => _buildModuleCard(
                    title: 'Vehicles'.tr,
                    subtitle: 'Manage fleet'.tr,
                    count: vehicleController.vehicles.length,
                    icon: Icons.local_shipping_outlined,
                    accentColor: const Color(0xFF2563EB),
                    bgColor: const Color(0xFFEFF6FF),
                    selected: selectedIndex == _vehiclesTab,
                    onTap: () => _goToTab(_vehiclesTab),
                  )),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Obx(() => _buildModuleCard(
                    title: 'Drivers'.tr,
                    subtitle: 'Manage staff'.tr,
                    count: driverController.drivers.length,
                    icon: Icons.person_outline,
                    accentColor: const Color(0xFFF97316),
                    bgColor: const Color(0xFFFFF7ED),
                    selected: selectedIndex == _driversTab,
                    onTap: () => _goToTab(_driversTab),
                  )),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Obx(() => _buildModuleCard(
                    title: 'Assign'.tr,
                    subtitle: 'Pair vehicle'.tr,
                    count: assignmentController.activeAssignmentCount.value,
                    icon: Icons.link_rounded,
                    accentColor: AppColors.primaryBlue,
                    bgColor: AppColors.primaryBlueLight,
                    selected: selectedIndex == _assignTab,
                    onTap: () => _goToTab(_assignTab),
                  )),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildModuleCard({
    required String title,
    required String subtitle,
    required int count,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accentColor : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── ASSIGN TAB ─────────────────────────────────────────────
  Widget _buildAssignTab() {
    return RefreshIndicator(
      color: AppColors.primaryBlue,
      onRefresh: () => assignmentController.loadAssignments(),
      child: Obx(() {
        if (assignmentController.isLoading.value && assignmentController.allAssignments.isEmpty) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primaryBlue));
        }

        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          children: [
            _buildAssignmentsHeader(),
            const SizedBox(height: 12),
            _buildSearchAndFilters(),
            const SizedBox(height: 14),
            _buildAssignmentsList(),
          ],
        );
      }),
    );
  }

  Widget _buildAssignmentsHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(Icons.assignment_outlined, size: 20, color: AppColors.primaryBlue),
            SizedBox(width: 8),
            Text(
              'Vehicle Assignments'.tr,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchAndFilters() {
    return Column(
      children: [
        // Search Input
        TextField(
          onChanged: (val) => assignmentController.searchText.value = val,
          decoration: InputDecoration(
            hintText: 'Search driver, reg number, or ID...'.tr,
            hintStyle: const TextStyle(fontSize: 13, color: AppColors.textHint),
            prefixIcon: const Icon(Icons.search, color: AppColors.textHint, size: 20),
            suffixIcon: Obx(() => assignmentController.searchText.value.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => assignmentController.searchText.value = '',
                  )
                : const SizedBox.shrink()),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Status Filter Chips
        Obx(() => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', 'Active', 'Inactive'].map((filter) {
                  final isSelected = assignmentController.statusFilter.value == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.primaryBlue,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: isSelected ? AppColors.primaryBlue : AppColors.border,
                      ),
                      onSelected: (_) => assignmentController.statusFilter.value = filter,
                    ),
                  );
                }).toList(),
              ),
            )),
      ],
    );
  }

  Widget _buildAssignmentsList() {
    return Obx(() {
      final list = assignmentController.filteredAssignments;

      if (list.isEmpty) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          alignment: Alignment.center,
          child: Column(
            children: [
              Icon(Icons.link_off_rounded, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                'No vehicle assignments found'.tr,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Assign drivers to vehicles to track your logistics operations.'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        );
      }

      return Column(
        children: list.map((item) => _buildAssignmentCard(item)).toList(),
      );
    });
  }

  Widget _buildAssignmentCard(VehicleAssignmentModel item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.active
              ? AppColors.primaryBlue.withValues(alpha: 0.25)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Status Badge & Assigned date
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: item.active
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 3.5,
                      backgroundColor: item.active
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.active ? 'Active'.tr : 'Inactive'.tr,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: item.active
                            ? const Color(0xFF15803D)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              if (item.assignedAt != null)
                Text(
                  _formatDate(item.assignedAt!),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Driver & Vehicle Pairing Row
          Row(
            children: [
              // Driver Info Block
              Expanded(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFFFF7ED),
                      child: const Icon(Icons.person, color: Color(0xFFF97316), size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.driverName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Arrow
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: item.active ? AppColors.primaryBlue : Colors.grey.shade400,
                ),
              ),

              // Vehicle Info Block
              Expanded(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFEFF6FF),
                      child: const Icon(Icons.local_shipping, color: Color(0xFF2563EB), size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.registrationNumber.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Bottom Action: Unassign button if active
          if (item.active && item.id != null) ...[
            const Divider(height: 20, color: AppColors.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _confirmUnassign(item),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  icon: const Icon(Icons.link_off_rounded, size: 16),
                  label: Text(
                    'Unassign'.tr,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _confirmUnassign(VehicleAssignmentModel item) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.link_off_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Unassign Driver'.tr, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Are you sure you want to unassign @driverName from vehicle @registrationNumber?'.trParams({'driverName': '${item.driverName}', 'registrationNumber': '${item.registrationNumber}'}),
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('Cancel'.tr, style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              if (item.id != null) {
                assignmentController.unassign(item.id!);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Unassign'.tr),
          ),
        ],
      ),
    );
  }

  String _formatDate(String isoString) {
    try {
      final date = DateTime.parse(isoString);
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (_) {
      return isoString;
    }
  }
}
