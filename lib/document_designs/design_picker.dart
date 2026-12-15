import 'package:cargo_setu/customer/models/template_model.dart';
import 'package:cargo_setu/document_designs/design_api.dart';
import 'package:cargo_setu/lr/widgets/lr_widgets.dart' show openPdfBytes;
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// What was picked in [pickDesign]: a design, or (template null) "the company's default design".
class DesignChoice {
  final TemplateModel? template;
  const DesignChoice(this.template);
  bool get isCompanyDefault => template == null;
}

/// Opens a sheet with the designs of [docType] and returns the one tapped (null when closed).
///
/// [currentId] is ticked; null means the document follows the company default. With
/// [offerCompanyDefault] the first row is "Company default", for documents that have their own
/// design. [onPreview] adds an eye button that shows a design without picking it.
Future<DesignChoice?> pickDesign(
  BuildContext context, {
  required String docType,
  required String title,
  int? currentId,
  bool offerCompanyDefault = false,
  Future<void> Function(TemplateModel design)? onPreview,
}) {
  return showModalBottomSheet<DesignChoice>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _DesignSheet(
      docType: docType,
      title: title,
      currentId: currentId,
      offerCompanyDefault: offerCompanyDefault,
      onPreview: onPreview,
    ),
  );
}

class _DesignSheet extends StatefulWidget {
  final String docType;
  final String title;
  final int? currentId;
  final bool offerCompanyDefault;
  final Future<void> Function(TemplateModel design)? onPreview;

  const _DesignSheet({
    required this.docType,
    required this.title,
    required this.currentId,
    required this.offerCompanyDefault,
    required this.onPreview,
  });

  @override
  State<_DesignSheet> createState() => _DesignSheetState();
}

class _DesignSheetState extends State<_DesignSheet> {
  List<TemplateModel>? _designs;
  String? _error;
  int? _previewing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      await OptionController.to.load([OptionLists.templateStyle]);
      final list = await DesignApi().designs(widget.docType);
      if (mounted) setState(() => _designs = list);
    } catch (e) {
      if (mounted) setState(() => _error = DesignApi.messageOf(e));
    }
  }

  Future<void> _preview(TemplateModel t) async {
    setState(() => _previewing = t.id);
    try {
      await widget.onPreview!(t);
    } catch (e) {
      AppSnackbar.error(DesignApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _previewing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final designs = _designs;
    final companyDefault = designs?.firstWhereOrNull((t) => t.isFavoriteTemplate);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
              child: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                widget.onPreview != null
                    ? 'Tap a design to use it. Tap the eye to see it first.'.tr
                    : 'Tap a design to use it.'.tr,
                style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton(onPressed: _load, child: Text('Try again'.tr)),
                ]),
              )
            else if (designs == null)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (designs.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text('No designs yet for this document.'.tr, textAlign: TextAlign.center),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 12),
                  children: [
                    if (widget.offerCompanyDefault)
                      _row(
                        selected: widget.currentId == null,
                        title: 'Company default'.tr,
                        subtitle: companyDefault == null
                            ? null
                            : 'Now: @name'.trParams({'name': designName(companyDefault)}),
                        onTap: () => Navigator.of(context).pop(const DesignChoice(null)),
                      ),
                    for (final t in designs)
                      _row(
                        selected: widget.offerCompanyDefault
                            ? widget.currentId == t.id
                            : (widget.currentId ?? companyDefault?.id) == t.id,
                        title: designName(t),
                        subtitle: designDescription(t),
                        isDefault: t.isFavoriteTemplate,
                        onTap: () => Navigator.of(context).pop(DesignChoice(t)),
                        onPreview: widget.onPreview == null ? null : () => _preview(t),
                        previewing: _previewing == t.id,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row({
    required bool selected,
    required String title,
    String? subtitle,
    bool isDefault = false,
    required VoidCallback onTap,
    VoidCallback? onPreview,
    bool previewing = false,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: selected ? AppColors.secondary : AppColors.onSurfaceVariant),
      title: Row(children: [
        Flexible(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
        if (isDefault) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: const Color(0xFFD0E3FB), borderRadius: BorderRadius.circular(10)),
            child: Text('Default'.tr, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ]),
      subtitle: subtitle == null || subtitle.isEmpty ? null : Text(subtitle, style: const TextStyle(fontSize: 12.5)),
      trailing: onPreview == null
          ? null
          : previewing
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
              : IconButton(
                  tooltip: 'Preview'.tr,
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: _previewing == null ? onPreview : null,
                ),
    );
  }
}

/// "Design: Modern · Change" line for a document screen or sheet.
class DesignLine extends StatelessWidget {
  final String name;
  final VoidCallback? onChange;
  const DesignLine({super.key, required this.name, this.onChange});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.palette_outlined, color: AppColors.secondary),
        title: Text('Design'.tr, style: const TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
        subtitle: Text(name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
        trailing: TextButton(onPressed: onChange, child: Text('Change'.tr)),
        onTap: onChange,
      );
}

/// Designs per document type, kept for the session so "Design:" lines need one call per type.
final Map<String, List<TemplateModel>> _designCache = {};

/// Forgets the cached designs (after the company default changed).
void clearDesignCache() => _designCache.clear();

/// What a document's "Design:" line says: its own design, else "Company default (Modern)".
Future<String> designLabelFor(String docType, int? templateId) async {
  await OptionController.to.load([OptionLists.templateStyle]);
  final list = _designCache[docType] ??= await DesignApi().designs(docType);
  if (templateId != null) {
    final own = list.firstWhereOrNull((t) => t.id == templateId);
    if (own != null) return designName(own);
  }
  final def = list.firstWhereOrNull((t) => t.isFavoriteTemplate);
  return def == null ? 'Company default'.tr : 'Company default (@name)'.trParams({'name': designName(def)});
}

/// "Choose design" on one document: opens the picker (the eye shows this document's PDF in that
/// design), then saves the pick with [save] (null = back to the company default).
/// Returns true when the design changed. Errors from [save] are thrown to the caller.
Future<bool> chooseDocumentDesign(
  BuildContext context, {
  required String docType,
  required int? currentId,
  required String fileName,
  required Future<List<int>> Function(int templateId) pdfIn,
  required Future<void> Function(int? templateId) save,
}) async {
  final choice = await pickDesign(
    context,
    docType: docType,
    title: 'Choose design'.tr,
    currentId: currentId,
    offerCompanyDefault: true,
    onPreview: (t) async => openPdfBytes(await pdfIn(t.id), fileName),
  );
  if (choice == null || choice.template?.id == currentId) return false;
  await save(choice.template?.id);
  AppSnackbar.success('Design saved'.tr);
  return true;
}
