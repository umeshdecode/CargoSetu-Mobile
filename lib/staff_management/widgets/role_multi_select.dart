import 'package:cargo_setu/profile/model/staff_model.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// Chip-based multi-select for assigning one or more [StaffRole]s to a staff
/// member. [AppDropdown] only supports a single selection, so roles get their
/// own small widget instead.
///
/// Wrapped in a [FormField] so it can take part in the surrounding `Form`'s
/// `validate()` call like any other field.
class RoleMultiSelect extends StatelessWidget {
  final String label;
  final List<StaffRole> options;
  final List<StaffRole> selected;
  final ValueChanged<List<StaffRole>> onChanged;
  final bool required;
  final String? Function(List<StaffRole>?)? validator;

  const RoleMultiSelect({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.required = false,
    this.validator,
  });

  bool _isSelected(StaffRole role, List<StaffRole> current) =>
      current.any((r) => r.roleId != null && r.roleId == role.roleId);

  void _toggle(StaffRole role, List<StaffRole> current, ValueChanged<List<StaffRole>> update) {
    final next = List<StaffRole>.from(current);
    if (_isSelected(role, current)) {
      next.removeWhere((r) => r.roleId == role.roleId);
    } else {
      next.add(role);
    }
    update(next);
  }

  @override
  Widget build(BuildContext context) {
    return FormField<List<StaffRole>>(
      initialValue: selected,
      validator: validator,
      builder: (state) {
        final hasError = (state.errorText ?? '').isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                text: label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                children: required
                    ? [const TextSpan(text: ' *', style: TextStyle(color: Color(0xFFDC2626)))]
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            if (options.isEmpty)
              Text(
                'No roles available'.tr,
                style: TextStyle(fontSize: 12, color: AppColors.textHint),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: options.map((role) {
                  final isSelected = _isSelected(role, selected);
                  return FilterChip(
                    label: Text(role.label),
                    selected: isSelected,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                    ),
                    selectedColor: AppColors.primaryBlue,
                    backgroundColor: AppColors.bgLight,
                    side: BorderSide(color: isSelected ? AppColors.primaryBlue : AppColors.border),
                    onSelected: (_) {
                      _toggle(role, selected, (next) {
                        onChanged(next);
                        state.didChange(next);
                      });
                    },
                  );
                }).toList(),
              ),
            if (hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  state.errorText!,
                  style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
                ),
              ),
          ],
        );
      },
    );
  }
}
