import 'package:cargo_setu/customer/controllers/customer_profile_form.dart';
import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Customer type choice shown at the top of the create/edit forms.
class CustomerTypeSelector extends StatelessWidget {
  final CustomerProfileForm form;
  const CustomerTypeSelector({super.key, required this.form});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final options = OptionController.to.list(OptionLists.customerType);
      return CustomerFormCard(
        icon: Icons.badge_outlined,
        title: 'Customer Type',
        trailing: form.customerCode == null
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(form.customerCode!,
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
        children: [
          if (options.isEmpty)
            const Text('Loading…', style: TextStyle(color: AppColors.onSurfaceVariant))
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final o in options)
                  ChoiceChip(
                    label: Text(o.label),
                    selected: form.customerType.value == o.code,
                    onSelected: (_) {
                      form.customerType.value = o.code;
                      if (form.shiftingOptional) form.withShifting.value = !form.isBusiness;
                    },
                    selectedColor: AppColors.primary.withValues(alpha: 0.15),
                  ),
              ],
            ),
          if (form.shiftingOptional) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Add a shifting job', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Turn off for freight-only customers'),
              value: form.withShifting.value,
              onChanged: (v) => form.withShifting.value = v,
            ),
          ],
        ],
      );
    });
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
        padding: const EdgeInsets.only(top: 16),
        child: CustomerFormCard(
          icon: Icons.business,
          title: 'Business Details',
          children: [
            CustomerInput(
              label: 'Business / legal name *',
              controller: form.legalNameCtrl,
              errorText: form.legalNameError.value,
              hintText: 'As on GST certificate',
            ),
            const SizedBox(height: 12),
            CustomerInput(
              label: 'GSTIN (optional)',
              controller: form.gstinCtrl,
              errorText: form.gstinError.value,
              hintText: '24ABCDE1234F1Z5',
              upperCase: true,
              maxLength: 15,
              onChanged: form.onGstinChanged,
            ),
            const SizedBox(height: 12),
            CustomerInput(
              label: 'PAN',
              controller: form.panCtrl,
              errorText: form.panError.value,
              hintText: 'Filled from GSTIN',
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
      padding: const EdgeInsets.only(top: 16),
      child: Obx(() => CustomerFormCard(
            icon: Icons.receipt_long_outlined,
            title: 'Billing & Terms',
            children: [
              CustomerInput(
                label: 'Billing address',
                controller: form.billingAddressCtrl,
                hintText: 'Printed on invoices',
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: CustomerInput(label: 'City', controller: form.billingCityCtrl)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomerInput(
                      label: 'Pincode',
                      controller: form.billingPincodeCtrl,
                      errorText: form.pincodeError.value,
                      digitsOnly: true,
                      maxLength: 6,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OptionDropdown(
                label: 'State (decides CGST+SGST or IGST)',
                options: options.list(OptionLists.indianState),
                value: form.billingState.value,
                valueIsLabel: true,
                onChanged: (v) => form.billingState.value = v,
              ),
              if (form.isBusiness) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: CustomerInput(
                        label: 'Credit days',
                        controller: form.creditDaysCtrl,
                        digitsOnly: true,
                        maxLength: 3,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomerInput(
                        label: 'Credit limit (₹)',
                        controller: form.creditLimitCtrl,
                        digitsOnly: true,
                        maxLength: 10,
                      ),
                    ),
                  ],
                ),
              ],
              if (form.hasFreightModule) ...[
                const SizedBox(height: 12),
                OptionDropdown(
                  label: 'Default LR payment',
                  options: options.list(OptionLists.lrPaymentTerm),
                  value: form.paymentTerm.value,
                  onChanged: (v) => form.paymentTerm.value = v,
                ),
                const SizedBox(height: 12),
                const _SubLabel('Party role'),
                OptionChips(
                  options: form.roleOptions,
                  selected: form.roles.toList(),
                  onToggle: (c) => form.toggle(form.roles, c),
                ),
              ],
              const SizedBox(height: 12),
              const _SubLabel('Tags'),
              OptionChips(
                options: options.list(OptionLists.customerTag),
                selected: form.tags.toList(),
                onToggle: (c) => form.toggle(form.tags, c),
              ),
              const SizedBox(height: 12),
              CustomerInput(label: 'Notes', controller: form.notesCtrl, maxLines: 2),
            ],
          )),
    );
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
        padding: const EdgeInsets.only(top: 16),
        child: CustomerFormCard(
          icon: Icons.location_city_outlined,
          title: 'Branch Addresses',
          trailing: TextButton.icon(
            onPressed: form.addAddress,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add'),
          ),
          children: [
            if (form.addresses.isEmpty)
              const Text(
                'Add branches, godowns or delivery points. Each can have its own GSTIN.',
                style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12.5),
              ),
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
        color: AppColors.surfaceContainerLow.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceContainerHigh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: CustomerInput(label: 'Label', controller: a.labelCtrl, hintText: 'e.g. Surat branch')),
              IconButton(
                onPressed: () => form.removeAddress(i),
                icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                tooltip: 'Remove address',
              ),
            ],
          ),
          const SizedBox(height: 8),
          CustomerInput(label: 'Address *', controller: a.addressCtrl, maxLines: 2),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: CustomerInput(label: 'City', controller: a.cityCtrl)),
              const SizedBox(width: 8),
              Expanded(child: CustomerInput(label: 'Pincode', controller: a.pincodeCtrl, digitsOnly: true, maxLength: 6)),
            ],
          ),
          const SizedBox(height: 8),
          Obx(() => OptionDropdown(
                label: 'State',
                options: states,
                value: a.state.value,
                valueIsLabel: true,
                onChanged: (v) => a.state.value = v,
              )),
          const SizedBox(height: 8),
          CustomerInput(label: 'GSTIN of this branch', controller: a.gstinCtrl, upperCase: true, maxLength: 15),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: CustomerInput(label: 'Contact person', controller: a.contactPersonCtrl)),
              const SizedBox(width: 8),
              Expanded(child: CustomerInput(label: 'Contact no', controller: a.contactNoCtrl, digitsOnly: true, maxLength: 10)),
            ],
          ),
          Obx(() => Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Default billing', style: TextStyle(fontSize: 12)),
                    selected: a.defaultBilling.value,
                    onSelected: (v) {
                      for (final other in form.addresses) {
                        other.defaultBilling.value = false;
                      }
                      a.defaultBilling.value = v;
                    },
                  ),
                  FilterChip(
                    label: const Text('Default delivery', style: TextStyle(fontSize: 12)),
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

/// Floors, lift, pincodes, states and survey date of one shifting leg.
class ShiftingAddressDetails extends StatelessWidget {
  final CustomerShiftingItem shifting;
  const ShiftingAddressDetails({super.key, required this.shifting});

  @override
  Widget build(BuildContext context) {
    final states = OptionController.to.list(OptionLists.indianState);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Floor, lift & pincode (for survey and quotation)',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
        children: [
          _side('From', shifting.fromFloorCtrl, shifting.fromLift, shifting.fromPincodeCtrl, shifting.fromState, states),
          const SizedBox(height: 12),
          _side('To', shifting.toFloorCtrl, shifting.toLift, shifting.toPincodeCtrl, shifting.toState, states),
          const SizedBox(height: 12),
          Obx(() {
            final d = shifting.surveyDate.value;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_note_outlined, color: AppColors.secondary),
              title: const Text('Survey date', style: TextStyle(fontSize: 13)),
              subtitle: Text(d == null ? 'Not set' : '${d.day}/${d.month}/${d.year}'),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: d ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) shifting.surveyDate.value = picked;
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _side(String title, TextEditingController floor, RxBool lift, TextEditingController pin, RxnString state,
      List<OptionItem> states) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubLabel(title),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: CustomerInput(label: 'Floor', controller: floor, digitsOnly: true, maxLength: 3)),
            const SizedBox(width: 8),
            Expanded(child: CustomerInput(label: 'Pincode', controller: pin, digitsOnly: true, maxLength: 6)),
            const SizedBox(width: 4),
            Obx(() => Column(
                  children: [
                    const Text('Lift', style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                    Switch(value: lift.value, onChanged: (v) => lift.value = v),
                  ],
                )),
          ],
        ),
        const SizedBox(height: 8),
        Obx(() => OptionDropdown(
              label: 'State',
              options: states,
              value: state.value,
              valueIsLabel: true,
              onChanged: (v) => state.value = v,
            )),
      ],
    );
  }
}

class _SubLabel extends StatelessWidget {
  final String text;
  const _SubLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}
