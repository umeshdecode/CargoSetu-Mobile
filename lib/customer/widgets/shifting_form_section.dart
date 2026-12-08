import 'package:cargo_setu/customer/models/customer_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart' show OptionLists;
import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/location_search_field.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

const _pickupColor = AppColors.primaryBlue;
const _dropColor = AppColors.accentOrange;

String _fmtDate(DateTime? d) {
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
}

/// Header of the shifting part of the customer form: one chip per shifting plus "Add".
class ShiftingTabs extends StatelessWidget {
  final RxList<CustomerShiftingItem> shiftings;
  final RxInt activeIndex;
  final VoidCallback onAdd;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onRemove;

  const ShiftingTabs({
    super.key,
    required this.shiftings,
    required this.activeIndex,
    required this.onAdd,
    required this.onSelect,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.local_shipping_rounded, size: 20, color: AppColors.textPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shiftings.length == 1 ? 'Shifting job' : 'Shifting jobs (${shiftings.length})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    const Text('Where the goods move from and to, and when',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add another'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryBlue,
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          if (shiftings.length > 1) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < shiftings.length; i++) _chip(i),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _chip(int i) {
    final s = shiftings[i];
    final sel = activeIndex.value == i;
    final from = s.shiftFromCityCtrl.text.trim();
    final to = s.shiftToCityCtrl.text.trim();
    final label = from.isNotEmpty && to.isNotEmpty ? '$from → $to' : 'Shifting ${i + 1}';
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(label),
        selected: sel,
        showCheckmark: false,
        avatar: Icon(
          s.isShiftCompleted.value ? Icons.check_circle_rounded : Icons.local_shipping_outlined,
          size: 16,
          color: sel ? Colors.white : (s.isShiftCompleted.value ? AppColors.success : AppColors.textSecondary),
        ),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
          color: sel ? Colors.white : AppColors.textPrimary,
        ),
        selectedColor: AppColors.primaryBlue,
        backgroundColor: Colors.white,
        side: BorderSide(color: sel ? AppColors.primaryBlue : AppFormStyle.border),
        onSelected: (_) => onSelect(i),
        onDeleted: () => onRemove(i),
        deleteIcon: Icon(Icons.close_rounded, size: 16, color: sel ? Colors.white : AppColors.textSecondary),
        deleteButtonTooltipMessage: 'Remove this shifting',
      ),
    );
  }
}

/// All details of one shifting job: type, pickup and drop addresses, dates and advance.
class ShiftingDetailsSection extends StatelessWidget {
  final CustomerShiftingItem shifting;
  final int index;
  final List<String> types;

  const ShiftingDetailsSection({super.key, required this.shifting, required this.index, required this.types});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFormSection(
          icon: Icons.category_outlined,
          title: 'Type and status',
          subtitle: 'What is being moved and whether the job is finished',
          children: [
            Obx(() {
              final list = types.isNotEmpty ? types.toSet().toList() : ShiftingTypeHelper.defaultTypes;
              final current = ShiftingTypeHelper.normalize(shifting.shiftingType.value, list);
              return AppDropdown<String>(
                label: 'Shifting type',
                required: true,
                value: list.contains(current) ? current : null,
                hint: 'Choose the type of move',
                sheetTitle: 'Type of shifting',
                searchHint: 'Search shifting type',
                items: [
                  for (final t in list)
                    AppDropdownItem(value: t, label: t, icon: ShiftingTypeHelper.getIcon(t)),
                ],
                onChanged: (v) {
                  if (v != null) shifting.shiftingType.value = v;
                },
              );
            }),
            const SizedBox(height: 14),
            Obx(() {
              final done = shifting.isShiftCompleted.value;
              return Material(
                color: done ? const Color(0xFFF0FDF4) : AppFormStyle.fill,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: done ? const Color(0xFF86EFAC) : AppFormStyle.border),
                ),
                child: SwitchListTile(
                  value: done,
                  onChanged: (v) => shifting.isShiftCompleted.value = v,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  activeThumbColor: AppColors.success,
                  secondary: Icon(done ? Icons.task_alt_rounded : Icons.pending_actions_rounded,
                      color: done ? AppColors.success : AppColors.statusWarning),
                  title: Text(done ? 'Completed' : 'In progress',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    done ? 'Goods delivered. Turn off to reopen.' : 'Turn on once the goods are delivered',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 14),
        ShiftingAddressBlock(key: ObjectKey((shifting, 'from')), shifting: shifting, pickup: true),
        const SizedBox(height: 14),
        ShiftingAddressBlock(key: ObjectKey((shifting, 'to')), shifting: shifting, pickup: false),
        const SizedBox(height: 14),
        AppFormSection(
          icon: Icons.event_note_rounded,
          title: 'Schedule',
          subtitle: 'Survey, moving and delivery dates',
          children: [
            Obx(() => AppTapField(
                  label: 'Survey date',
                  optional: true,
                  icon: Icons.fact_check_outlined,
                  value: _fmtDate(shifting.surveyDate.value),
                  placeholder: 'When you visit to check the goods',
                  onTap: () => _pickDate(context, shifting.surveyDate),
                  onClear: () => shifting.surveyDate.value = null,
                )),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Obx(() => AppTapField(
                        label: 'Moving date',
                        icon: Icons.calendar_today_rounded,
                        value: _fmtDate(shifting.shiftingStartDate.value),
                        placeholder: 'Pick date',
                        onTap: () => _pickDate(context, shifting.shiftingStartDate),
                      )),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Obx(() => AppTapField(
                        label: 'Delivery by',
                        icon: Icons.event_available_rounded,
                        value: _fmtDate(shifting.expectedDeliveryDate.value),
                        placeholder: 'Pick date',
                        onTap: () => _pickDate(context, shifting.expectedDeliveryDate,
                            first: shifting.shiftingStartDate.value),
                      )),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppFormSection(
          icon: Icons.payments_outlined,
          title: 'Advance received',
          subtitle: 'Booking amount the customer has already paid',
          accent: AppColors.success,
          children: [
            AppTextField(
              label: 'Advance / token amount',
              optional: true,
              controller: shifting.advancePaidCtrl,
              decimal: true,
              maxLength: 10,
              prefixText: '₹ ',
              hintText: 'e.g. 5000',
              helperText: 'This is deducted from the final bill.',
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickDate(BuildContext context, Rx<DateTime?> target, {DateTime? first}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: target.value ?? first ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) target.value = picked;
  }
}

/// Pickup (from) or drop (to) address of a shifting: city, area, full address,
/// state, pincode, country, floor and lift. City, area, state and country are searchable.
class ShiftingAddressBlock extends StatelessWidget {
  final CustomerShiftingItem shifting;
  final bool pickup;

  const ShiftingAddressBlock({super.key, required this.shifting, required this.pickup});

  TextEditingController get _city => pickup ? shifting.shiftFromCityCtrl : shifting.shiftToCityCtrl;
  TextEditingController get _area => pickup ? shifting.fromAreaCtrl : shifting.toAreaCtrl;
  TextEditingController get _address => pickup ? shifting.fromAddressCtrl : shifting.toAddressCtrl;
  TextEditingController get _pincode => pickup ? shifting.fromPincodeCtrl : shifting.toPincodeCtrl;
  TextEditingController get _floor => pickup ? shifting.fromFloorCtrl : shifting.toFloorCtrl;
  TextEditingController get _countryCtrl => pickup ? shifting.fromCountryCtrl : shifting.toCountryCtrl;
  TextEditingController get _stateCtrl => pickup ? shifting.fromStateCtrl : shifting.toStateCtrl;
  RxString get _country => pickup ? shifting.fromCountry : shifting.toCountry;
  RxnString get _state => pickup ? shifting.fromState : shifting.toState;
  RxBool get _lift => pickup ? shifting.fromLift : shifting.toLift;
  RxString get _cityError => pickup ? shifting.fromCityError : shifting.toCityError;

  /// Fills state, pincode and country from a picked place, keeping what the user already typed.
  void _applyPlace(LocationSuggestion s, {bool overwriteState = true}) {
    if (s.country.isNotEmpty) {
      _countryCtrl.text = s.country;
      _country.value = s.country;
    }
    if (s.state.isNotEmpty && (overwriteState || (_state.value ?? '').isEmpty)) {
      _setState(s.state);
    }
    final pin = s.postcode?.replaceAll(RegExp(r'\s'), '') ?? '';
    if (pin.isNotEmpty && _pincode.text.trim().isEmpty) {
      _pincode.text = pin.length > 10 ? pin.substring(0, 10) : pin;
    }
  }

  void _setState(String name) {
    _stateCtrl.text = name;
    if (CustomerShiftingItem.isIndia(_country.value)) {
      final match = _matchIndianState(name);
      if (match != null) _state.value = match;
    } else {
      _state.value = name;
    }
  }

  static String? _matchIndianState(String name) {
    final n = name.trim().toLowerCase();
    for (final o in OptionController.to.list(OptionLists.indianState)) {
      if (o.label.toLowerCase() == n || o.code.toLowerCase() == n) return o.label;
    }
    for (final o in OptionController.to.list(OptionLists.indianState)) {
      final l = o.label.toLowerCase();
      if (l.contains(n) || n.contains(l)) return o.label;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final color = pickup ? _pickupColor : _dropColor;
    final side = pickup ? 'pickup' : 'drop';
    return AppFormSection(
      icon: pickup ? Icons.trip_origin_rounded : Icons.flag_rounded,
      accent: color,
      title: pickup ? 'Pickup address (From)' : 'Drop address (To)',
      subtitle: pickup ? 'Where we collect the goods' : 'Where we deliver the goods',
      children: [
        Obx(() => LocationSearchField(
              label: 'City',
              required: true,
              controller: _city,
              kind: PlaceKind.city,
              hintText: pickup ? 'Search city, e.g. Jaipur' : 'Search city, e.g. Pune',
              helperText: 'Type 2 letters and pick from the list. State and country fill in by themselves.',
              errorText: _cityError.value,
              onChanged: (v) {
                if (v.trim().isNotEmpty) _cityError.value = '';
              },
              onSelected: (s) => _applyPlace(s),
            )),
        const SizedBox(height: 14),
        LocationSearchField(
          label: 'Area / locality',
          optional: true,
          controller: _area,
          kind: PlaceKind.area,
          near: () => _city.text,
          hintText: 'e.g. Malviya Nagar, Sector 21 or PIN code',
          helperText: 'Colony, sector or neighbourhood in the $side city.',
          onSelected: (s) => _applyPlace(s, overwriteState: false),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'House / building and street',
          optional: true,
          controller: _address,
          icon: Icons.home_outlined,
          maxLines: 2,
          hintText: 'Flat no., building, street, landmark',
        ),
        const SizedBox(height: 14),
        Obx(() {
          final india = CustomerShiftingItem.isIndia(_country.value);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: india
                    ? AppDropdown<String>(
                        label: 'State',
                        value: _state.value,
                        hint: 'Select state',
                        icon: Icons.map_outlined,
                        sheetTitle: 'Select state',
                        searchHint: 'Search state',
                        clearable: true,
                        items: optionDropdownItems(OptionController.to.list(OptionLists.indianState),
                            valueIsLabel: true),
                        onChanged: (v) => _state.value = v,
                      )
                    : LocationSearchField(
                        label: 'State / region',
                        controller: _stateCtrl,
                        kind: PlaceKind.state,
                        hintText: 'Search state',
                        onChanged: (v) => _state.value = v.trim(),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: AppTextField(
                  label: india ? 'Pincode' : 'Postal code',
                  controller: _pincode,
                  digitsOnly: india,
                  maxLength: india ? 6 : 10,
                  hintText: india ? '6 digits' : 'Postal code',
                  icon: Icons.pin_drop_outlined,
                ),
              ),
            ],
          );
        }),
        const SizedBox(height: 14),
        LocationSearchField(
          label: 'Country',
          controller: _countryCtrl,
          kind: PlaceKind.country,
          hintText: 'Search country',
          onChanged: (v) => _country.value = v.trim(),
          onSelected: (s) {
            final c = PlaceKind.country.titleOf(s);
            _country.value = c;
            if (!CustomerShiftingItem.isIndia(c)) _state.value = _stateCtrl.text.trim();
          },
        ),
        const SizedBox(height: 14),
        const AppSubheading('Building access', icon: Icons.stairs_outlined),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Floor',
                controller: _floor,
                digitsOnly: true,
                maxLength: 3,
                icon: Icons.layers_outlined,
                hintText: '0 = ground',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppFieldLabel('Lift available?'),
                  Obx(() => SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Yes'), icon: Icon(Icons.elevator_outlined, size: 18)),
                          ButtonSegment(value: false, label: Text('No')),
                        ],
                        selected: {_lift.value},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => _lift.value = v.first,
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: color.withValues(alpha: 0.12),
                          selectedForegroundColor: color,
                          side: const BorderSide(color: AppFormStyle.border),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppFormStyle.radius)),
                        ),
                      )),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const AppFieldFooter(helperText: 'Floor and lift change the labour charge in the quotation.'),
      ],
    );
  }
}
