import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/customer/models/template_model.dart';
import 'package:cargo_setu/document_designs/design_api.dart';
import 'package:cargo_setu/document_designs/design_picker.dart';
import 'package:cargo_setu/invoice/services/invoice_api.dart';
import 'package:cargo_setu/lr/services/lr_api.dart';
import 'package:cargo_setu/lr/widgets/lr_widgets.dart' show openPdfBytes;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/quotation/services/quotation_api.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart' show iconFromName;
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The documents of the Document designs page for this company: TEMPLATE_DOC rows whose
/// meta.for (business types) is empty or has the company's type.
List<OptionItem> designDocumentsFor(List<OptionItem> all, String? businessType) => all.where((o) {
      final forList = o.meta['for'];
      if (forList is! List || forList.isEmpty || businessType == null || businessType.isEmpty) return true;
      return forList.map((e) => e.toString()).contains(businessType);
    }).toList();

/// "Document designs": the default design of every document the company makes. Tap a document
/// to pick its default; one quotation or LR can still use another design from its own screen.
class DocumentDesignsScreen extends StatelessWidget {
  const DocumentDesignsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.primary),
          title: Text('Document designs'.tr,
              style: const TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        body: const DocumentDesignsList(),
      );
}

/// The list part of [DocumentDesignsScreen], also shown on the Documents tab.
class DocumentDesignsList extends StatefulWidget {
  /// Extra widgets above the list (the Documents tab puts its shortcuts there).
  final List<Widget> header;
  const DocumentDesignsList({super.key, this.header = const []});

  @override
  State<DocumentDesignsList> createState() => _DocumentDesignsListState();
}

class _DocumentDesignsListState extends State<DocumentDesignsList> {
  final _api = DesignApi();
  List<OptionItem>? _docs;
  Map<String, TemplateModel> _defaults = {};
  String? _error;
  bool _loading = false;

  bool get _canChange => Get.find<SessionService>().hasPermission('COMPANY', 'UPDATE');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final opt = OptionController.to;
      final ok = await opt.load([OptionLists.templateDoc, OptionLists.templateStyle], force: _docs != null);
      if (!ok) throw DesignApiException(opt.error.value ?? 'Could not load options. Check your connection and try again.'.tr);
      final company = Get.isRegistered<CompanyController>() ? Get.find<CompanyController>().currentCompany.value : null;
      final docs = designDocumentsFor(opt.list(OptionLists.templateDoc), company?.businessType);
      final defaults = await _api.defaults(docs.map((d) => d.code).toList());
      if (mounted) {
        setState(() {
          _docs = docs;
          _defaults = defaults;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = DesignApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// A PDF of the company's latest document of [type] in a design, for the eye button.
  /// Only quotations, LRs and invoices; null for other types (no preview offered).
  Future<void> Function(TemplateModel)? _previewFor(String type) {
    switch (type) {
      case 'QUOTATION':
        return (t) async {
          final rows = (await QuotationApi().list(size: 1)).items;
          if (rows.isEmpty || rows.first.uuid == null) {
            AppSnackbar.info('Make a quotation first to see designs on it.'.tr);
            return;
          }
          await openPdfBytes(await QuotationApi().pdf(rows.first.uuid!, templateId: t.id), 'Design_preview.pdf');
        };
      case 'LR':
        return (t) async {
          final rows = (await LrApi().list(size: 1)).items;
          if (rows.isEmpty || rows.first.uuid == null) {
            AppSnackbar.info('Make an LR first to see designs on it.'.tr);
            return;
          }
          await openPdfBytes(await LrApi().pdf(rows.first.uuid!, templateId: t.id), 'Design_preview.pdf');
        };
      case 'INVOICE':
        return (t) async {
          final rows = (await InvoiceApi().list(size: 1)).items;
          if (rows.isEmpty || rows.first.uuid == null) {
            AppSnackbar.info('Make an invoice first to see designs on it.'.tr);
            return;
          }
          await openPdfBytes(await InvoiceApi().pdf(rows.first.uuid!, templateId: t.id), 'Design_preview.pdf');
        };
    }
    return null;
  }

  Future<void> _change(OptionItem doc) async {
    if (!_canChange) {
      AppSnackbar.info('Only the company owner or an admin can change default designs.'.tr);
      return;
    }
    final current = _defaults[doc.code];
    final choice = await pickDesign(
      context,
      docType: doc.code,
      title: doc.label,
      currentId: current?.id,
      onPreview: _previewFor(doc.code),
    );
    final picked = choice?.template;
    if (picked == null || picked.id == current?.id) return;
    try {
      await _api.setDefault(picked.id);
      clearDesignCache();
      if (mounted) setState(() => _defaults[doc.code] = picked);
      AppSnackbar.success('@doc now uses the @design design'.trParams({'doc': doc.label, 'design': designName(picked)}));
    } catch (e) {
      AppSnackbar.error(DesignApi.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = _docs;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ...widget.header,
          Text(
            'Pick the design each document uses. A single quotation or LR can still use another design from its PDF button.'.tr,
            style: const TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (_error != null && docs == null)
            Column(children: [
              Text(_error!, textAlign: TextAlign.center),
              TextButton(onPressed: _load, child: Text('Try again'.tr)),
            ])
          else if (docs == null)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(children: [
                for (var i = 0; i < docs.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: Icon(iconFromName(docs[i].icon) ?? Icons.description_outlined, color: AppColors.secondary),
                    title: Text(docs[i].label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      _defaults[docs[i].code] == null ? 'Standard design'.tr : designName(_defaults[docs[i].code]!),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    trailing: Icon(_canChange ? Icons.chevron_right : Icons.lock_outline, color: AppColors.onSurfaceVariant),
                    onTap: () => _change(docs[i]),
                  ),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}
