import 'dart:io';

import 'package:cargo_setu/l10n/hi.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every literal 'text'.tr in the translated screens needs a Hindi entry in lib/l10n/hi.dart.
void main() {
  const files = [
    'lib/widgets/app_drawer.dart',
    'lib/widgets/settings_screen.dart',
    'lib/dashboard/main_dashboard_screen.dart',
    'lib/dashboard/dashboard.dart',
    'lib/profile/profile_screen.dart',
    'lib/auth/login_screen.dart',
    'lib/l10n/language_picker.dart',
    'lib/company/widgets/company_form_widget.dart',
    'lib/quotation/screens/quotation_builder_screen.dart',
    'lib/lr/screens/lr_form_screen.dart',
    'lib/lr/screens/lr_detail_screen.dart',
    'lib/packing_list/screens/create_packing_list_screen.dart',
    'lib/lr/screens/pod_screen.dart',
    'lib/lr/screens/delivery_receipt_screen.dart',
    'lib/documents/linked_documents.dart',
    'lib/voucher/screens/voucher_list_screen.dart',
    'lib/voucher/screens/voucher_form_screen.dart',
    'lib/voucher/screens/voucher_detail_screen.dart',
    'lib/invoice/screens/invoice_list_screen.dart',
    'lib/invoice/screens/new_invoice.dart',
    'lib/invoice/screens/invoice_detail_screen.dart',
    'lib/invoice/screens/invoice_editor_screen.dart',
    'lib/quotation/screens/quotation_detail_screen.dart',
    'lib/lr/screens/challan_detail_screen.dart',
    'lib/lr/screens/challan_form_screen.dart',
    'lib/lr/screens/hire_slip_screen.dart',
    'lib/movedocs/screens/move_documents_screen.dart',
    'lib/movedocs/screens/goods_declaration_form_screen.dart',
    'lib/movedocs/screens/goods_declaration_screen.dart',
    'lib/movedocs/screens/vehicle_report_form_screen.dart',
    'lib/movedocs/screens/vehicle_report_screen.dart',
    'lib/lr/screens/trip_sheet_screen.dart',
  ];
  final literal = RegExp(r"""(['"])((?:(?!\1)[^\\]|\\.)+)\1\.tr(?:Params)?\b""");

  test('translated screens have Hindi for every .tr text', () {
    final missing = <String>{};
    for (final f in files) {
      for (final m in literal.allMatches(File(f).readAsStringSync())) {
        final key = m.group(2)!.replaceAll(r'\n', '\n').replaceAll(r"\'", "'");
        if (!hi.containsKey(key)) missing.add('$f: $key');
      }
    }
    expect(missing, isEmpty, reason: 'Add these to lib/l10n/hi.dart');
  });
}
