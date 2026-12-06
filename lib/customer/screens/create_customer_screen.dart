import 'package:cargo_setu/customer/controllers/create_customer_controller.dart';
import 'package:cargo_setu/customer/widgets/customer_contact_card.dart';
import 'package:cargo_setu/customer/widgets/customer_form_layout.dart';
import 'package:cargo_setu/customer/widgets/customer_profile_section.dart';
import 'package:cargo_setu/customer/widgets/shifting_form_section.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// New customer form: who they are, how to reach them, billing, and (for packers & movers)
/// the shifting job with pickup and drop addresses.
class CreateCustomerScreen extends StatelessWidget {
  const CreateCustomerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final CreateCustomerController ctrl = Get.put(CreateCustomerController());

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          'New customer',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CustomerFormHeader(
                title: 'Add a new customer',
                subtitle: 'Fill the sections below. Fields marked * are required, the rest can be added later.',
              ),
              const SizedBox(height: 14),
              CustomerTypeSelector(form: ctrl.profile),
              CustomerBusinessCard(form: ctrl.profile),
              const SizedBox(height: 14),
              Obx(() => CustomerContactCard(
                    isBusiness: ctrl.profile.isBusiness,
                    firstNameCtrl: ctrl.firstNameCtrl,
                    lastNameCtrl: ctrl.lastNameCtrl,
                    mobileCode: ctrl.mobileCode,
                    mobileCtrl: ctrl.mobileCtrl,
                    altMobileCode: ctrl.altMobileCode,
                    altMobileCtrl: ctrl.altMobileCtrl,
                    emailCtrl: ctrl.emailCtrl,
                    workEmailCtrl: ctrl.workEmailCtrl,
                    firstNameError: ctrl.firstNameError,
                    lastNameError: ctrl.lastNameError,
                    mobileError: ctrl.mobileError,
                  )),
              CustomerBillingCard(form: ctrl.profile),
              CustomerAddressesCard(form: ctrl.profile),
              // Shifting job: shown for packers & movers; optional when the company does both.
              Obx(() => !ctrl.profile.showShifting
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                        const AppInfoNote(
                          'Charges, GST and discounts go on the quotation. After saving, open the customer and '
                          'tap "New quotation".',
                          icon: Icons.receipt_long_outlined,
                        ),
                      ],
                    )),
            ],
          ),
        ),
      ),
      bottomNavigationBar: CustomerFormActionBar(
        primaryLabel: 'Save customer',
        busy: ctrl.isLoading,
        onPrimary: ctrl.createCustomer,
      ),
    );
  }
}
