import 'package:cargo_setu/customer/services/template_service.dart';
import 'package:cargo_setu/customer/widgets/customer_form_fields.dart';
import 'package:cargo_setu/movedocs/screens/move_documents_screen.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/open_file.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/packing_list/controllers/packing_list_controller.dart';
import 'package:cargo_setu/packing_list/models/packing_item_model.dart';
import 'package:cargo_setu/quotation/screens/template_preview_screen.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Downloads the box label sheet (one sticker per package) and opens it.
Future<void> openBoxLabels(int shiftingId) async {
  final service = TemplateService();
  AppSnackbar.info('Preparing box labels...'.tr);
  try {
    final bytes = await service.downloadBoxLabelsPdf(shiftingId);
    if (bytes == null) {
      AppSnackbar.error('Box labels could not be made. Please try again.'.tr);
      return;
    }
    final path = await service.savePdfToFile(bytes: bytes, fileName: 'Box_labels_$shiftingId.pdf');
    if (path == null) return;
    final opened = await openSavedFile(path);
    if (opened != OpenFileResult.opened) {
      AppSnackbar.info(openFileProblem(opened, path), title: 'Saved to device'.tr);
    }
  } catch (e) {
    AppSnackbar.error(ApiRequest.formatDocumentErrorMessage(e, docTitle: 'Box labels'.tr));
  }
}

class CreatePackingListScreen extends StatelessWidget {
  const CreatePackingListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<PackingListController>();
    final shifting = controller.selectedShifting.value;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Packaging List'.tr,
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (shifting != null)
              Text(
                '${shifting.customerName} • ${shifting.routeSummary}',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        actions: [
          if (shifting != null)
            IconButton(
              icon: const Icon(Icons.assignment_outlined, color: AppColors.primaryBlue),
              tooltip: 'Move documents'.tr,
              onPressed: () async {
                final submitted = await Get.to<bool>(() => MoveDocumentsScreen(
                      shiftingId: shifting.shiftingId,
                      customerName: shifting.customerName,
                      customerPhone: shifting.customerMobileNo,
                      route: shifting.routeSummary,
                    ));
                if (submitted == true) controller.fetchPackingItems(shifting.shiftingId);
              },
            ),
          if (shifting != null)
            IconButton(
              icon: const Icon(Icons.sell_outlined, color: AppColors.primaryBlue),
              tooltip: 'Box labels'.tr,
              onPressed: () => openBoxLabels(shifting.shiftingId),
            ),
          if (shifting != null)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.primaryBlue),
              tooltip: 'Download / Send Packaging List'.tr,
              onPressed: () {
                Get.to(() => TemplatePreviewScreen(
                      docType: 'PACKING_LIST',
                      docTitle: 'Packaging List'.tr,
                      shifting: shifting,
                    ));
              },
            ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 1),
        ),
      ),
      body: Column(
        children: [
          // ─── SHIFTING HEADER SUMMARY ───────────────────────
          if (shifting != null)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.local_shipping_outlined, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shifting.customerName.isNotEmpty ? shifting.customerName : 'Customer',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Route: @shiftFromCity ➔ @shiftToCity'.trParams({'shiftFromCity': '${shifting.shiftFromCity}', 'shiftToCity': '${shifting.shiftToCity}'}),
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Obx(() => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.accentOrange,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '@length Items'.trParams({'length': '${controller.packingItems.length}'}),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )),
                  ],
                ),
              ),
            ),

          // ─── ITEM SEARCH BAR & COUNTER BAR ──────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => controller.itemSearchQuery.value = val,
                  decoration: InputDecoration(
                    hintText: 'Filter items by name, category, box no...'.tr,
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.filter_list_rounded, color: Color(0xFF64748B), size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.primaryBlue),
                    ),
                  ),
                ),
                Obx(() {
                  final total = controller.packingItems.length;
                  final filtered = controller.filteredPackingItems.length;
                  if (controller.itemSearchQuery.value.trim().isNotEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Showing @filtered of @total items'.trParams({'filtered': '$filtered', 'total': '$total'}),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
              ],
            ),
          ),

          // ─── PACKAGING ITEMS LIST ──────────────────────────
          Expanded(
            child: Obx(() {
              if (controller.isLoadingItems.value) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primaryBlue),
                );
              }

              if (controller.itemsError.value.isNotEmpty && controller.packingItems.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 44, color: Color(0xFFEF4444)),
                        const SizedBox(height: 12),
                        Text(
                          controller.itemsError.value,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 13.5),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: () {
                            if (shifting != null) controller.fetchPackingItems(shifting.shiftingId);
                          },
                          icon: const Icon(Icons.refresh, size: 16),
                          label: Text('Retry'.tr),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final list = controller.filteredPackingItems;

              if (list.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.post_add_rounded, size: 40, color: Color(0xFF94A3B8)),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No Packaging Items Added Yet'.tr,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap "+ Add Item" below to start adding packaging list items with auto Sr. No. counting.'.tr,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final item = list[index];
                  final srNo = index + 1;
                  return _PackingItemCard(
                    srNo: srNo,
                    item: item,
                    onEdit: () => _showAddEditItemSheet(context, item: item, itemIndex: index),
                    onDelete: () => _confirmDeleteItem(context, index),
                  );
                },
              );
            }),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                if (shifting != null) ...[
                  Expanded(
                    flex: 4,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Get.to(() => TemplatePreviewScreen(
                              docType: 'PACKING_LIST',
                              docTitle: 'Packaging List'.tr,
                              shifting: shifting,
                            ));
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: Text(
                        'Export/Send'.tr,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 6,
                  child: ElevatedButton.icon(
                    onPressed: () => _showAddEditItemSheet(context),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: Text(
                      'Add Item (#@nextSrNo)'.trParams({'nextSrNo': '${controller.nextSrNo}'}),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── CONFIRM DELETE DIALOG ───────────────────────────────
  void _confirmDeleteItem(BuildContext context, int index) {
    final controller = Get.find<PackingListController>();
    final item = controller.packingItems[index];

    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Packaging Item?'.tr),
        content: Text('Are you sure you want to remove "@itemName" from the packaging list?'.trParams({'itemName': '${item.itemName}'})),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('Cancel'.tr, style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              controller.deletePackingItem(index);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: Text('Delete'.tr),
          ),
        ],
      ),
    );
  }

  // ─── ADD / EDIT ITEM BOTTOM SHEET ────────────────────────
  void _showAddEditItemSheet(BuildContext context, {PackingItemModel? item, int? itemIndex}) {
    final controller = Get.find<PackingListController>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _AddEditPackingItemSheet(
          item: item,
          itemIndex: itemIndex,
          controller: controller,
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
//  ADD / EDIT ITEM BOTTOM SHEET CONTENT WIDGET
// ══════════════════════════════════════════════════════════
class _AddEditPackingItemSheet extends StatefulWidget {
  final PackingItemModel? item;
  final int? itemIndex;
  final PackingListController controller;

  const _AddEditPackingItemSheet({
    this.item,
    this.itemIndex,
    required this.controller,
  });

  @override
  State<_AddEditPackingItemSheet> createState() => _AddEditPackingItemSheetState();
}

class _AddEditPackingItemSheetState extends State<_AddEditPackingItemSheet> {
  late final TextEditingController itemNameCtrl;
  late final TextEditingController pkgNoCtrl;
  late final TextEditingController roomNameCtrl;
  late final TextEditingController remarksCtrl;
  late final TextEditingController quantityCtrl;
  late final TextEditingController declaredValueCtrl;

  late String selectedCategory;
  late String selectedCondition;
  /// ITEM_VOLUME code; gives the volume used for the truck suggestion on the quotation.
  String? selectedItemType;

  @override
  void initState() {
    super.initState();
    final isEdit = widget.item != null && widget.itemIndex != null;
    final defaultPkgNo = isEdit
        ? widget.item!.packageNumber
        : widget.controller.generateNextBoxNo();

    itemNameCtrl = TextEditingController(text: widget.item?.itemName ?? '');
    pkgNoCtrl = TextEditingController(text: defaultPkgNo);
    roomNameCtrl = TextEditingController(text: widget.item?.roomName ?? 'General'.tr);
    remarksCtrl = TextEditingController(text: widget.item?.remarks ?? '');
    quantityCtrl = TextEditingController(text: '${widget.item?.quantity ?? 1}');
    final declared = widget.item?.declaredValue;
    declaredValueCtrl = TextEditingController(
        text: declared == null ? '' : (declared == declared.roundToDouble() ? '${declared.toInt()}' : '$declared'));
    selectedItemType = widget.item?.itemType;
    OptionController.to.load([OptionLists.itemVolume, OptionLists.packingCondition]).then((_) {
      if (!mounted) return;
      // Old items hold a label ("Minor Scratch"); select the matching option's code.
      setState(() => selectedCondition = widget.controller.conditionOf(selectedCondition)?.code ?? selectedCondition);
    });

    selectedCategory = widget.item?.category ?? 'Furniture';
    final storedCondition = widget.item?.conditionStatus;
    selectedCondition = widget.controller.conditionOf(storedCondition)?.code ??
        storedCondition ??
        OptionController.to.defaultCode(OptionLists.packingCondition) ??
        'GOOD';
  }

  @override
  void dispose() {
    itemNameCtrl.dispose();
    pkgNoCtrl.dispose();
    roomNameCtrl.dispose();
    remarksCtrl.dispose();
    quantityCtrl.dispose();
    declaredValueCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave({required bool keepOpen}) async {
    final name = itemNameCtrl.text.trim();
    if (name.isEmpty) {
      AppSnackbar.warning('Please enter the item name.'.tr);
      return;
    }

    final isEdit = widget.item != null && widget.itemIndex != null;
    final quantity = int.tryParse(quantityCtrl.text.trim()) ?? 1;
    final declaredValue = double.tryParse(declaredValueCtrl.text.trim());

    if (isEdit) {
      final updated = widget.item!.copyWith(
        itemType: selectedItemType,
        clearItemType: selectedItemType == null,
        quantity: quantity < 1 ? 1 : quantity,
        declaredValue: declaredValue,
        clearDeclaredValue: declaredValue == null,
        itemName: name,
        packageNumber: pkgNoCtrl.text.trim(),
        roomName: roomNameCtrl.text.trim(),
        category: selectedCategory,
        conditionStatus: selectedCondition,
        remarks: remarksCtrl.text.trim(),
      );
      final ok = await widget.controller.updatePackingItem(
        index: widget.itemIndex!,
        updatedItem: updated,
      );
      if (ok && mounted) {
        Navigator.of(context).pop();
      }
    } else {
      final ok = await widget.controller.addPackingItem(
        itemName: name,
        packageNumber: pkgNoCtrl.text.trim(),
        roomName: roomNameCtrl.text.trim(),
        category: selectedCategory,
        conditionStatus: selectedCondition,
        remarks: remarksCtrl.text.trim(),
        itemType: selectedItemType,
        quantity: quantity,
        declaredValue: declaredValue,
      );

      if (ok) {
        if (keepOpen) {
          setState(() {
            itemNameCtrl.clear();
            remarksCtrl.clear();
            quantityCtrl.text = '1';
            declaredValueCtrl.clear();
            selectedItemType = null;
            pkgNoCtrl.text = widget.controller.generateNextBoxNo();
          });
        } else {
          if (mounted) {
            Navigator.of(context).pop();
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null && widget.itemIndex != null;
    final autoSrNo = isEdit ? (widget.itemIndex! + 1) : widget.controller.nextSrNo;
    final maxHeight = MediaQuery.of(context).size.height * 0.80;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sheet Header: Title + Auto Sr. No Badge
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlue.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Sr. No. #@autoSrNo'.trParams({'autoSrNo': '$autoSrNo'}),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              isEdit ? 'Edit Packaging Item'.tr : 'Add Packaging Item'.tr,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // ─── QUICK SUGGESTIONS CHIPS ────────────────
                    if (!isEdit) ...[
                      Text(
                        'QUICK ITEM SUGGESTIONS'.tr,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF94A3B8),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: widget.controller.quickItemSuggestions.map((sug) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                label: Text(sug, style: const TextStyle(fontSize: 11.5)),
                                backgroundColor: const Color(0xFFF1F5F9),
                                side: BorderSide.none,
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                onPressed: () {
                                  setState(() {
                                    itemNameCtrl.text = sug;
                                    if (sug.contains('TV') || sug.contains('Air Conditioner') || sug.contains('Refrigerator') || sug.contains('Washing')) {
                                      selectedCategory = 'Electronics';
                                    } else if (sug.contains('Bed') || sug.contains('Sofa') || sug.contains('Table') || sug.contains('Wardrobe')) {
                                      selectedCategory = 'Furniture';
                                    } else if (sug.contains('Carton')) {
                                      selectedCategory = 'Cartons & Boxes';
                                    }
                                  });
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // ─── ITEM NAME ─────────────────────────────
                    Text(
                      'Item Name *'.tr,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: itemNameCtrl,
                      decoration: InputDecoration(
                        hintText: 'e.g. Sofa 3 Seater, LED TV 55", Refrigerator'.tr,
                        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ─── CATEGORY & CUSTOM PACKAGING NO ─────────
                    Row(
                      children: [
                        // Custom Packaging No
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Custom Packaging No / Box'.tr,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: pkgNoCtrl,
                                decoration: InputDecoration(
                                  hintText: 'e.g. BOX-001'.tr,
                                  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Room Name
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Room Name'.tr,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: roomNameCtrl,
                                decoration: InputDecoration(
                                  hintText: 'e.g. Living Room, Bedroom'.tr,
                                  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // ─── SURVEY: TYPE, QUANTITY, DECLARED VALUE ──
                    OptionDropdown(
                      label: 'Item type (for volume and truck size)'.tr,
                      options: OptionController.to.list(OptionLists.itemVolume),
                      value: selectedItemType,
                      hint: 'Choose the closest item'.tr,
                      onChanged: (v) => setState(() => selectedItemType = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: CustomerInput(
                            label: 'Quantity'.tr,
                            controller: quantityCtrl,
                            digitsOnly: true,
                            maxLength: 4,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CustomerInput(
                            label: 'Declared value each (₹)'.tr,
                            controller: declaredValueCtrl,
                            digitsOnly: true,
                            maxLength: 9,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // ─── CATEGORY SELECTOR ─────────────────────
                    Text(
                      'Category'.tr,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: widget.controller.itemCategories.map((cat) {
                          final isSelected = selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              selectedColor: AppColors.primaryBlue,
                              backgroundColor: const Color(0xFFF1F5F9),
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : const Color(0xFF334155),
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              ),
                              side: BorderSide.none,
                              onSelected: (val) {
                                if (val) setState(() => selectedCategory = cat);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ─── ITEM CONDITION ────────────────────────
                    Text(
                      'Item Condition'.tr,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    Obx(() {
                      final conditions = OptionController.to.list(OptionLists.packingCondition);
                      if (conditions.isEmpty) {
                        return OptionController.to.isLoading.value
                            ? const LinearProgressIndicator(minHeight: 2)
                            : TextButton.icon(
                                onPressed: () => OptionController.to.load([OptionLists.packingCondition], force: true),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: Text('Could not load conditions. Tap to retry.'.tr),
                              );
                      }
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: conditions.map((cond) {
                            final isSelected = selectedCondition == cond.code;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(cond.label),
                                selected: isSelected,
                                selectedColor: const Color(0xFF1E293B),
                                backgroundColor: const Color(0xFFF1F5F9),
                                labelStyle: TextStyle(
                                  color: isSelected ? Colors.white : const Color(0xFF334155),
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                ),
                                side: BorderSide.none,
                                onSelected: (val) {
                                  if (val) setState(() => selectedCondition = cond.code);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    }),
                    const SizedBox(height: 14),

                    // ─── REMARK ────────────────────────────────
                    Text(
                      'Remark / Notes'.tr,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: remarksCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'e.g. Glass top wrapped with bubble wrap, slight scratch on leg'.tr,
                        hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ─── SUBMIT ACTION BUTTONS ─────────────────
                    Obx(() => Row(
                          children: [
                            if (!isEdit) ...[
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton(
                                    onPressed: widget.controller.isSavingItem.value
                                        ? null
                                        : () => _handleSave(keepOpen: true),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: AppColors.primaryBlue),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: Text(
                                      '+ Add & Next'.tr,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryBlue,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              flex: isEdit ? 1 : 2,
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: widget.controller.isSavingItem.value
                                      ? null
                                      : () => _handleSave(keepOpen: false),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    isEdit ? 'Save Changes'.tr : 'Add Item'.tr,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
//  PACKAGING ITEM CARD
// ══════════════════════════════════════════════════════════
class _PackingItemCard extends StatelessWidget {
  final int srNo;
  final PackingItemModel item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PackingItemCard({
    required this.srNo,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  /// Badge colour from the PACKING_CONDITION option's meta.color (grey when unknown).
  Color _getConditionColor(String status) {
    final hex = PackingListController.matchCondition(OptionController.to.list(OptionLists.packingCondition), status)
        ?.metaString('color');
    final value = hex == null ? null : int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return value == null ? const Color(0xFF64748B) : Color(0xFF000000 | value);
  }


  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Auto Sr. No + Box No + Actions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  // Sr. No. Badge
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        '#$srNo',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Custom Packaging / Box No Badge
                  if (item.packageNumber.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 12, color: Color(0xFF475569)),
                          const SizedBox(width: 4),
                          Text(
                            item.packageNumber,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF475569)),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Item Name
          Text(
            item.itemName,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),

          const SizedBox(height: 8),

          // Badges Row: Category + Condition + Room
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              // Category Chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Category: @category'.trParams({'category': '${item.category}'}),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),

              // Condition Badge (Obx: the condition list may arrive after the card is built)
              Obx(() {
                final condition = PackingListController.matchCondition(
                    OptionController.to.list(OptionLists.packingCondition), item.conditionStatus);
                final condColor = _getConditionColor(item.conditionStatus);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: condColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Condition: @conditionStatus'.trParams({'conditionStatus': '${condition?.label ?? item.conditionStatus}'}),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: condColor,
                    ),
                  ),
                );
              }),

              // Room Name Chip
              if (item.roomName.isNotEmpty && item.roomName != 'General')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Room: @roomName'.trParams({'roomName': '${item.roomName}'}),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
            ],
          ),

          // Remarks if present
          if (item.remarks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF1F5F9)),
              ),
              child: Text(
                'Remark: @remarks'.trParams({'remarks': '${item.remarks}'}),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
