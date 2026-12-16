import 'package:cargo_setu/company/branches/branch_controller.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/open_file.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:cargo_setu/widgets/app_dialog.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/widgets/profile_view_kit.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/staff_controller.dart';
import '../models/hr_models.dart';
import '../services/hr_service.dart';
import 'staff_form_screen.dart';

/// One staff member: job, contact, personal, bank and IDs, documents, and the
/// actions Edit, Mark as left / Rejoin and Make owner.
class StaffDetailScreen extends StatefulWidget {
  final int staffId;

  /// Shown while the full record loads.
  final StaffModel? preview;

  /// Tests pass a fake; the app uses the real API.
  final HrService? service;

  const StaffDetailScreen({super.key, required this.staffId, this.preview, this.service});

  @override
  State<StaffDetailScreen> createState() => _StaffDetailScreenState();
}

class _StaffDetailScreenState extends State<StaffDetailScreen> {
  late final HrService _hr = widget.service ?? HrService();
  final OptionController _options = OptionController.to;
  final SessionService _session = Get.find<SessionService>();

  StaffModel? _staff;
  List<StaffDocument> _docs = const [];
  MyAccess _me = const MyAccess();
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _staff = widget.preview;
    _options.load(OptionLists.staff);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _hr.staff(widget.staffId),
        _hr.documents(widget.staffId).catchError((_) => <StaffDocument>[]),
        _hr.myAccess().catchError((_) => const MyAccess()),
      ]);
      if (!mounted) return;
      setState(() {
        _staff = results[0] as StaffModel;
        _docs = results[1] as List<StaffDocument>;
        _me = results[2] as MyAccess;
      });
    } catch (e) {
      if (mounted) setState(() => _error = HrService.messageOf(e, fallback: 'Could not load this staff member'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isSelf => _staff?.staffId == _session.currentStaffId.value;
  bool get _canUpdate => _session.hasPermission('STAFF', 'UPDATE');
  bool get _canExit => _session.hasPermission('STAFF', 'EXIT') && !_isSelf && _staff?.owner != true;
  bool get _canMakeOwner =>
      _me.owner && !_isSelf && _staff?.companyAdmin == true && _staff?.owner != true && _staff?.hasLeft != true;
  bool get _canDocs => _isSelf || _canUpdate;

  void _changed() {
    if (Get.isRegistered<StaffController>()) Get.find<StaffController>().loadStaff();
    _load();
  }

  String _fmt(DateTime? d) =>
      d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String? _label(String list, String? code) => code == null ? null : _options.labelOf(list, code);

  // ─── ACTIONS ───────────────────────────────────────────

  Future<void> _edit() async {
    if (!Get.isRegistered<StaffController>()) Get.put(StaffController());
    final saved = await Get.to(() => StaffFormScreen(staff: _staff));
    if (saved == true) _changed();
  }

  Future<void> _call() async {
    final number = _staff?.fullMobile.replaceAll(' ', '') ?? '';
    if (number.isEmpty) return;
    await launchUrl(Uri.parse('tel:$number'));
  }

  Future<void> _markLeft() async {
    final result = await showModalBottomSheet<_ExitInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _ExitSheet(name: _staff!.displayName),
    );
    if (result == null) return;
    await _run(
      () => _hr.exit(widget.staffId, exitDate: result.date, exitReason: result.reason, note: result.note),
      'Staff marked as left'.tr,
    );
  }

  Future<void> _rejoin() async {
    final ok = await AppDialog.showConfirm(
      context,
      title: 'Rejoin'.tr,
      message: '@name will be able to log in again.'.trParams({'name': _staff!.displayName}),
      positiveBtnText: 'Rejoin'.tr,
      negativeBtnText: 'Cancel'.tr,
    );
    if (ok != true) return;
    await _run(() => _hr.rejoin(widget.staffId), 'Staff is working again'.tr);
  }

  Future<void> _makeOwner() async {
    final ok = await AppDialog.showConfirm(
      context,
      title: 'Make owner'.tr,
      message:
          '@name becomes the owner of the company. You stay a company admin, but only the new owner can remove admins or hand over ownership again.'
              .trParams({'name': _staff!.displayName}),
      positiveBtnText: 'Make owner'.tr,
      negativeBtnText: 'Cancel'.tr,
    );
    if (ok != true) return;
    await _run(() => _hr.makeOwner(widget.staffId), 'Ownership handed over'.tr);
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      AppSnackbar.success(done);
      _changed();
    } catch (e) {
      AppSnackbar.error(HrService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addDocument() async {
    final input = await showModalBottomSheet<_DocInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _DocumentSheet(),
    );
    if (input == null) return;
    await _run(
      () => _hr.addDocument(
        widget.staffId,
        docType: input.type,
        docNumber: input.number,
        expiryDate: input.expiry,
        note: input.note,
        bytes: input.bytes,
        fileName: input.fileName,
      ),
      'Document saved'.tr,
    );
  }

  Future<void> _openDocument(StaffDocument doc) async {
    if (!doc.hasFile) return;
    setState(() => _busy = true);
    try {
      final path = await _hr.downloadDocument(doc);
      final mime = doc.contentType ?? (doc.isPdf ? 'application/pdf' : 'image/*');
      final result = await openSavedFile(path, mime: mime);
      if (result != OpenFileResult.opened) AppSnackbar.info(openFileProblem(result, path));
    } catch (e) {
      AppSnackbar.error(HrService.messageOf(e, fallback: 'Could not open the document'.tr));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteDocument(StaffDocument doc) async {
    final ok = await AppDialog.showConfirm(
      context,
      title: 'Delete document'.tr,
      message: 'Delete @doc? This cannot be undone.'.trParams({'doc': doc.docTypeLabel ?? doc.docType}),
      positiveBtnText: 'Delete'.tr,
      negativeBtnText: 'Cancel'.tr,
    );
    if (ok != true) return;
    await _run(() => _hr.deleteDocument(doc.documentId), 'Document deleted'.tr);
  }

  // ─── UI ────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final s = _staff;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('Staff details'.tr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        actions: [
          if (s != null && _canUpdate && !s.hasLeft)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Staff'.tr,
              onPressed: _busy ? null : _edit,
            ),
        ],
        bottom: _busy
            ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2))
            : null,
      ),
      body: s == null
          ? Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error ?? 'Could not load this staff member'.tr, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _load, child: Text('Try again'.tr)),
                        ],
                      ),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: Obx(() {
                _options.lists.length;
                return ListView(
                  padding: ProfileStyle.pagePadding,
                  children: [
                    _header(s),
                    if (s.hasLeft) ...[const SizedBox(height: ProfileStyle.gap), _leftCard(s)],
                    const SizedBox(height: ProfileStyle.gap),
                    _jobSection(s),
                    const SizedBox(height: ProfileStyle.gap),
                    _contactSection(s),
                    const SizedBox(height: ProfileStyle.gap),
                    _personalSection(s),
                    if (!s.privateHidden) ...[const SizedBox(height: ProfileStyle.gap), _bankSection(s)],
                    const SizedBox(height: ProfileStyle.gap),
                    _documentsSection(),
                  ],
                );
              }),
            ),
    );
  }

  Widget _avatar(StaffModel s) {
    final initials = CircleAvatar(
      radius: 30,
      backgroundColor: Colors.white.withValues(alpha: 0.2),
      child: Text(
        s.initials,
        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
      ),
    );
    if (s.photoUrl == null) return initials;
    return ClipOval(
      child: SizedBox(width: 60, height: 60, child: ApiImage(s.photoUrl!, fallback: initials)),
    );
  }

  Widget _header(StaffModel s) {
    final designation = _label(OptionLists.designation, s.designationCode);
    final status = s.employmentStatus ?? 'ACTIVE';
    final statusColor = switch (status) {
      'EXITED' => const Color(0xFFDC2626),
      'ON_NOTICE' => const Color(0xFFF59E0B),
      _ => const Color(0xFF16A34A),
    };
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), AppColors.primaryBlue]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(s),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.displayName,
                      style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (designation != null && designation.isNotEmpty) designation,
                        if (s.employeeCode != null) s.employeeCode!,
                      ].join('  ·  '),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ProfileChip(
                _label(OptionLists.employmentStatus, status) ?? status,
                icon: Icons.circle,
                color: statusColor,
                onDark: true,
              ),
              if (s.owner) ProfileChip('Owner'.tr, icon: Icons.workspace_premium_outlined, onDark: true),
              if (s.companyAdmin && !s.owner)
                ProfileChip('Company admin'.tr, icon: Icons.shield_outlined, onDark: true),
              for (final r in s.roles.where((r) => r.code != 'COMPANY_ADMIN'))
                ProfileChip(r.label, icon: Icons.key_outlined, onDark: true),
            ],
          ),
          const SizedBox(height: 16),
          _actions(s),
        ],
      ),
    );
  }

  Widget _actions(StaffModel s) {
    return Row(
      children: [
        if (s.fullMobile.isNotEmpty)
          Expanded(
            child: ProfileQuickAction(icon: Icons.call_outlined, label: 'Call'.tr, onTap: _call),
          ),
        if (_canUpdate && !s.hasLeft)
          Expanded(
            child: ProfileQuickAction(icon: Icons.edit_outlined, label: 'Edit'.tr, onTap: _busy ? null : _edit),
          ),
        if (_canExit && !s.hasLeft)
          Expanded(
            child: ProfileQuickAction(
              icon: Icons.logout_rounded,
              label: 'Mark as left'.tr,
              onTap: _busy ? null : _markLeft,
            ),
          ),
        if (_canExit && s.hasLeft)
          Expanded(
            child: ProfileQuickAction(icon: Icons.login_rounded, label: 'Rejoin'.tr, onTap: _busy ? null : _rejoin),
          ),
        if (_canMakeOwner)
          Expanded(
            child: ProfileQuickAction(
              icon: Icons.workspace_premium_outlined,
              label: 'Make owner'.tr,
              onTap: _busy ? null : _makeOwner,
            ),
          ),
      ],
    );
  }

  Widget _leftCard(StaffModel s) {
    return AppInfoNote(
      '@name left on @date (@reason). They cannot log in.'.trParams({
        'name': s.displayName,
        'date': _fmt(s.exitDate),
        'reason': _label(OptionLists.exitReason, s.exitReason) ?? '-',
      }),
      icon: Icons.person_off_outlined,
      color: const Color(0xFFDC2626),
    );
  }

  Widget _jobSection(StaffModel s) {
    final branch = Get.isRegistered<BranchController>()
        ? Get.find<BranchController>().branches.firstWhereOrNull((b) => b.branchId == s.branchId)?.branchName
        : null;
    return ProfileFoldSection(
      icon: Icons.work_outline_rounded,
      title: 'Job'.tr,
      summary: _label(OptionLists.designation, s.designationCode) ?? '',
      initiallyOpen: true,
      children: [
        ProfileInfoRow(icon: Icons.badge_outlined, label: 'Employee code'.tr, value: s.employeeCode, copyable: true),
        ProfileInfoRow(
          icon: Icons.schedule_outlined,
          label: 'Employment type'.tr,
          value: _label(OptionLists.employmentType, s.employmentType),
        ),
        ProfileInfoRow(
          icon: Icons.payments_outlined,
          label: 'Pay type'.tr,
          value: _label(OptionLists.payType, s.payType),
        ),
        if (!s.salaryHidden)
          ProfileInfoRow(
            icon: Icons.currency_rupee_rounded,
            label: s.payType == 'DAILY' ? 'Daily wage'.tr : 'Monthly salary'.tr,
            value: s.salary == null ? null : '₹ ${s.salary}',
          ),
        ProfileInfoRow(icon: Icons.event_outlined, label: 'Joining date'.tr, value: _fmt(s.joiningDate)),
        ProfileInfoRow(icon: Icons.verified_outlined, label: 'Confirmation date'.tr, value: _fmt(s.confirmationDate)),
        ProfileInfoRow(icon: Icons.supervisor_account_outlined, label: 'Reports to'.tr, value: s.reportingManagerName),
        if (branch != null || s.branchId != null)
          ProfileInfoRow(icon: Icons.store_mall_directory_outlined, label: 'Branch'.tr, value: branch),
        ProfileInfoRow(icon: Icons.apartment_outlined, label: 'Department'.tr, value: s.department?.label),
      ],
    );
  }

  Widget _contactSection(StaffModel s) {
    return ProfileFoldSection(
      icon: Icons.contact_phone_outlined,
      title: 'Contact'.tr,
      summary: s.fullMobile,
      children: [
        ProfileInfoRow(
          icon: Icons.phone_iphone_rounded,
          label: 'Mobile Number'.tr,
          value: s.fullMobile,
          copyable: true,
        ),
        ProfileInfoRow(
          icon: Icons.phone_outlined,
          label: 'Alternate Mobile'.tr,
          value: s.alternateMobile,
          copyable: true,
        ),
        ProfileInfoRow(icon: Icons.email_outlined, label: 'Email Address'.tr, value: s.email, copyable: true),
        ProfileInfoRow(
          icon: Icons.home_outlined,
          label: 'Current address'.tr,
          value: [s.address, s.locationLine].where((p) => p != null && p.trim().isNotEmpty).join(', '),
        ),
      ],
    );
  }

  Widget _personalSection(StaffModel s) {
    final emergency = [
      s.emergencyContactName,
      s.emergencyContactPhone,
    ].where((p) => p != null && p.trim().isNotEmpty).join(' · ');
    return ProfileFoldSection(
      icon: Icons.person_outline_rounded,
      title: 'Personal details'.tr,
      summary: emergency,
      children: [
        if (!s.privateHidden)
          ProfileInfoRow(icon: Icons.cake_outlined, label: 'Date of birth'.tr, value: _fmt(s.dateOfBirth)),
        ProfileInfoRow(icon: Icons.wc_outlined, label: 'Gender'.tr, value: _label(OptionLists.gender, s.gender)),
        ProfileInfoRow(
          icon: Icons.bloodtype_outlined,
          label: 'Blood group'.tr,
          value: _label(OptionLists.bloodGroup, s.bloodGroup),
        ),
        ProfileInfoRow(icon: Icons.emergency_outlined, label: 'Emergency contact'.tr, value: emergency),
        if (!s.privateHidden)
          ProfileInfoRow(icon: Icons.house_outlined, label: 'Permanent address'.tr, value: s.permanentAddress),
        if (s.licenseNumber != null)
          ProfileInfoRow(
            icon: Icons.drive_eta_outlined,
            label: 'Driving licence'.tr,
            value: [s.licenseNumber, if (s.licenseExpiryDate != null) _fmt(s.licenseExpiryDate)].join(' · '),
          ),
      ],
    );
  }

  Widget _bankSection(StaffModel s) {
    return ProfileFoldSection(
      icon: Icons.account_balance_outlined,
      title: 'Bank and IDs'.tr,
      summary: s.bankName ?? '',
      children: [
        ProfileInfoRow(icon: Icons.person_outline, label: 'Account holder name'.tr, value: s.bankAccountHolder),
        ProfileInfoRow(
          icon: Icons.numbers_rounded,
          label: 'Account number'.tr,
          value: s.bankAccountNumber,
          copyable: true,
        ),
        ProfileInfoRow(icon: Icons.account_balance_outlined, label: 'IFSC'.tr, value: s.bankIfsc, copyable: true),
        ProfileInfoRow(icon: Icons.account_balance_wallet_outlined, label: 'Bank name'.tr, value: s.bankName),
        ProfileInfoRow(icon: Icons.qr_code_2_rounded, label: 'UPI ID'.tr, value: s.upiId, copyable: true),
        ProfileInfoRow(icon: Icons.credit_card_outlined, label: 'PAN'.tr, value: s.panNumber, copyable: true),
        ProfileInfoRow(
          icon: Icons.fingerprint_rounded,
          label: 'Aadhaar (last 4)'.tr,
          value: s.aadhaarLast4 == null ? null : 'XXXX XXXX ${s.aadhaarLast4}',
        ),
        ProfileInfoRow(icon: Icons.savings_outlined, label: 'UAN (PF)'.tr, value: s.uanNumber),
        ProfileInfoRow(icon: Icons.local_hospital_outlined, label: 'ESIC number'.tr, value: s.esicNumber),
      ],
    );
  }

  Widget _documentsSection() {
    return ProfileFoldSection(
      icon: Icons.folder_open_outlined,
      title: 'Documents'.tr,
      summary: _docs.isEmpty ? 'Not added'.tr : '@count saved'.trParams({'count': '${_docs.length}'}),
      initiallyOpen: _docs.isNotEmpty,
      children: [
        for (final d in _docs)
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              leading: Icon(
                d.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                color: d.expired ? const Color(0xFFDC2626) : AppColors.primaryBlue,
              ),
              title: Text(
                d.docTypeLabel ?? _options.labelOf(OptionLists.staffDocumentType, d.docType),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                [
                  if (d.docNumber != null) d.docNumber!,
                  if (d.expiryDate != null)
                    (d.expired ? 'Expired @date' : 'Valid till @date').trParams({'date': _fmt(d.expiryDate)}),
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: d.expired ? const Color(0xFFDC2626) : AppColors.textSecondary),
              ),
              onTap: d.hasFile ? () => _openDocument(d) : null,
              trailing: _canDocs
                  ? IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFDC2626)),
                      tooltip: 'Delete'.tr,
                      onPressed: _busy ? null : () => _deleteDocument(d),
                    )
                  : null,
            ),
          ),
        if (_canDocs)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _addDocument,
              icon: const Icon(Icons.add_rounded),
              label: Text('Add document'.tr),
            ),
          ),
      ],
    );
  }
}

// ─── MARK AS LEFT ──────────────────────────────────────────

class _ExitInput {
  final DateTime date;
  final String reason;
  final String? note;
  const _ExitInput(this.date, this.reason, this.note);
}

class _ExitSheet extends StatefulWidget {
  final String name;
  const _ExitSheet({required this.name});

  @override
  State<_ExitSheet> createState() => _ExitSheetState();
}

class _ExitSheetState extends State<_ExitSheet> {
  final _options = OptionController.to;
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  String? _reason;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Mark @name as left'.trParams({'name': widget.name}),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Their login stops working at once. You can rejoin them later.'.tr,
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          AppTapField(
            label: 'Last working day'.tr,
            value: '${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}',
            icon: Icons.event_outlined,
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime.now().add(const Duration(days: 90)),
              );
              if (picked != null) setState(() => _date = picked);
            },
          ),
          const SizedBox(height: 12),
          Obx(
            () => AppDropdown<String>(
              label: 'Reason'.tr,
              required: true,
              items: [
                for (final o in _options.list(OptionLists.exitReason)) AppDropdownItem(value: o.code, label: o.label),
              ],
              value: _reason,
              errorText: _error,
              onChanged: (v) => setState(() {
                _reason = v;
                _error = null;
              }),
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(label: 'Note'.tr, controller: _note, optional: true, maxLines: 2),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () {
              if (_reason == null) {
                setState(() => _error = 'Choose an exit reason from the list'.tr);
                return;
              }
              Navigator.of(context).pop(_ExitInput(_date, _reason!, _note.text));
            },
            child: Text('Mark as left'.tr),
          ),
        ],
      ),
    );
  }
}

// ─── ADD DOCUMENT ──────────────────────────────────────────

class _DocInput {
  final String type;
  final String? number;
  final DateTime? expiry;
  final String? note;
  final List<int>? bytes;
  final String? fileName;
  const _DocInput(this.type, this.number, this.expiry, this.note, this.bytes, this.fileName);
}

class _DocumentSheet extends StatefulWidget {
  const _DocumentSheet();

  @override
  State<_DocumentSheet> createState() => _DocumentSheetState();
}

class _DocumentSheetState extends State<_DocumentSheet> {
  final _options = OptionController.to;
  final _number = TextEditingController();
  final _note = TextEditingController();
  String? _type;
  DateTime? _expiry;
  List<int>? _bytes;
  String? _fileName;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (file == null) return;
    if (await file.length() > 10 * 1024 * 1024) {
      AppSnackbar.error('Document must be 10 MB or smaller'.tr);
      return;
    }
    final bytes = await file.readAsBytes();
    setState(() {
      _bytes = bytes;
      _fileName = file.name;
    });
  }

  @override
  Widget build(BuildContext context) {
    final expiry = _expiry;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add document'.tr, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Obx(
              () => AppDropdown<String>(
                label: 'Document type'.tr,
                required: true,
                items: [
                  for (final o in _options.list(OptionLists.staffDocumentType))
                    AppDropdownItem(value: o.code, label: o.label),
                ],
                value: _type,
                onChanged: (v) => setState(() => _type = v),
              ),
            ),
            const SizedBox(height: 12),
            AppTextField(label: 'Document number'.tr, controller: _number, optional: true, upperCase: true),
            const SizedBox(height: 12),
            AppTapField(
              label: 'Valid till'.tr,
              value: expiry == null
                  ? null
                  : '${expiry.day.toString().padLeft(2, '0')}/${expiry.month.toString().padLeft(2, '0')}/${expiry.year}',
              optional: true,
              icon: Icons.event_outlined,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _expiry ?? DateTime.now().add(const Duration(days: 365)),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2080),
                );
                if (picked != null) setState(() => _expiry = picked);
              },
              onClear: _expiry == null ? null : () => setState(() => _expiry = null),
            ),
            const SizedBox(height: 12),
            AppTapField(
              label: 'Photo or PDF'.tr,
              value: _fileName,
              placeholder: 'Choose file'.tr,
              optional: true,
              icon: Icons.attach_file_rounded,
              helperText: 'jpg, png, webp or pdf, up to 10 MB'.tr,
              onTap: _pickFile,
              onClear: _bytes == null
                  ? null
                  : () => setState(() {
                      _bytes = null;
                      _fileName = null;
                    }),
            ),
            const SizedBox(height: 12),
            AppTextField(label: 'Note'.tr, controller: _note, optional: true),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12.5)),
            ],
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () {
                if (_type == null) {
                  setState(() => _error = 'Choose a document type from the list'.tr);
                  return;
                }
                if (_bytes == null && _number.text.trim().isEmpty) {
                  setState(() => _error = 'Add a photo or the document number'.tr);
                  return;
                }
                Navigator.of(context).pop(_DocInput(_type!, _number.text, _expiry, _note.text, _bytes, _fileName));
              },
              child: Text('Save'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
