import 'package:cargo_setu/customer/controllers/edit_customer_controller.dart';
import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/customer/widgets/customer_contact_card.dart';
import 'package:cargo_setu/customer/widgets/customer_form_layout.dart';
import 'package:cargo_setu/customer/widgets/customer_profile_section.dart';
import 'package:cargo_setu/customer/widgets/shifting_form_section.dart';
import 'package:cargo_setu/quotation/models/quotation_model.dart';
import 'package:cargo_setu/quotation/screens/quotation_builder_screen.dart';
import 'package:cargo_setu/quotation/screens/quotation_detail_screen.dart';
import 'package:cargo_setu/quotation/screens/quotation_list_screen.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class EditCustomerScreen extends StatelessWidget {
  final CustomerModel customer;

  const EditCustomerScreen({super.key, required this.customer});

  @override
  Widget build(BuildContext context) {
    final EditCustomerController ctrl = Get.put(
      EditCustomerController(customer),
      tag: customer.uuid ?? customer.customerId?.toString() ?? 'edit',
    );

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Edit customer'.tr,
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.primary),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.onSurfaceVariant),
            onPressed: () => ctrl.loadFullCustomerDetails(),
          ),
        ],
      ),
      body: Obx(() {
        if (ctrl.isLoading.value) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primary));
        }

        return Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 110, left: 16, right: 16, top: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderCard(ctrl),
                  const SizedBox(height: 14),
                  CustomerTypeSelector(form: ctrl.profile),
                  CustomerBusinessCard(form: ctrl.profile),
                  const SizedBox(height: 14),
                  CustomerContactCard(
                    isBusiness: ctrl.profile.isBusiness,
                    firstNameCtrl: ctrl.firstNameCtrl,
                    lastNameCtrl: ctrl.lastNameCtrl,
                    mobileCode: ctrl.mobileCode,
                    mobileCtrl: ctrl.mobileCtrl,
                    altMobileCode: ctrl.altMobileCode,
                    altMobileCtrl: ctrl.altMobileCtrl,
                    emailCtrl: ctrl.emailCtrl,
                    workEmailCtrl: ctrl.workEmailCtrl,
                  ),
                  CustomerBillingCard(form: ctrl.profile),
                  CustomerAddressesCard(form: ctrl.profile),
                  if (ctrl.profile.showShifting) ...[
                    const SizedBox(height: 24),
                    ShiftingTabs(
                      shiftings: ctrl.shiftings,
                      activeIndex: ctrl.activeShiftIndex,
                      onAdd: ctrl.addShifting,
                      onSelect: ctrl.setActiveShift,
                      onRemove: ctrl.removeShifting,
                    ),
                    const SizedBox(height: 12),
                    ShiftingDetailsSection(
                      key: ObjectKey(ctrl.currentShifting),
                      shifting: ctrl.currentShifting,
                      index: ctrl.activeShiftIndex.value,
                      types: ctrl.shiftingTypesList,
                    ),
                    const SizedBox(height: 14),
                    _buildQuotationsCard(context, ctrl),
                  ],
                ],
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildBottomActionBar(ctrl),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildHeaderCard(EditCustomerController ctrl) {
    final name = ctrl.initialCustomer.fullName.trim();
    return CustomerFormHeader(
      title: name.isEmpty ? 'Customer'.tr : name,
      subtitle: 'Change any detail and tap Save. Fields marked * are required.'.tr,
      initials: name.isEmpty ? '?' : name.split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join(),
    );
  }

  /// Quotations for the open shifting. Charges and GST now live on saved quotations.
  Widget _buildQuotationsCard(BuildContext context, EditCustomerController ctrl) {
    final shiftingId = ctrl.currentShifting.shiftingId;
    final customerId = ctrl.initialCustomer.customerId;
    return CustomerFormCard(
      key: ValueKey('shifting_quotations_${ctrl.activeShiftIndex.value}'),
      icon: Icons.receipt_long,
      title: 'Quotations'.tr,
      children: [
        Text(
          shiftingId == null
              ? 'Save this shifting first, then make a quotation for it.'.tr
              : 'Charges, GST and discounts are set on the quotation. Each revision is kept.'.tr,
          style: const TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: customerId == null
                    ? null
                    : () => Get.to(() => QuotationListScreen(
                          customerId: customerId,
                          shiftingId: shiftingId,
                          title: 'Quotations'.tr,
                        )),
                icon: const Icon(Icons.list_alt, size: 18),
                label: Text('View all'.tr),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: shiftingId == null
                    ? null
                    : () async {
                        final saved = await Get.to<QuotationModel>(
                            () => QuotationBuilderScreen(shiftingId: shiftingId, quoteType: 'MOVE'));
                        if (saved?.uuid != null) Get.to(() => QuotationDetailScreen(uuid: saved!.uuid!));
                      },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                icon: const Icon(Icons.add, size: 18),
                label: Text('New quotation'.tr),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomActionBar(EditCustomerController ctrl) =>
      CustomerFormActionBar(primaryLabel: 'Save changes'.tr, busy: ctrl.isSaving, onPrimary: ctrl.updateCustomer);
}
