import 'package:cargo_setu/customer/controllers/customer_profile_form.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/location_search_field.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Customer type choice shown at the top of the create/edit forms.
/// Each type is a card with its icon and the description from the option list.
class CustomerTypeSelector extends StatelessWidget {
  final CustomerProfileForm form;
  const CustomerTypeSelector({super.key, required this.form});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final options = OptionController.to.list(OptionLists.customerType);
      return CustomerFormCard(
        icon: Icons.badge_outlined,
        title: 'Who is the customer?'.tr,
        subtitle: 'This decides which details we ask for below'.tr,
        trailing: form.customerCode == null
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(form.customerCode!,
                    style: const TextStyle(color: AppColors.primaryBlueDark, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
        children: [
          if (options.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('Loading customer types…'.tr, style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            )
          else
            for (final o in options) ...[
              _TypeCard(
                option: o,
                selected: form.customerType.value == o.code,
                onTap: () {
                  form.customerType.value = o.code;
                  if (form.shiftingOptional) form.withShifting.value = !form.isBusiness;
                },
              ),
              const SizedBox(height: 8),
            ],
          if (form.shiftingOptional) ...[
            const SizedBox(height: 4),
            Material(
              color: AppFormStyle.fill,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppFormStyle.border),
              ),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                secondary: const Icon(Icons.local_shipping_outlined, color: AppColors.secondary),
                title: Text('Add a shifting job now'.tr, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('Turn off for freight-only customers'.tr,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                value: form.withShifting.value,
                onChanged: (v) => form.withShifting.value = v,
              ),
            ),
          ],
        ],
      );
    });
  }
}

class _TypeCard extends StatelessWidget {
  final OptionItem option;
  final bool selected;
  final VoidCallback onTap;
  const _TypeCard({required this.option, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryBlueLight : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? AppColors.primaryBlue : AppFormStyle.border, width: selected ? 1.6 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primaryBlue : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconFromName(option.icon) ?? Icons.person_outline,
                    size: 20, color: selected ? Colors.white : AppColors.secondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(option.label,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? AppColors.primaryBlueDark : AppColors.textPrimary,
                        )),
                    if ((option.description ?? '').isNotEmpty)
                      Text(option.description!,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.3)),
                  ],
                ),
              ),
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: selected ? AppColors.primaryBlue : AppFormStyle.hint),
            ],
          ),
        ),
      ),
    );
  }
}

/// Business name, GSTIN and PAN. Shown for business-type customers.
class CustomerBusinessCard extends StatelessWidget {
  final CustomerProfileForm form;
  const CustomerBusinessCard({super.key, required this.form});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!form.isBusiness) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: CustomerFormCard(
          icon: Icons.business_rounded,
          title: 'Business details'.tr,
          subtitle: 'Printed on quotations, LRs and GST invoices'.tr,
          children: [
            CustomerInput(
              label: 'Business / legal name *'.tr,
              controller: form.legalNameCtrl,
              errorText: form.legalNameError.value,
              icon: Icons.storefront_outlined,
              hintText: 'e.g. Sharma Traders Pvt Ltd'.tr,
              helperText: 'Write it exactly as on the GST certificate.'.tr,
            ),
            const SizedBox(height: 14),
            CustomerInput(
              label: 'GSTIN',
              optional: true,
              controller: form.gstinCtrl,
              errorText: form.gstinError.value,
              icon: Icons.receipt_outlined,
              hintText: '15 characters, e.g. 24ABCDE1234F1Z5'.tr,
              helperText: 'Leave empty if the customer is not GST registered. PAN fills in from it.'.tr,
              upperCase: true,
              maxLength: 15,
              onChanged: form.onGstinChanged,
            ),
            const SizedBox(height: 14),
            CustomerInput(
              label: 'PAN',
              optional: true,
              controller: form.panCtrl,
              errorText: form.panError.value,
              icon: Icons.credit_card_outlined,
              hintText: '10 characters, e.g. ABCDE1234F'.tr,
              upperCase: true,
              maxLength: 10,
            ),
          ],
        ),
      );
    });
  }
}

/// Billing address, terms, roles, tags and notes.
class CustomerBillingCard extends StatelessWidget {
  final CustomerProfileForm form;
  const CustomerBillingCard({super.key, required this.form});

  @override
  Widget build(BuildContext context) {
    final options = OptionController.to;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Obx(() => CustomerFormCard(
            icon: Icons.receipt_long_outlined,
            title: 'Billing address & terms'.tr,
            subtitle: 'Used on invoices. State decides CGST+SGST or IGST.'.tr,
            children: [
              CustomerInput(
                label: 'Billing address'.tr,
                optional: true,
                controller: form.billingAddressCtrl,
                icon: Icons.home_work_outlined,
                hintText: 'House / office no., street, area'.tr,
                maxLines: 2,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: LocationSearchField(
                      label: 'City'.tr,
                      controller: form.billingCityCtrl,
                      kind: PlaceKind.city,
                      hintText: 'Search city'.tr,
                      onSelected: (s) {
                        final match = _indianState(s.state);
                        if (match != null) form.billingState.value = match;
                        final pin = s.postcode ?? '';
                        if (form.billingPincodeCtrl.text.isEmpty && RegExp(r'^\d{6}$').hasMatch(pin)) {
                          form.billingPincodeCtrl.text = pin;
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: CustomerInput(
                      label: 'Pincode'.tr,
                      controller: form.billingPincodeCtrl,
                      errorText: form.pincodeError.value,
                      hintText: '6 digits'.tr,
                      digitsOnly: true,
                      maxLength: 6,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              OptionDropdown(
                label: 'State'.tr,
                options: options.list(OptionLists.indianState),
                value: form.billingState.value,
                valueIsLabel: true,
                icon: Icons.map_outlined,
                hint: 'Select state'.tr,
                helperText: 'Same state as your company = CGST + SGST; other state = IGST.'.tr,
                onChanged: (v) => form.billingState.value = v,
              ),
              if (form.isBusiness) ...[
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: CustomerInput(
                        label: 'Credit days'.tr,
                        controller: form.creditDaysCtrl,
                        icon: Icons.schedule_outlined,
                        hintText: 'e.g. 30',
                        digitsOnly: true,
                        maxLength: 3,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomerInput(
                        label: 'Credit limit (₹)'.tr,
                        controller: form.creditLimitCtrl,
                        icon: Icons.account_balance_wallet_outlined,
                        hintText: 'e.g. 50000',
                        digitsOnly: true,
                        maxLength: 10,
                      ),
                    ),
                  ],
                ),
                AppFieldFooter(helperText: 'Days allowed to pay after the invoice, and the most they may owe.'.tr),
              ],
              if (form.hasFreightModule) ...[
                const SizedBox(height: 14),
                OptionDropdown(
                  label: 'Default LR payment'.tr,
                  options: options.list(OptionLists.lrPaymentTerm),
                  value: form.paymentTerm.value,
                  icon: Icons.payments_outlined,
                  hint: 'Who usually pays the freight'.tr,
                  onChanged: (v) => form.paymentTerm.value = v,
                ),
                const SizedBox(height: 14),
                AppFieldLabel('Party role'.tr, optional: true),
                OptionChips(
                  options: form.roleOptions,
                  selected: form.roles.toList(),
                  onToggle: (c) => form.toggle(form.roles, c),
                ),
              ],
              const SizedBox(height: 14),
              OptionDropdown(
                label: 'Message language'.tr,
                options: options.list(OptionLists.appLanguage),
                value: form.language.value,
                icon: Icons.translate,
                hint: 'Language for WhatsApp, SMS and email to this customer'.tr,
                onChanged: (v) => form.language.value = v,
              ),
              const SizedBox(height: 14),
              AppFieldLabel('Tags'.tr, optional: true),
              OptionChips(
                options: options.list(OptionLists.customerTag),
                selected: form.tags.toList(),
                onToggle: (c) => form.toggle(form.tags, c),
              ),
              AppFieldFooter(helperText: 'Tags help you filter customers later.'.tr),
              const SizedBox(height: 14),
              CustomerInput(
                label: 'Notes'.tr,
                optional: true,
                controller: form.notesCtrl,
                icon: Icons.sticky_note_2_outlined,
                hintText: 'Anything your team should know'.tr,
                maxLines: 3,
              ),
            ],
          )),
    );
  }

  static String? _indianState(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final o in OptionController.to.list(OptionLists.indianState)) {
      if (o.label.toLowerCase() == n) return o.label;
    }
    return null;
  }
}

/// Branch / delivery addresses, each optionally with its own GSTIN. Business customers only.
class CustomerAddressesCard extends StatelessWidget {
  final CustomerProfileForm form;
  const CustomerAddressesCard({super.key, required this.form});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!form.isBusiness) return const SizedBox.shrink();
      final states = OptionController.to.list(OptionLists.indianState);
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: CustomerFormCard(
          icon: Icons.location_city_outlined,
          title: 'Branch / delivery addresses'.tr,
          subtitle: 'Other offices, godowns or delivery points'.tr,
          trailing: TextButton.icon(
            onPressed: form.addAddress,
            icon: const Icon(Icons.add, size: 18),
            label: Text('Add'.tr),
          ),
          children: [
            if (form.addresses.isEmpty)
              const AppInfoNote('No extra addresses yet. Tap "Add" for a branch, godown or delivery point. '
                  'Each can have its own GSTIN.'),
            for (var i = 0; i < form.addresses.length; i++) _addressTile(form, i, states),
          ],
        ),
      );
    });
  }

  Widget _addressTile(CustomerProfileForm form, int i, List<OptionItem> states) {
    final a = form.addresses[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppFormStyle.fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppFormStyle.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: CustomerInput(
                  label: 'Address @v name'.trParams({'v': '${i + 1}'}),
                  controller: a.labelCtrl,
                  icon: Icons.label_outline,
                  hintText: 'e.g. Surat branch'.tr,
                ),
              ),
              IconButton(
                onPressed: () => form.removeAddress(i),
                icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                tooltip: 'Remove address'.tr,
              ),
            ],
          ),
          const SizedBox(height: 10),
          CustomerInput(
            label: 'Address *'.tr,
            controller: a.addressCtrl,
            maxLines: 2,
            icon: Icons.home_work_outlined,
            hintText: 'Building, street, area'.tr,
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: LocationSearchField(
                  label: 'City'.tr,
                  controller: a.cityCtrl,
                  kind: PlaceKind.city,
                  hintText: 'Search city'.tr,
                  onSelected: (s) {
                    final match = CustomerBillingCard._indianState(s.state);
                    if (match != null) a.state.value = match;
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: CustomerInput(
                    label: 'Pincode'.tr, controller: a.pincodeCtrl, hintText: '6 digits'.tr, digitsOnly: true, maxLength: 6),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Obx(() => OptionDropdown(
                label: 'State'.tr,
                options: states,
                value: a.state.value,
                valueIsLabel: true,
                icon: Icons.map_outlined,
                hint: 'Select state'.tr,
                onChanged: (v) => a.state.value = v,
              )),
          const SizedBox(height: 8),
          CustomerInput(
            label: 'GSTIN of this branch'.tr,
            optional: true,
            controller: a.gstinCtrl,
            icon: Icons.receipt_outlined,
            hintText: '15 characters'.tr,
            upperCase: true,
            maxLength: 15,
          ),
          const SizedBox(height: 8),
          CustomerInput(
            label: 'Contact person'.tr,
            optional: true,
            controller: a.contactPersonCtrl,
            icon: Icons.person_outline,
            hintText: 'Who to call at this address'.tr,
          ),
          const SizedBox(height: 8),
          PhoneInput(label: 'Contact number'.tr, optional: true, code: a.contactCode, controller: a.contactNoCtrl),
          const SizedBox(height: 8),
          Obx(() => Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: Text('Default billing'.tr, style: TextStyle(fontSize: 12)),
                    selected: a.defaultBilling.value,
                    onSelected: (v) {
                      for (final other in form.addresses) {
                        other.defaultBilling.value = false;
                      }
                      a.defaultBilling.value = v;
                    },
                  ),
                  FilterChip(
                    label: Text('Default delivery'.tr, style: TextStyle(fontSize: 12)),
                    selected: a.defaultDelivery.value,
                    onSelected: (v) {
                      for (final other in form.addresses) {
                        other.defaultDelivery.value = false;
                      }
                      a.defaultDelivery.value = v;
                    },
                  ),
                ],
              )),
        ],
      ),
    );
  }
}
