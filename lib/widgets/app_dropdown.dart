import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// One choice in an [AppDropdown].
class AppDropdownItem<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;

  /// Shown before the label instead of [icon] (e.g. a flag emoji).
  final Widget? leading;

  /// Extra text the search box matches (codes, aliases).
  final String? searchText;

  const AppDropdownItem({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.leading,
    this.searchText,
  });

  bool matches(String q) {
    if (q.isEmpty) return true;
    final hay = '$label ${subtitle ?? ''} ${searchText ?? ''}'.toLowerCase();
    return q.toLowerCase().split(RegExp(r'\s+')).every(hay.contains);
  }
}

/// Converts old-style [DropdownMenuItem]s (Text children) to [AppDropdownItem]s.
/// Duplicate values are dropped; a non-Text child falls back to the value's text.
List<AppDropdownItem<T>> appItemsFromMenuItems<T>(List<DropdownMenuItem<T>> items) {
  final seen = <T?>{};
  final out = <AppDropdownItem<T>>[];
  for (final i in items) {
    final v = i.value;
    if (v == null || !seen.add(v)) continue;
    final child = i.child;
    final label = child is Text ? (child.data ?? child.textSpan?.toPlainText() ?? '$v') : '$v';
    out.add(AppDropdownItem<T>(value: v, label: label));
  }
  return out;
}

/// Material icon for an option list's `icon` name (e.g. "person", "business"). Null when unknown.
IconData? iconFromName(String? name) {
  switch ((name ?? '').trim()) {
    case 'person':
      return Icons.person_outline_rounded;
    case 'people':
    case 'family':
      return Icons.people_outline_rounded;
    case 'business':
      return Icons.business_rounded;
    case 'account_balance':
      return Icons.account_balance_outlined;
    case 'store':
    case 'storefront':
      return Icons.storefront_outlined;
    case 'local_shipping':
      return Icons.local_shipping_outlined;
    case 'home':
      return Icons.home_outlined;
    case 'factory':
      return Icons.factory_outlined;
    case 'warehouse':
      return Icons.warehouse_outlined;
    case 'inventory':
      return Icons.inventory_2_outlined;
    case 'payments':
      return Icons.payments_outlined;
    case 'request_quote':
      return Icons.request_quote_outlined;
    case 'inventory_2':
      return Icons.inventory_2_outlined;
    case 'label':
      return Icons.label_outline;
    case 'receipt_long':
      return Icons.receipt_long_outlined;
    case 'description':
      return Icons.description_outlined;
    case 'task_alt':
      return Icons.task_alt;
    case 'route':
      return Icons.route_outlined;
    case 'fact_check':
      return Icons.fact_check_outlined;
    case 'directions_car':
      return Icons.directions_car_outlined;
    case 'handshake':
      return Icons.handshake_outlined;
    case 'verified_user':
      return Icons.verified_user_outlined;
    case 'report':
      return Icons.report_outlined;
    case 'mail':
      return Icons.mail_outline;
    case 'folder':
      return Icons.folder_outlined;
    case 'event_busy':
      return Icons.event_busy_outlined;
    default:
      return null;
  }
}

/// Builds dropdown items from a server option list (tblm_option_list).
/// [valueIsLabel] keeps the label as the value (used where the API stores names, e.g. states).
List<AppDropdownItem<String>> optionDropdownItems(
  List<OptionItem> options, {
  bool valueIsLabel = false,
  IconData? Function(OptionItem o)? iconOf,
}) {
  return [
    for (final o in options)
      AppDropdownItem<String>(
        value: valueIsLabel ? o.label : o.code,
        label: o.label,
        subtitle: o.description,
        icon: iconOf?.call(o) ?? iconFromName(o.icon),
        searchText: o.code,
      ),
  ];
}

/// The one dropdown used across the app.
///
/// Looks like the other form fields (label, hint, helper/error text, icon). Tapping it
/// opens a bottom sheet; lists longer than [searchThreshold] get a search box on top.
class AppDropdown<T> extends StatelessWidget {
  final String label;
  final List<AppDropdownItem<T>> items;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String hint;
  final String? helperText;
  final String? errorText;
  final IconData? icon;
  final bool required;
  final bool optional;

  /// Lets the user clear the selection (sets null).
  final bool clearable;

  /// Forces the search box on or off. Null = automatic, on when the list is long.
  final bool? searchable;
  final int searchThreshold;
  final String? sheetTitle;
  final String searchHint;

  /// Shown in the sheet while [items] is empty.
  final String emptyText;
  final bool dense;

  /// Optional form validation; the field then takes part in [Form.validate].
  final String? Function(T?)? validator;

  const AppDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
    this.hint = 'Select',
    this.helperText,
    this.errorText,
    this.icon,
    this.required = false,
    this.optional = false,
    this.clearable = false,
    this.searchable,
    this.searchThreshold = 8,
    this.sheetTitle,
    this.searchHint = 'Type to search',
    this.emptyText = 'No options available',
    this.dense = false,
    this.validator,
  });

  AppDropdownItem<T>? get _selected {
    for (final i in items) {
      if (i.value == value) return i;
    }
    return null;
  }

  Future<void> _open(BuildContext context, [FormFieldState<T>? field]) async {
    FocusScope.of(context).unfocus();
    final picked = await showAppSelectSheet<T>(
      context,
      title: sheetTitle ?? (label.isNotEmpty ? label : hint),
      items: items,
      selected: value,
      searchable: searchable ?? items.length > searchThreshold,
      searchHint: searchHint,
      emptyText: emptyText,
    );
    if (picked != null) {
      field?.didChange(picked.value);
      onChanged?.call(picked.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (validator == null) return _field(context, errorText, null);
    return FormField<T>(
      key: ValueKey(value),
      initialValue: value,
      validator: validator,
      builder: (state) => _field(context, state.errorText ?? errorText, state),
    );
  }

  Widget _field(BuildContext context, String? errorText, FormFieldState<T>? field) {
    final sel = _selected;
    final hasError = (errorText ?? '').isNotEmpty;
    final enabled = onChanged != null;
    final leading = sel?.leading ??
        Icon(sel?.icon ?? icon ?? Icons.list_alt_rounded,
            size: 20, color: hasError ? AppFormStyle.error : AppColors.secondary);
    final showLeading = sel?.leading != null || sel?.icon != null || icon != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) AppFieldLabel(label, required: required, optional: optional, hasError: hasError),
        Material(
          color: !enabled ? AppColors.surfaceContainer : (hasError ? AppFormStyle.errorFill : AppFormStyle.fill),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppFormStyle.radius),
            side: BorderSide(color: hasError ? AppFormStyle.error : AppFormStyle.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppFormStyle.radius),
            onTap: enabled ? () => _open(context, field) : null,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 10 : 13),
              child: Row(
                children: [
                  if (showLeading) ...[leading, const SizedBox(width: 10)],
                  Expanded(
                    child: Text(
                      sel?.label ?? hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: sel != null ? AppColors.textPrimary : AppFormStyle.hint,
                        fontWeight: sel != null ? FontWeight.w500 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (clearable && sel != null && enabled)
                    InkWell(
                      onTap: () {
                        field?.didChange(null);
                        onChanged?.call(null);
                      },
                      customBorder: const CircleBorder(),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(Icons.close_rounded, size: 18, color: AppFormStyle.hint),
                      ),
                    )
                  else
                    Icon(Icons.expand_more_rounded,
                        size: 22, color: enabled ? AppColors.textSecondary : AppFormStyle.hint),
                ],
              ),
            ),
          ),
        ),
        AppFieldFooter(helperText: helperText, errorText: errorText),
      ],
    );
  }
}

/// Bottom-sheet picker behind [AppDropdown]. Also usable on its own (e.g. from a button).
Future<AppDropdownItem<T>?> showAppSelectSheet<T>(
  BuildContext context, {
  required String title,
  required List<AppDropdownItem<T>> items,
  T? selected,
  bool? searchable,
  String searchHint = 'Type to search',
  String emptyText = 'No options available',
}) {
  return showModalBottomSheet<AppDropdownItem<T>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _SelectSheet<T>(
      title: title,
      items: items,
      selected: selected,
      searchable: searchable ?? items.length > 8,
      searchHint: searchHint,
      emptyText: emptyText,
    ),
  );
}

class _SelectSheet<T> extends StatefulWidget {
  final String title;
  final List<AppDropdownItem<T>> items;
  final T? selected;
  final bool searchable;
  final String searchHint;
  final String emptyText;

  const _SelectSheet({
    required this.title,
    required this.items,
    required this.selected,
    required this.searchable,
    required this.searchHint,
    required this.emptyText,
  });

  @override
  State<_SelectSheet<T>> createState() => _SelectSheetState<T>();
}

class _SelectSheetState<T> extends State<_SelectSheet<T>> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.items.where((i) => i.matches(_q.trim())).toList();
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * (widget.searchable ? 0.85 : 0.6);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                    tooltip: 'Close'.tr,
                  ),
                ],
              ),
            ),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  controller: _search,
                  autofocus: false,
                  onChanged: (v) => setState(() => _q = v),
                  style: const TextStyle(fontSize: 14.5),
                  decoration: AppFormStyle.decoration(
                    hint: widget.searchHint,
                    icon: Icons.search_rounded,
                    suffix: _q.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() => _q = '');
                            },
                          ),
                  ),
                ),
              ),
            Flexible(
              child: shown.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_off_rounded, size: 36, color: AppFormStyle.hint),
                          const SizedBox(height: 8),
                          Text(
                            widget.items.isEmpty ? widget.emptyText : 'Nothing matches "@trim"'.trParams({'trim': '${_q.trim()}'}),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 2),
                      itemBuilder: (_, i) => _tile(shown[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(AppDropdownItem<T> item) {
    final isSel = item.value == widget.selected;
    return Material(
      color: isSel ? AppColors.primaryBlueLight : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).pop(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              if (item.leading != null) ...[
                SizedBox(width: 32, child: Center(child: item.leading)),
                const SizedBox(width: 10),
              ] else if (item.icon != null) ...[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isSel ? AppColors.primaryBlue.withValues(alpha: 0.12) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(item.icon, size: 18, color: isSel ? AppColors.primaryBlue : AppColors.secondary),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                        color: isSel ? AppColors.primaryBlueDark : AppColors.textPrimary,
                      ),
                    ),
                    if ((item.subtitle ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(item.subtitle!,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ),
                  ],
                ),
              ),
              if (isSel) const Icon(Icons.check_circle_rounded, color: AppColors.primaryBlue, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
