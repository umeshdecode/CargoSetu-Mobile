import 'package:cargo_setu/company/branches/branch_controller.dart';
import 'package:cargo_setu/company/branches/branch_model.dart';
import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/location_search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Lists the company's branches and adds / edits them. The company wizard only
/// asks for the main branch name; every other branch is managed here.
class BranchesScreen extends StatelessWidget {
  const BranchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.put(BranchController());
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(title: Text('Branches'.tr)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ctrl, null),
        icon: const Icon(Icons.add),
        label: Text('Add branch'.tr),
      ),
      body: Obx(() {
        if (ctrl.isLoading.value && ctrl.branches.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (ctrl.branches.isEmpty) {
          return RefreshIndicator(
            onRefresh: ctrl.fetchBranches,
            child: ListView(
              children: [
                SizedBox(height: 120),
                Icon(Icons.store_mall_directory_outlined,
                    size: 56, color: AppColors.textSecondary),
                SizedBox(height: 12),
                Center(
                  child: Text('No branches yet'.tr,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                SizedBox(height: 6),
                Center(
                  child: Text('Add your head office and other branch offices.'.tr,
                      style: TextStyle(color: AppColors.textSecondary)),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: ctrl.fetchBranches,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: ctrl.branches.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _BranchCard(
              branch: ctrl.branches[i],
              onEdit: () => _openForm(context, ctrl, ctrl.branches[i]),
              onDelete: () => _confirmDelete(context, ctrl, ctrl.branches[i]),
            ),
          ),
        );
      }),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, BranchController ctrl, BranchModel branch) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove branch?'.tr),
        content: Text('@branchName will be removed from your branches.'.trParams({'branchName': '${branch.branchName}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel'.tr)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Remove'.tr, style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok == true) await ctrl.remove(branch);
  }

  void _openForm(BuildContext context, BranchController ctrl, BranchModel? branch) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _BranchForm(
        controller: ctrl,
        branch: branch,
        // First branch becomes the main branch by default.
        defaultHeadOffice: ctrl.branches.isEmpty,
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch, required this.onEdit, required this.onDelete});

  final BranchModel branch;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: branch.headOffice ? AppColors.primaryBlue : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(branch.headOffice ? Icons.hub : Icons.store_outlined,
              color: AppColors.primaryBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(branch.branchName,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                    if (branch.headOffice) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('Main branch'.tr,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryBlue)),
                      ),
                    ],
                  ],
                ),
                if (branch.cityLine.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(branch.cityLine,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ],
                if (branch.mobile.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(branch.mobile,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ],
                if ((branch.gstNumber ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text('GSTIN @gstNumber'.trParams({'gstNumber': '${branch.gstNumber}'}),
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text('Edit'.tr)),
              PopupMenuItem(value: 'delete', child: Text('Remove'.tr)),
            ],
          ),
        ],
      ),
    );
  }
}

class _BranchForm extends StatefulWidget {
  const _BranchForm({required this.controller, this.branch, this.defaultHeadOffice = false});

  final BranchController controller;
  final BranchModel? branch;
  final bool defaultHeadOffice;

  @override
  State<_BranchForm> createState() => _BranchFormState();
}

class _BranchFormState extends State<_BranchForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _mobile;
  late final TextEditingController _contact;
  late final TextEditingController _email;
  late final TextEditingController _gst;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _pincode;
  late bool _headOffice;

  static final _gstinRegex =
      RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');

  @override
  void initState() {
    super.initState();
    final b = widget.branch;
    _name = TextEditingController(text: b?.branchName ?? '');
    _mobile = TextEditingController(text: b?.mobile ?? '');
    _contact = TextEditingController(text: b?.contactPerson ?? '');
    _email = TextEditingController(text: b?.email ?? '');
    _gst = TextEditingController(text: b?.gstNumber ?? '');
    _address = TextEditingController(text: b?.addressLine1 ?? '');
    _city = TextEditingController(text: b?.city ?? '');
    _state = TextEditingController(text: b?.state ?? '');
    _pincode = TextEditingController(text: b?.pincode ?? '');
    _headOffice = b?.headOffice ?? widget.defaultHeadOffice;
  }

  @override
  void dispose() {
    for (final c in [_name, _mobile, _contact, _email, _gst, _address, _city, _state, _pincode]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await widget.controller.save(BranchModel(
      branchId: widget.branch?.branchId,
      companyId: widget.branch?.companyId,
      branchCode: widget.branch?.branchCode,
      branchName: _name.text.trim(),
      mobile: _mobile.text.trim(),
      contactPerson: _t(_contact),
      email: _t(_email),
      gstNumber: _t(_gst)?.toUpperCase(),
      addressLine1: _t(_address),
      city: _t(_city),
      state: _t(_state),
      country: widget.branch?.country ?? 'India',
      pincode: _t(_pincode),
      headOffice: _headOffice,
    ));
    if (ok && mounted) Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String label,
      {String? Function(String?)? validator,
      TextInputType? keyboard,
      List<TextInputFormatter>? formatters,
      int? maxLength}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        validator: validator,
        keyboardType: keyboard,
        inputFormatters: formatters,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.branch == null ? 'Add branch'.tr : 'Edit branch'.tr,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                _field(_name, 'Branch name *',
                    maxLength: 100,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Branch name is required'.tr : null),
                _field(_mobile, 'Branch mobile *',
                    keyboard: TextInputType.phone,
                    maxLength: 15,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Mobile number is required'.tr;
                      if (t.length < 7) return 'Enter a valid number'.tr;
                      return null;
                    }),
                _field(_contact, 'Contact person', maxLength: 100),
                _field(_email, 'Email', keyboard: TextInputType.emailAddress, maxLength: 150),
                _field(_address, 'Address', maxLength: 300),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LocationSearchField(
                    label: 'City'.tr,
                    controller: _city,
                    kind: PlaceKind.city,
                    hintText: 'Search city, e.g. Jaipur'.tr,
                    onSelected: (s) {
                      if (s.state.isNotEmpty) _state.text = s.state;
                    },
                  ),
                ),
                _field(_state, 'State', maxLength: 100),
                _field(_pincode, 'Pincode',
                    keyboard: TextInputType.number,
                    maxLength: 6,
                    formatters: [FilteringTextInputFormatter.digitsOnly]),
                _field(_gst, 'Branch GSTIN (if different)',
                    maxLength: 15,
                    validator: (v) {
                      final t = (v ?? '').trim().toUpperCase();
                      if (t.isEmpty) return null;
                      return _gstinRegex.hasMatch(t) ? null : 'Enter a valid 15-character GSTIN';
                    }),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _headOffice,
                  onChanged: (v) => setState(() => _headOffice = v),
                  title: Text('Main branch (head office)'.tr),
                  subtitle: Text('Only one branch can be the main branch'.tr),
                ),
                const SizedBox(height: 8),
                Obx(() => ElevatedButton(
                      onPressed: widget.controller.isSaving.value ? null : _save,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: widget.controller.isSaving.value
                          ? const SizedBox(
                              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text('Save branch'.tr),
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
