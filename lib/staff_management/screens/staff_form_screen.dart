import 'package:cargo_setu/company/branches/branch_controller.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:cargo_setu/widgets/phone_input_field.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:cargo_setu/attendance/models/attendance_models.dart';
import 'package:cargo_setu/attendance/services/attendance_service.dart';

import '../controllers/staff_controller.dart';
import '../widgets/role_multi_select.dart';

/// Add or edit a staff member: basic details, job, personal, bank and IDs, driving licence.
/// Every staff member can log in (mobile OTP, or the password set here).
class StaffFormScreen extends StatefulWidget {
  final StaffModel? staff;

  const StaffFormScreen({super.key, this.staff});

  @override
  State<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends State<StaffFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final OptionController _options = OptionController.to;
  final BranchController _branches = Get.isRegistered<BranchController>()
      ? Get.find<BranchController>()
      : Get.put(BranchController());

  // Basic
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _altMobile;
  late String _mobileCode;
  late String _mobileNumber;

  // Job
  String? _designation;
  String? _employmentType;
  String? _payType;
  DateTime? _joiningDate;
  DateTime? _confirmationDate;
  int? _managerId;
  int? _branchId;
  int? _shiftId;
  List<ShiftInfo> _shifts = const [];
  int? _departmentId;
  List<StaffRole> _roles = [];
  late final TextEditingController _salary;

  // Personal
  DateTime? _dob;
  String? _gender;
  String? _bloodGroup;
  late final TextEditingController _emergencyName;
  late final TextEditingController _emergencyPhone;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _pincode;
  late final TextEditingController _permanentAddress;

  // Bank and IDs
  late final TextEditingController _bankHolder;
  late final TextEditingController _bankAccount;
  late final TextEditingController _ifsc;
  late final TextEditingController _bankName;
  late final TextEditingController _upi;
  late final TextEditingController _pan;
  late final TextEditingController _aadhaar;
  late final TextEditingController _uan;
  late final TextEditingController _esic;

  // Licence
  late final TextEditingController _license;
  DateTime? _licenseExpiry;

  final Map<String, String> _errors = {};

  bool get _isEdit => widget.staff != null;
  bool get _privateHidden => widget.staff?.privateHidden == true;
  bool get _salaryHidden => widget.staff?.salaryHidden == true;

  /// Shifts for the shift picker; the picker stays empty when they cannot be loaded.
  Future<void> _loadShifts() async {
    try {
      final setup = await AttendanceService().setup();
      if (mounted) setState(() => _shifts = setup.shifts);
    } catch (_) {
      // optional field
    }
  }

  @override
  void initState() {
    super.initState();
    _loadShifts();
    final s = widget.staff;
    TextEditingController c(String? v) => TextEditingController(text: v ?? '');
    _first = c(s?.firstName);
    _last = c(s?.lastName);
    _email = c(s?.email);
    _password = c(null);
    _altMobile = c(s?.alternateMobile);
    _mobileCode = (s?.mobileCode?.trim().isNotEmpty ?? false) ? s!.mobileCode!.trim() : fallbackDialCode;
    _mobileNumber = s?.mobileNumber ?? '';

    _designation = s?.designationCode;
    _employmentType = s?.employmentType;
    _payType = s?.payType;
    _joiningDate = s?.joiningDate ?? (s == null ? DateTime.now() : null);
    _confirmationDate = s?.confirmationDate;
    _managerId = s?.reportingManagerId;
    _branchId = s?.branchId;
    _shiftId = s?.shiftId;
    _departmentId = s?.department?.departmentId;
    _roles = List<StaffRole>.from(s?.roles ?? const []);
    _salary = c(s?.salary?.toString());

    _dob = s?.dateOfBirth;
    _gender = s?.gender;
    _bloodGroup = s?.bloodGroup;
    _emergencyName = c(s?.emergencyContactName);
    _emergencyPhone = c(s?.emergencyContactPhone);
    _address = c(s?.address);
    _city = c(s?.city);
    _state = c(s?.state);
    _pincode = c(s?.pincode);
    _permanentAddress = c(s?.permanentAddress);

    _bankHolder = c(s?.bankAccountHolder);
    _bankAccount = c(s?.bankAccountNumber);
    _ifsc = c(s?.bankIfsc);
    _bankName = c(s?.bankName);
    _upi = c(s?.upiId);
    _pan = c(s?.panNumber);
    _aadhaar = c(s?.aadhaarLast4);
    _uan = c(s?.uanNumber);
    _esic = c(s?.esicNumber);

    _license = c(s?.licenseNumber);
    _licenseExpiry = s?.licenseExpiryDate;

    _options.load(OptionLists.staff).then((_) {
      if (!mounted) return;
      setState(() {
        _employmentType ??= _options.defaultCode(OptionLists.employmentType);
        _payType ??= _options.defaultCode(OptionLists.payType);
      });
    });
  }

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _email,
      _password,
      _altMobile,
      _salary,
      _emergencyName,
      _emergencyPhone,
      _address,
      _city,
      _state,
      _pincode,
      _permanentAddress,
      _bankHolder,
      _bankAccount,
      _ifsc,
      _bankName,
      _upi,
      _pan,
      _aadhaar,
      _uan,
      _esic,
      _license,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isDriver =>
      _options.find(OptionLists.designation, _designation)?.metaBool('driver') == true ||
      _license.text.trim().isNotEmpty;

  List<AppDropdownItem<String>> _items(String list) => [
    for (final o in _options.list(list)) AppDropdownItem(value: o.code, label: o.label, subtitle: o.description),
  ];

  String _fmt(DateTime? d) =>
      d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _pickDate(DateTime? current, DateTime first, DateTime last, ValueChanged<DateTime> onPicked) async {
    final now = DateTime.now();
    var initial = current ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last);
    if (picked != null) setState(() => onPicked(picked));
  }

  /// Checks the fields that are not inside a FormField. Answers true when all is fine.
  bool _check() {
    _errors.clear();
    String t(TextEditingController c) => c.text.trim();
    if (t(_first).isEmpty) _errors['first'] = 'First name is required'.tr;
    if (t(_email).isNotEmpty && !GetUtils.isEmail(t(_email))) _errors['email'] = 'Enter a valid email address'.tr;
    if (!_isEdit && t(_password).isNotEmpty && t(_password).length < 8) {
      _errors['password'] = 'At least 8 characters'.tr;
    }
    final alt = t(_altMobile).replaceAll(RegExp(r'[\s-]'), '');
    if (alt.isNotEmpty && !RegExp(r'^[0-9]{10,15}$').hasMatch(alt)) {
      _errors['alt'] = 'Enter a valid 10-15 digit mobile number'.tr;
    } else if (alt.isNotEmpty && alt == _mobileNumber.trim()) {
      _errors['alt'] = 'Alternate mobile number must be different from the primary mobile number'.tr;
    }
    if (t(_salary).isNotEmpty && (int.tryParse(t(_salary)) ?? -1) < 0) _errors['salary'] = 'Enter a valid amount'.tr;
    if (t(_pincode).isNotEmpty && !RegExp(r'^[0-9]{6}$').hasMatch(t(_pincode))) {
      _errors['pincode'] = 'Enter a valid 6-digit pincode'.tr;
    }
    if (t(_emergencyPhone).isNotEmpty && !RegExp(r'^[0-9+ -]{10,16}$').hasMatch(t(_emergencyPhone))) {
      _errors['emergencyPhone'] = 'Enter a valid 10-15 digit mobile number'.tr;
    }
    if (!_privateHidden) {
      if (t(_ifsc).isNotEmpty && !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(t(_ifsc).toUpperCase())) {
        _errors['ifsc'] = 'IFSC code looks wrong'.tr;
      }
      if (t(_pan).isNotEmpty && !RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(t(_pan).toUpperCase())) {
        _errors['pan'] = 'PAN looks wrong'.tr;
      }
      if (t(_aadhaar).isNotEmpty && !RegExp(r'^[0-9]{4}$').hasMatch(t(_aadhaar))) {
        _errors['aadhaar'] = 'Enter only the last 4 digits of Aadhaar'.tr;
      }
    }
    setState(() {});
    return _errors.isEmpty;
  }

  Future<void> _submit() async {
    final formOk = _formKey.currentState!.validate();
    final fieldsOk = _check();
    if (!formOk || !fieldsOk) {
      AppSnackbar.error('Please fix the highlighted fields'.tr);
      return;
    }
    final controller = Get.find<StaffController>();
    StaffDepartment? department;
    for (final d in controller.availableDepartments) {
      if (d.departmentId == _departmentId) department = d;
    }
    department ??= widget.staff?.department?.departmentId == _departmentId ? widget.staff?.department : null;

    String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final model = (widget.staff ?? const StaffModel()).copyWith(
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      mobileCode: _mobileCode,
      mobileNumber: _mobileNumber.trim(),
      email: v(_email),
      isActive: widget.staff?.isActive ?? true,
      alternateMobile: v(_altMobile),
      address: v(_address),
      city: v(_city),
      state: v(_state),
      pincode: v(_pincode),
      licenseNumber: v(_license)?.toUpperCase(),
      licenseExpiryDate: _licenseExpiry,
      salary: int.tryParse(_salary.text.trim()),
      department: department,
      roles: _roles,
    );

    // Empty text clears a field on the server; 0 clears the manager / branch.
    final hr = <String, dynamic>{
      'lastName': _last.text.trim(),
      'email': _email.text.trim(),
      'alternateMobile': _altMobile.text.trim(),
      'designationCode': _designation ?? '',
      'employmentType': _employmentType ?? '',
      'payType': _payType ?? '',
      'joiningDate': _day(_joiningDate),
      'confirmationDate': _day(_confirmationDate),
      'reportingManagerId': _managerId ?? 0,
      'branchId': _branchId ?? 0,
      'shiftId': _shiftId ?? 0,
      'dateOfBirth': _day(_dob),
      'gender': _gender ?? '',
      'bloodGroup': _bloodGroup ?? '',
      'emergencyContactName': _emergencyName.text.trim(),
      'emergencyContactPhone': _emergencyPhone.text.trim(),
      'permanentAddress': _permanentAddress.text.trim(),
      if (!_privateHidden) ...{
        'bankAccountHolder': _bankHolder.text.trim(),
        'bankAccountNumber': _bankAccount.text.trim(),
        'bankIfsc': _ifsc.text.trim().toUpperCase(),
        'bankName': _bankName.text.trim(),
        'upiId': _upi.text.trim(),
        'panNumber': _pan.text.trim().toUpperCase(),
        'aadhaarLast4': _aadhaar.text.trim(),
        'uanNumber': _uan.text.trim(),
        'esicNumber': _esic.text.trim(),
      } else ...{
        for (final k in [
          'bankAccountHolder',
          'bankAccountNumber',
          'bankIfsc',
          'bankName',
          'upiId',
          'panNumber',
          'aadhaarLast4',
          'uanNumber',
          'esicNumber',
          'dateOfBirth',
          'permanentAddress',
        ])
          k: null,
      },
      if (_salaryHidden) 'salary': null,
    };

    final ok = await controller.saveStaff(model, isEdit: _isEdit, password: _isEdit ? null : _password.text, extra: hr);
    if (ok) {
      closeScreen(true);
      AppSnackbar.success(_isEdit ? 'Staff member updated successfully'.tr : 'Staff member added successfully'.tr);
    }
  }

  static String? _day(DateTime? d) =>
      d == null ? null : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<StaffController>();
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          _isEdit ? 'Edit Staff'.tr : 'Add New Staff'.tr,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
      ),
      body: Obx(() {
        // Rebuild when option lists, branches or roles arrive.
        _options.lists.length;
        _branches.branches.length;
        controller.availableRoles.length;
        controller.staffList.length;
        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _basicSection(),
              const SizedBox(height: 14),
              _jobSection(controller),
              const SizedBox(height: 14),
              _personalSection(),
              const SizedBox(height: 14),
              _bankSection(),
              if (_isDriver) ...[const SizedBox(height: 14), _licenseSection()],
              const SizedBox(height: 22),
              Obx(() {
                final saving = controller.isSaving.value;
                return FilledButton(
                  onPressed: saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          _isEdit ? 'Update Staff'.tr : 'Add Staff'.tr,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                );
              }),
            ],
          ),
        );
      }),
    );
  }

  Widget _gap() => const SizedBox(height: 12);

  /// Picking a designation fills in its usual role (e.g. Packer -> Field worker) when no role is chosen yet.
  void _suggestRole(StaffController controller, String? designation) {
    if (_roles.isNotEmpty || designation == null) return;
    final template = _options.find(OptionLists.designation, designation)?.metaString('template');
    if (template == null) return;
    for (final r in controller.availableRoles) {
      if (r.code == template) {
        _roles = [r];
        return;
      }
    }
  }

  Widget _basicSection() {
    return AppFormSection(
      step: 1,
      icon: Icons.person_outline_rounded,
      title: 'Basic details'.tr,
      subtitle: 'Every staff member can log in with their mobile number'.tr,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'First name'.tr,
                controller: _first,
                required: true,
                errorText: _errors['first'],
                hintText: 'e.g. Ramesh'.tr,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTextField(label: 'Last name'.tr, controller: _last, optional: true, hintText: 'e.g. Kumar'.tr),
            ),
          ],
        ),
        _gap(),
        PhoneInputField(
          label: 'Mobile Number'.tr,
          isRequired: true,
          initialCode: _mobileCode,
          initialNumber: _mobileNumber,
          onCodeChanged: (code) => _mobileCode = code,
          onNumberChanged: (number) => _mobileNumber = number,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Mobile number is required'.tr;
            final cleaned = v.trim().replaceAll(RegExp(r'[\s-]'), '');
            if (!RegExp(r'^[0-9]{10,15}$').hasMatch(cleaned)) return 'Enter a valid 10-15 digit mobile number'.tr;
            return null;
          },
        ),
        _gap(),
        AppTextField(
          label: 'Alternate Mobile'.tr,
          controller: _altMobile,
          optional: true,
          digitsOnly: true,
          maxLength: 15,
          errorText: _errors['alt'],
        ),
        _gap(),
        AppTextField(
          label: 'Email Address'.tr,
          controller: _email,
          optional: true,
          keyboardType: TextInputType.emailAddress,
          textCapitalization: TextCapitalization.none,
          errorText: _errors['email'],
        ),
        if (!_isEdit) ...[
          _gap(),
          AppTextField(
            label: 'Password'.tr,
            controller: _password,
            optional: true,
            textCapitalization: TextCapitalization.none,
            helperText: 'Leave empty to log in with a mobile OTP only'.tr,
            errorText: _errors['password'],
          ),
        ],
      ],
    );
  }

  Widget _jobSection(StaffController controller) {
    final managers = controller.staffList
        .where((s) => s.staffId != null && s.staffId != widget.staff?.staffId && !s.hasLeft)
        .toList();
    return AppFormSection(
      step: 2,
      icon: Icons.work_outline_rounded,
      title: 'Job and access'.tr,
      subtitle: 'Designation, manager and roles decide what they see'.tr,
      children: [
        AppDropdown<String>(
          label: 'Designation'.tr,
          required: true,
          items: _items(OptionLists.designation),
          value: _designation,
          hint: 'Select designation'.tr,
          onChanged: (v) => setState(() {
            _designation = v;
            _suggestRole(controller, v);
          }),
          validator: (v) => v == null ? 'Choose a designation from the list'.tr : null,
        ),
        _gap(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppDropdown<String>(
                label: 'Employment type'.tr,
                items: _items(OptionLists.employmentType),
                value: _employmentType,
                onChanged: (v) => setState(() => _employmentType = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppDropdown<String>(
                label: 'Pay type'.tr,
                items: _items(OptionLists.payType),
                value: _payType,
                onChanged: (v) => setState(() => _payType = v),
              ),
            ),
          ],
        ),
        _gap(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTapField(
                label: 'Joining date'.tr,
                value: _fmt(_joiningDate),
                icon: Icons.event_outlined,
                onTap: () => _pickDate(
                  _joiningDate,
                  DateTime(1980),
                  DateTime.now().add(const Duration(days: 365)),
                  (d) => _joiningDate = d,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTapField(
                label: 'Confirmation date'.tr,
                value: _fmt(_confirmationDate),
                optional: true,
                icon: Icons.verified_outlined,
                onTap: () => _pickDate(
                  _confirmationDate,
                  DateTime(1980),
                  DateTime.now().add(const Duration(days: 730)),
                  (d) => _confirmationDate = d,
                ),
                onClear: _confirmationDate == null ? null : () => setState(() => _confirmationDate = null),
              ),
            ),
          ],
        ),
        _gap(),
        AppDropdown<int>(
          label: 'Reports to'.tr,
          optional: true,
          clearable: true,
          hint: 'Select manager'.tr,
          items: [
            for (final s in managers)
              AppDropdownItem(
                value: s.staffId!,
                label: s.displayName,
                subtitle: _options.labelOf(OptionLists.designation, s.designationCode),
              ),
          ],
          value: managers.any((s) => s.staffId == _managerId) ? _managerId : null,
          onChanged: (v) => setState(() => _managerId = v),
        ),
        _gap(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppDropdown<int>(
                label: 'Branch'.tr,
                optional: true,
                clearable: true,
                items: [
                  for (final b in _branches.branches)
                    if (b.branchId != null) AppDropdownItem(value: b.branchId!, label: b.branchName),
                ],
                value: _branches.branches.any((b) => b.branchId == _branchId) ? _branchId : null,
                onChanged: (v) => setState(() => _branchId = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppDropdown<int>(
                label: 'Department'.tr,
                optional: true,
                clearable: true,
                items: [
                  for (final d in controller.availableDepartments)
                    if (d.departmentId != null) AppDropdownItem(value: d.departmentId!, label: d.label),
                ],
                value: _departmentId,
                onChanged: (v) => setState(() => _departmentId = v),
              ),
            ),
          ],
        ),
        _gap(),
        AppDropdown<int>(
          label: 'Shift'.tr,
          optional: true,
          clearable: true,
          icon: Icons.schedule,
          helperText: 'Empty = company default shift'.tr,
          items: [
            for (final sh in _shifts)
              if (sh.shiftId != null)
                AppDropdownItem(value: sh.shiftId!, label: sh.name, subtitle: sh.hours),
          ],
          value: _shifts.any((sh) => sh.shiftId == _shiftId) ? _shiftId : null,
          onChanged: (v) => setState(() => _shiftId = v),
        ),
        _gap(),
        RoleMultiSelect(
          label: 'Roles'.tr,
          required: true,
          options: controller.availableRoles.toList(),
          selected: _roles,
          onChanged: (r) => setState(() => _roles = r),
          validator: (r) => (r == null || r.isEmpty) ? 'Select at least one role'.tr : null,
        ),
        if (!_salaryHidden) ...[
          _gap(),
          AppTextField(
            label: _payType == 'DAILY' ? 'Daily wage'.tr : 'Monthly salary'.tr,
            controller: _salary,
            optional: true,
            digitsOnly: true,
            prefixText: '₹ ',
            errorText: _errors['salary'],
          ),
        ],
      ],
    );
  }

  Widget _personalSection() {
    return AppFormSection(
      step: 3,
      icon: Icons.badge_outlined,
      title: 'Personal details'.tr,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_privateHidden) ...[
              Expanded(
                child: AppTapField(
                  label: 'Date of birth'.tr,
                  value: _fmt(_dob),
                  optional: true,
                  icon: Icons.cake_outlined,
                  onTap: () => _pickDate(
                    _dob ?? DateTime(DateTime.now().year - 25),
                    DateTime(1940),
                    DateTime(DateTime.now().year - 14),
                    (d) => _dob = d,
                  ),
                  onClear: _dob == null ? null : () => setState(() => _dob = null),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: AppDropdown<String>(
                label: 'Gender'.tr,
                optional: true,
                clearable: true,
                items: _items(OptionLists.gender),
                value: _gender,
                onChanged: (v) => setState(() => _gender = v),
              ),
            ),
          ],
        ),
        _gap(),
        AppDropdown<String>(
          label: 'Blood group'.tr,
          optional: true,
          clearable: true,
          items: _items(OptionLists.bloodGroup),
          value: _bloodGroup,
          onChanged: (v) => setState(() => _bloodGroup = v),
        ),
        _gap(),
        AppSubheading('Emergency contact'.tr, icon: Icons.contact_phone_outlined),
        const SizedBox(height: 8),
        AppTextField(label: 'Name'.tr, controller: _emergencyName, optional: true),
        _gap(),
        AppTextField(
          label: 'Phone'.tr,
          controller: _emergencyPhone,
          optional: true,
          keyboardType: TextInputType.phone,
          errorText: _errors['emergencyPhone'],
        ),
        _gap(),
        AppSubheading('Address'.tr, icon: Icons.home_outlined),
        const SizedBox(height: 8),
        AppTextField(label: 'Current address'.tr, controller: _address, optional: true, maxLines: 3),
        _gap(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(label: 'City'.tr, controller: _city, optional: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTextField(label: 'State'.tr, controller: _state, optional: true),
            ),
          ],
        ),
        _gap(),
        AppTextField(
          label: 'Pincode'.tr,
          controller: _pincode,
          optional: true,
          digitsOnly: true,
          maxLength: 6,
          errorText: _errors['pincode'],
        ),
        if (!_privateHidden) ...[
          _gap(),
          AppTextField(
            label: 'Permanent address'.tr,
            controller: _permanentAddress,
            optional: true,
            maxLines: 3,
            helperText: 'Leave empty if same as current address'.tr,
          ),
        ],
      ],
    );
  }

  Widget _bankSection() {
    return AppFormSection(
      step: 4,
      icon: Icons.account_balance_outlined,
      title: 'Bank and IDs'.tr,
      subtitle: 'Used for salary payments'.tr,
      children: _privateHidden
          ? [AppInfoNote('Only people allowed to see private staff details can view or change these.'.tr)]
          : [
              AppTextField(label: 'Account holder name'.tr, controller: _bankHolder, optional: true),
              _gap(),
              AppTextField(
                label: 'Account number'.tr,
                controller: _bankAccount,
                optional: true,
                digitsOnly: true,
                maxLength: 20,
              ),
              _gap(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'IFSC'.tr,
                      controller: _ifsc,
                      optional: true,
                      upperCase: true,
                      maxLength: 11,
                      errorText: _errors['ifsc'],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppTextField(label: 'Bank name'.tr, controller: _bankName, optional: true),
                  ),
                ],
              ),
              _gap(),
              AppTextField(
                label: 'UPI ID'.tr,
                controller: _upi,
                optional: true,
                textCapitalization: TextCapitalization.none,
              ),
              _gap(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'PAN'.tr,
                      controller: _pan,
                      optional: true,
                      upperCase: true,
                      maxLength: 10,
                      errorText: _errors['pan'],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppTextField(
                      label: 'Aadhaar (last 4)'.tr,
                      controller: _aadhaar,
                      optional: true,
                      digitsOnly: true,
                      maxLength: 4,
                      errorText: _errors['aadhaar'],
                    ),
                  ),
                ],
              ),
              _gap(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'UAN (PF)'.tr,
                      controller: _uan,
                      optional: true,
                      digitsOnly: true,
                      maxLength: 12,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppTextField(
                      label: 'ESIC number'.tr,
                      controller: _esic,
                      optional: true,
                      digitsOnly: true,
                      maxLength: 17,
                    ),
                  ),
                ],
              ),
            ],
    );
  }

  Widget _licenseSection() {
    return AppFormSection(
      step: 5,
      icon: Icons.drive_eta_outlined,
      title: 'Driving licence'.tr,
      children: [
        AppTextField(label: 'License Number'.tr, controller: _license, optional: true, upperCase: true),
        _gap(),
        AppTapField(
          label: 'License Expiry Date'.tr,
          value: _fmt(_licenseExpiry),
          optional: true,
          icon: Icons.event_busy_outlined,
          onTap: () => _pickDate(
            _licenseExpiry ?? DateTime.now().add(const Duration(days: 365)),
            DateTime.now().subtract(const Duration(days: 3650)),
            DateTime(2060),
            (d) => _licenseExpiry = d,
          ),
          onClear: _licenseExpiry == null ? null : () => setState(() => _licenseExpiry = null),
        ),
      ],
    );
  }
}
