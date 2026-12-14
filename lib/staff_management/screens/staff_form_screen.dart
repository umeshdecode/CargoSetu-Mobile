import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:cargo_setu/widgets/phone_input_field.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/staff_controller.dart';
import '../widgets/role_multi_select.dart';

class StaffFormScreen extends StatefulWidget {
  final StaffModel? staff;

  const StaffFormScreen({super.key, this.staff});

  @override
  State<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends State<StaffFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _userNameController;
  late TextEditingController _passwordController;
  late TextEditingController _emailController;
  late TextEditingController _staffTypeController;
  late TextEditingController _salaryController;
  late TextEditingController _licenseController;
  late TextEditingController _addressController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _pincodeController;
  late TextEditingController _altMobileController;

  late String _mobileCode;
  late String _mobileNumber;

  DateTime? _licenseExpiryDate;
  int? _departmentId;
  List<StaffRole> _selectedRoles = [];
  bool _isActive = true;

  bool get isEditMode => widget.staff != null;

  @override
  void initState() {
    super.initState();
    final s = widget.staff;

    _firstNameController = TextEditingController(text: s?.firstName ?? '');
    _lastNameController = TextEditingController(text: s?.lastName ?? '');
    _userNameController = TextEditingController(text: s?.userName ?? '');
    _passwordController = TextEditingController();
    _emailController = TextEditingController(text: s?.email ?? '');
    _staffTypeController = TextEditingController(text: s?.staffType ?? '');
    _salaryController = TextEditingController(text: s?.salary != null ? s!.salary.toString() : '');
    _licenseController = TextEditingController(text: s?.licenseNumber ?? '');
    _addressController = TextEditingController(text: s?.address ?? '');
    _cityController = TextEditingController(text: s?.city ?? '');
    _stateController = TextEditingController(text: s?.state ?? '');
    _pincodeController = TextEditingController(text: s?.pincode ?? '');
    _altMobileController = TextEditingController(text: s?.alternateMobile ?? '');

    _mobileCode = (s?.mobileCode?.trim().isNotEmpty ?? false) ? s!.mobileCode!.trim() : fallbackDialCode;
    _mobileNumber = s?.mobileNumber ?? '';

    _licenseExpiryDate = s?.licenseExpiryDate;
    _departmentId = s?.department?.departmentId;
    _selectedRoles = List<StaffRole>.from(s?.roles ?? const []);
    _isActive = s?.isActive ?? true;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _userNameController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _staffTypeController.dispose();
    _salaryController.dispose();
    _licenseController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _altMobileController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primaryBlue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => onSelected(picked));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_licenseExpiryDate != null && _licenseExpiryDate!.isBefore(DateTime.now())) {
      AppSnackbar.error('License expiry date must be in the future'.tr);
      return;
    }

    final cleanedAlt = _altMobileController.text.trim();
    if (cleanedAlt.isNotEmpty && cleanedAlt == _mobileNumber.trim()) {
      AppSnackbar.error('Alternate mobile number must be different from the primary mobile number'.tr);
      return;
    }

    if (_selectedRoles.isEmpty) {
      AppSnackbar.error('Select at least one role'.tr);
      return;
    }

    final controller = Get.find<StaffController>();

    StaffDepartment? resolvedDepartment;
    if (_departmentId != null) {
      for (final d in controller.availableDepartments) {
        if (d.departmentId == _departmentId) {
          resolvedDepartment = d;
          break;
        }
      }
      // Lookups may not have finished loading yet (e.g. opened the form
      // quickly after the list screen) — fall back to the value already on
      // the staff record if it is the one still selected.
      resolvedDepartment ??= widget.staff?.department?.departmentId == _departmentId ? widget.staff?.department : null;
    }

    final model = StaffModel(
      staffId: widget.staff?.staffId,
      uuid: widget.staff?.uuid,
      userName: isEditMode ? widget.staff?.userName : _userNameController.text.trim(),
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      mobileCode: _mobileCode,
      mobileNumber: _mobileNumber.trim(),
      email: _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : null,
      staffType: _staffTypeController.text.trim().isNotEmpty ? _staffTypeController.text.trim() : null,
      isActive: _isActive,
      profileImageKey: widget.staff?.profileImageKey,
      alternateMobile: cleanedAlt.isNotEmpty ? cleanedAlt : null,
      address: _addressController.text.trim().isNotEmpty ? _addressController.text.trim() : null,
      city: _cityController.text.trim().isNotEmpty ? _cityController.text.trim() : null,
      state: _stateController.text.trim().isNotEmpty ? _stateController.text.trim() : null,
      pincode: _pincodeController.text.trim().isNotEmpty ? _pincodeController.text.trim() : null,
      licenseNumber: _licenseController.text.trim().isNotEmpty ? _licenseController.text.trim().toUpperCase() : null,
      licenseExpiryDate: _licenseExpiryDate,
      companyId: widget.staff?.companyId,
      salary: int.tryParse(_salaryController.text.trim()),
      department: resolvedDepartment,
      roles: _selectedRoles,
    );

    final success = await controller.saveStaff(
      model,
      isEdit: isEditMode,
      password: isEditMode ? null : _passwordController.text,
    );

    if (success) {
      closeScreen(true);
      AppSnackbar.success(isEditMode ? 'Staff member updated successfully'.tr : 'Staff member added successfully'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<StaffController>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          isEditMode ? 'Edit Staff'.tr : 'Add New Staff'.tr,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Get.back(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.admin_panel_settings_outlined, color: AppColors.primaryBlue, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditMode ? 'Update Staff Profile'.tr : 'Staff Registration'.tr,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Enter staff personal, contact and role details'.tr,
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Personal & Contact Information'.tr,
                icon: Icons.person_outline,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          label: 'First Name *'.tr,
                          controller: _firstNameController,
                          hint: 'e.g. Ramesh'.tr,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'First name is required'.tr;
                            if (v.trim().length < 2) return 'At least 2 characters'.tr;
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildTextField(
                          label: 'Last Name *'.tr,
                          controller: _lastNameController,
                          hint: 'e.g. Kumar'.tr,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Last name is required'.tr;
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!isEditMode)
                    _buildTextField(
                      label: 'Username *'.tr,
                      controller: _userNameController,
                      hint: 'e.g. ramesh.kumar'.tr,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Username is required'.tr;
                        if (v.trim().length < 3) return 'At least 3 characters'.tr;
                        if (RegExp(r'\s').hasMatch(v.trim())) return 'No spaces allowed'.tr;
                        return null;
                      },
                    )
                  else
                    _buildReadOnlyField(label: 'Username'.tr, value: widget.staff?.userName ?? '-'),
                  const SizedBox(height: 12),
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
                      if (!RegExp(r'^[0-9]{10,15}$').hasMatch(cleaned)) {
                        return 'Enter a valid 10-15 digit mobile number'.tr;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildTextField(
                    label: 'Alternate Mobile'.tr,
                    controller: _altMobileController,
                    hint: 'Optional'.tr,
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final cleaned = v.trim().replaceAll(RegExp(r'[\s-]'), '');
                      if (!RegExp(r'^[0-9]{10,15}$').hasMatch(cleaned)) {
                        return 'Enter a valid 10-15 digit mobile number'.tr;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildTextField(
                    label: 'Email Address'.tr,
                    controller: _emailController,
                    hint: 'e.g. staff@cargosetu.com'.tr,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!GetUtils.isEmail(v.trim())) return 'Enter a valid email address'.tr;
                      return null;
                    },
                  ),
                  if (!isEditMode) ...[
                    const SizedBox(height: 12),
                    _buildTextField(
                      label: 'Password *'.tr,
                      controller: _passwordController,
                      hint: 'Min. 8 characters'.tr,
                      obscureText: true,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Password is required'.tr;
                        if (v.length < 8) return 'At least 8 characters'.tr;
                        return null;
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Role & Department'.tr,
                icon: Icons.badge_outlined,
                children: [
                  Obx(() {
                    final roles = controller.availableRoles.toList();
                    return RoleMultiSelect(
                      label: 'Roles'.tr,
                      required: true,
                      options: roles,
                      selected: _selectedRoles,
                      onChanged: (roles) => setState(() => _selectedRoles = roles),
                      validator: (roles) {
                        if (roles == null || roles.isEmpty) return 'Select at least one role'.tr;
                        return null;
                      },
                    );
                  }),
                  const SizedBox(height: 12),
                  Obx(() => AppDropdown<int>(
                        label: 'Department'.tr,
                        hint: 'Select department'.tr,
                        value: _departmentId,
                        items: [
                          for (final d in controller.availableDepartments)
                            if (d.departmentId != null) AppDropdownItem(value: d.departmentId!, label: d.label),
                        ],
                        clearable: true,
                        onChanged: (val) => setState(() => _departmentId = val),
                      )),
                  const SizedBox(height: 12),
                  _buildTextField(
                    label: 'Designation / Staff Type'.tr,
                    controller: _staffTypeController,
                    hint: 'e.g. Operations Manager'.tr,
                    validator: (v) {
                      if (v != null && v.trim().length > 100) return 'Max 100 characters'.tr;
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          label: 'Salary'.tr,
                          controller: _salaryController,
                          hint: 'e.g. 25000',
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            if (v != null && v.trim().isNotEmpty) {
                              final salary = int.tryParse(v.trim());
                              if (salary == null || salary < 0) return 'Enter a valid amount'.tr;
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Active'.tr,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            ),
                            Switch(
                              value: _isActive,
                              activeThumbColor: AppColors.primaryBlue,
                              onChanged: (val) => setState(() => _isActive = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'License & Professional Details'.tr,
                icon: Icons.assignment_ind_outlined,
                children: [
                  _buildTextField(
                    label: 'License Number'.tr,
                    controller: _licenseController,
                    hint: 'Optional'.tr,
                    textCapitalization: TextCapitalization.characters,
                  ),
                  const SizedBox(height: 12),
                  _buildDateTile(
                    label: 'License Expiry Date'.tr,
                    date: _licenseExpiryDate,
                    onTap: () {
                      _pickDate(
                        initialDate: _licenseExpiryDate ?? DateTime.now().add(const Duration(days: 365)),
                        firstDate: DateTime.now().add(const Duration(days: 1)),
                        lastDate: DateTime(2045),
                        onSelected: (d) => _licenseExpiryDate = d,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Address & Residential'.tr,
                icon: Icons.home_outlined,
                children: [
                  _buildTextField(
                    label: 'Full Address'.tr,
                    controller: _addressController,
                    hint: 'Street address'.tr,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          label: 'City'.tr,
                          controller: _cityController,
                          hint: 'e.g. Mumbai'.tr,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildTextField(
                          label: 'State'.tr,
                          controller: _stateController,
                          hint: 'e.g. Maharashtra'.tr,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildTextField(
                    label: 'Pincode'.tr,
                    controller: _pincodeController,
                    hint: 'e.g. 400001',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty) {
                        if (!RegExp(r'^[0-9]{6}$').hasMatch(v.trim())) return 'Enter a valid 6-digit pincode'.tr;
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Obx(() {
                final saving = controller.isSaving.value;
                return ElevatedButton(
                  onPressed: saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 1,
                  ),
                  child: saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          isEditMode ? 'Update Staff'.tr : 'Add Staff'.tr,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                );
              }),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const Divider(height: 20, thickness: 0.8),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int maxLines = 1,
    bool obscureText = false,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          maxLines: maxLines,
          obscureText: obscureText,
          onChanged: onChanged,
          validator: validator,
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: AppColors.textHint),
            filled: true,
            fillColor: AppColors.bgLight,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFDC2626)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(value, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
        ),
      ],
    );
  }

  Widget _buildDateTile({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    final formatted = date != null
        ? '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'
        : 'Select date';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Row(
              children: [
                Text(
                  formatted,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: date != null ? AppColors.primaryBlue : AppColors.textHint,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.primaryBlue),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
