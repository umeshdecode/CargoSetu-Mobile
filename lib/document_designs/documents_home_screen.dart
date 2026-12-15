import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/document_designs/document_designs_screen.dart';
import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The Documents tab: shortcuts to the main documents, then the default design of each document.
class DocumentsHomeScreen extends StatelessWidget {
  const DocumentsHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: Text('Documents'.tr,
            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 18, fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 0.5),
        ),
      ),
      body: DocumentDesignsList(header: [
        Obx(() {
          final company = Get.isRegistered<CompanyController>() ? Get.find<CompanyController>().currentCompany.value : null;
          bool has(String m) => company == null || company.hasModule(m);
          final links = <Widget>[
            if (has('SURVEY_QUOTATION') || has('FREIGHT_QUOTATION'))
              _Shortcut(Icons.calculate_outlined, 'Quotations'.tr, AppRoutes.quotations),
            if (has('LR')) _Shortcut(Icons.description_outlined, 'LR Copies'.tr, AppRoutes.lrs),
            if (has('INVOICE')) _Shortcut(Icons.receipt_long_outlined, 'Invoices'.tr, AppRoutes.invoices),
            if (has('PACKING_LIST')) _Shortcut(Icons.inventory_2_outlined, 'Packing Lists'.tr, AppRoutes.packingList),
          ];
          return Wrap(spacing: 8, runSpacing: 8, children: links);
        }),
        const SizedBox(height: 20),
        Text('Document designs'.tr,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
        const SizedBox(height: 4),
      ]),
    );
  }
}

class _Shortcut extends StatelessWidget {
  final IconData icon;
  final String label;
  final String route;
  const _Shortcut(this.icon, this.label, this.route);

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: Icon(icon, size: 18, color: AppColors.secondary),
        label: Text(label),
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        onPressed: () => Get.toNamed(route),
      );
}
