import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/staff_controller.dart';
import 'staff_form_screen.dart';
import 'staff_detail_screen.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';

/// Search bar, status filters and the staff list.
class StaffListBody extends StatelessWidget {
  const StaffListBody({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(StaffController());
    final session = Get.find<SessionService>();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          color: Colors.white,
          child: Column(
            children: [
              TextField(
                onChanged: (val) => controller.searchText.value = val,
                decoration: InputDecoration(
                  hintText: 'Search staff by name, email, mobile...'.tr,
                  hintStyle: const TextStyle(fontSize: 13, color: AppColors.textHint),
                  prefixIcon: const Icon(Icons.search, color: AppColors.textHint, size: 20),
                  suffixIcon: Obx(
                    () => controller.searchText.value.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => controller.searchText.value = '',
                          )
                        : const SizedBox.shrink(),
                  ),
                  filled: true,
                  fillColor: AppColors.bgLight,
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
              Obx(
                () => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['ALL', 'ACTIVE', 'LEFT'].map((filter) {
                      final isSelected = controller.statusFilter.value == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text({'ALL': 'All'.tr, 'ACTIVE': 'Working'.tr, 'LEFT': 'Left'.tr}[filter] ?? filter),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                          ),
                          selected: isSelected,
                          selectedColor: AppColors.primaryBlue,
                          backgroundColor: AppColors.bgLight,
                          side: BorderSide(color: isSelected ? AppColors.primaryBlue : AppColors.border),
                          onSelected: (_) => controller.statusFilter.value = filter,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          child: Obx(() {
            OptionController.to.lists.length; // relabel when the option lists arrive
            if (controller.isLoading.value && controller.staffList.isEmpty) {
              return const Center(child: CircularProgressIndicator(color: AppColors.primaryBlue));
            }

            final list = controller.filteredStaff;
            if (list.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.badge_outlined, size: 54, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    Text(
                      'No staff found'.tr,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Try adjusting filters or add a new staff member.'.tr,
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.primaryBlue,
              onRefresh: () => controller.loadStaff(),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                itemCount: list.length,
                itemBuilder: (ctx, i) => _buildStaffCard(list[i], controller, session),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildStaffCard(StaffModel staff, StaffController controller, SessionService session) {
    final canUpdate = session.hasPermission('STAFF', 'UPDATE');
    final canDelete = session.hasPermission('STAFF', 'DELETE') && staff.staffId != session.currentStaffId.value;
    final statusColor = staff.hasLeft
        ? const Color(0xFFDC2626)
        : (staff.employmentStatus == 'ON_NOTICE' ? const Color(0xFFF59E0B) : const Color(0xFF16A34A));
    final designation = staff.designationCode == null
        ? null
        : OptionController.to.labelOf(OptionLists.designation, staff.designationCode);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: staff.staffId == null
              ? null
              : () => Get.to(() => StaffDetailScreen(staffId: staff.staffId!, preview: staff)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    staff.photoUrl != null
                        ? ClipOval(
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: ApiImage(staff.photoUrl!, fit: BoxFit.cover, fallback: _initialsAvatar(staff)),
                            ),
                          )
                        : _initialsAvatar(staff),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            staff.displayName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  OptionController.to.labelOf(
                                    OptionLists.employmentStatus,
                                    staff.employmentStatus ?? 'ACTIVE',
                                  ),
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                                ),
                              ),
                              if ((designation ?? staff.primaryRoleName) != null) ...[
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    [
                                      designation ?? staff.primaryRoleName!,
                                      if (staff.employeeCode != null) staff.employeeCode!,
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (canUpdate || canDelete)
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, size: 20, color: AppColors.textSecondary),
                        padding: EdgeInsets.zero,
                        onSelected: (val) {
                          if (val == 'edit') {
                            Get.to(() => StaffFormScreen(staff: staff));
                          } else if (val == 'delete') {
                            _confirmDelete(staff, controller);
                          }
                        },
                        itemBuilder: (ctx) => [
                          if (canUpdate)
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18, color: AppColors.textPrimary),
                                  SizedBox(width: 8),
                                  Text('Edit Staff'.tr),
                                ],
                              ),
                            ),
                          if (canDelete)
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 18, color: Color(0xFFDC2626)),
                                  SizedBox(width: 8),
                                  Text('Delete Staff'.tr, style: TextStyle(color: Color(0xFFDC2626))),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.bgLight, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            staff.fullMobile.isNotEmpty ? staff.fullMobile : '-',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          if (staff.department != null) ...[
                            const Icon(Icons.apartment_outlined, size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Text(
                              staff.department!.label,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (staff.email != null && staff.email!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.email_outlined, size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                staff.email!,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _initialsAvatar(StaffModel staff) {
    return CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFFEFF6FF),
      child: Text(
        staff.initials,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primaryBlue),
      ),
    );
  }

  void _confirmDelete(StaffModel staff, StaffController controller) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Delete Staff'.tr, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Are you sure you want to delete staff member "@displayName"? This action cannot be undone.'.trParams({
            'displayName': '${staff.displayName}',
          }),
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
              if (staff.staffId != null) {
                controller.deleteStaffMember(staff.staffId!);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('Delete'.tr),
          ),
        ],
      ),
    );
  }
}
