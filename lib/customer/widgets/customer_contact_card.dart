import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Name, phones and emails of the customer (or of the contact person for a business).
class CustomerContactCard extends StatelessWidget {
  final bool isBusiness;
  final TextEditingController firstNameCtrl;
  final TextEditingController lastNameCtrl;
  final RxString mobileCode;
  final TextEditingController mobileCtrl;
  final RxString altMobileCode;
  final TextEditingController altMobileCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController workEmailCtrl;
  final RxString? firstNameError;
  final RxString? lastNameError;
  final RxString? mobileError;
  final Widget? trailing;

  const CustomerContactCard({
    super.key,
    required this.isBusiness,
    required this.firstNameCtrl,
    required this.lastNameCtrl,
    required this.mobileCode,
    required this.mobileCtrl,
    required this.altMobileCode,
    required this.altMobileCtrl,
    required this.emailCtrl,
    required this.workEmailCtrl,
    this.firstNameError,
    this.lastNameError,
    this.mobileError,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    // Obx needs an observable to read, so missing error holders get an empty one.
    final firstErr = firstNameError ?? ''.obs;
    final lastErr = lastNameError ?? ''.obs;
    return CustomerFormCard(
      icon: isBusiness ? Icons.contact_phone_outlined : Icons.person_outline_rounded,
      title: isBusiness ? 'Contact person' : 'Customer details',
      subtitle: isBusiness
          ? 'The person we call about bookings and payments'
          : 'Name and phone number of the person moving',
      trailing: trailing,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Obx(() => CustomerInput(
                    label: isBusiness ? 'First name' : 'First name *',
                    controller: firstNameCtrl,
                    errorText: firstErr.value,
                    hintText: 'e.g. Rahul',
                  )),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Obx(() => CustomerInput(
                    label: 'Last name',
                    controller: lastNameCtrl,
                    errorText: lastErr.value,
                    hintText: 'e.g. Sharma',
                  )),
            ),
          ],
        ),
        const SizedBox(height: 14),
        PhoneInput(
          label: 'Mobile number *',
          code: mobileCode,
          controller: mobileCtrl,
          error: mobileError,
          helperText: 'Quotations and updates are sent to this number on WhatsApp/SMS.',
        ),
        const SizedBox(height: 14),
        PhoneInput(
          label: 'Alternate mobile',
          optional: true,
          code: altMobileCode,
          controller: altMobileCtrl,
          hintText: 'Another number to reach them',
        ),
        const SizedBox(height: 14),
        CustomerInput(
          label: 'Email',
          optional: true,
          controller: emailCtrl,
          icon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          hintText: 'name@example.com',
        ),
        const SizedBox(height: 14),
        CustomerInput(
          label: 'Work email',
          optional: true,
          controller: workEmailCtrl,
          icon: Icons.work_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          hintText: 'office@company.com',
        ),
      ],
    );
  }
}
