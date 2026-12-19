import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'truck_body_icon.dart';

/// Body types and length buckets both come from the database (VEHICLE_BODY_TYPE, VEHICLE_LENGTH).
class VehicleCatalog {
  static OptionController get _o => OptionController.to;

  static Future<bool> load() => _o.load([OptionLists.vehicleBodyType, OptionLists.vehicleLength]);

  static List<OptionItem> get bodies => _o.list(OptionLists.vehicleBodyType);

  /// Length buckets that fit [body] (meta.bodies), or every bucket when [body] is null.
  static List<OptionItem> lengthsFor(String? body) {
    final all = _o.list(OptionLists.vehicleLength);
    if (body == null) return all;
    return all.where((l) {
      final fits = l.meta['bodies'];
      return fits is! List || fits.isEmpty || fits.contains(body);
    }).toList();
  }

  static String? shapeOf(String? body) => _o.find(OptionLists.vehicleBodyType, body)?.metaString('shape');

  static String? bodyLabel(String? body) => _o.find(OptionLists.vehicleBodyType, body)?.label;

  static String? lengthLabel(String? length) => _o.find(OptionLists.vehicleLength, length)?.label;

  /// "Open · 19-22 ft", "Open", or null when neither code is known.
  static String? label(String? body, String? length) {
    final b = bodyLabel(body);
    final l = lengthLabel(length);
    if (b == null && l == null) return null;
    if (b == null) return l;
    return l == null ? b : '$b · $l';
  }
}

/// What the filter picked: any of [bodies] and any of [lengths]. Empty sets mean "any".
class VehicleFilter {
  final Set<String> bodies;
  final Set<String> lengths;

  const VehicleFilter({this.bodies = const {}, this.lengths = const {}});

  bool get isEmpty => bodies.isEmpty && lengths.isEmpty;

  int get count => bodies.length + lengths.length;
}

/// Two-pane picker like the load board apps: body types with a truck picture on the left,
/// the lengths that fit the chosen body on the right.
class VehicleTypePicker extends StatefulWidget {
  /// One body and at most one length (posting a load) when true; many of each (filters) when false.
  final bool single;
  final String? body;
  final String? length;
  final VehicleFilter filter;

  const VehicleTypePicker({
    super.key,
    this.single = true,
    this.body,
    this.length,
    this.filter = const VehicleFilter(),
  });

  /// Pick one truck type. Returns (body, length) or null when the sheet is closed without Done.
  static Future<({String body, String? length})?> pickOne(BuildContext context, {String? body, String? length}) async {
    await VehicleCatalog.load();
    if (!context.mounted) return null;
    return showModalBottomSheet<({String body, String? length})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => VehicleTypePicker(single: true, body: body, length: length),
    );
  }

  /// Pick any number of body types and lengths for a filter.
  static Future<VehicleFilter?> pickMany(BuildContext context, {VehicleFilter filter = const VehicleFilter()}) async {
    await VehicleCatalog.load();
    if (!context.mounted) return null;
    return showModalBottomSheet<VehicleFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => VehicleTypePicker(single: false, filter: filter),
    );
  }

  @override
  State<VehicleTypePicker> createState() => _VehicleTypePickerState();
}

class _VehicleTypePickerState extends State<VehicleTypePicker> {
  late String? _activeBody;
  String? _length;
  late Set<String> _bodies;
  late Set<String> _lengths;

  @override
  void initState() {
    super.initState();
    _bodies = {...widget.filter.bodies};
    _lengths = {...widget.filter.lengths};
    _length = widget.length;
    final all = VehicleCatalog.bodies;
    _activeBody = widget.body ??
        (widget.filter.bodies.isNotEmpty ? widget.filter.bodies.first : (all.isNotEmpty ? all.first.code : null));
  }

  void _tapBody(String code) {
    setState(() {
      if (widget.single && _activeBody != code) _length = null;
      _activeBody = code;
    });
  }

  void _tapLength(String code) {
    setState(() {
      if (widget.single) {
        _length = _length == code ? null : code;
      } else {
        if (_lengths.contains(code)) {
          _lengths.remove(code);
        } else {
          _lengths.add(code);
        }
        if (_activeBody != null) _bodies.add(_activeBody!);
      }
    });
  }

  void _toggleAllLengths(List<OptionItem> lengths) {
    setState(() {
      final codes = lengths.map((l) => l.code).toSet();
      if (codes.every(_lengths.contains)) {
        _lengths.removeAll(codes);
      } else {
        _lengths.addAll(codes);
      }
      if (_activeBody != null) _bodies.add(_activeBody!);
    });
  }

  void _toggleBodyOnly(String code) {
    setState(() {
      if (_bodies.contains(code)) {
        _bodies.remove(code);
      } else {
        _bodies.add(code);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bodies = VehicleCatalog.bodies;
    final lengths = VehicleCatalog.lengthsFor(_activeBody);
    final height = MediaQuery.of(context).size.height * 0.72;

    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.single ? 'Choose truck type'.tr : 'Filter by vehicle'.tr,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Close'.tr,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: bodies.isEmpty
                  ? Center(
                      child: Text('Could not load truck types. Check your connection and try again.'.tr,
                          textAlign: TextAlign.center),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 124,
                          color: const Color(0xFFF1F5F9),
                          child: ListView(
                            children: [for (final b in bodies) _bodyTile(b)],
                          ),
                        ),
                        Expanded(child: _lengthList(lengths)),
                      ],
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        if (widget.single) {
                          Navigator.of(context).pop();
                        } else {
                          Navigator.of(context).pop(const VehicleFilter());
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(widget.single ? 'Cancel'.tr : 'Clear all'.tr,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('vehicle-picker-done'),
                      onPressed: widget.single && _activeBody == null
                          ? null
                          : () {
                              if (widget.single) {
                                Navigator.of(context).pop((body: _activeBody!, length: _length));
                              } else {
                                Navigator.of(context).pop(VehicleFilter(bodies: _bodies, lengths: _lengths));
                              }
                            },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: AppColors.primaryBlue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text('Done'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bodyTile(OptionItem b) {
    final active = b.code == _activeBody;
    final picked = !widget.single && _bodies.contains(b.code);
    return InkWell(
      key: ValueKey('body-${b.code}'),
      onTap: () => _tapBody(b.code),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          border: Border(
            left: BorderSide(color: active ? AppColors.primaryBlue : Colors.transparent, width: 4),
            bottom: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                TruckBodyIcon(
                  shape: b.metaString('shape'),
                  width: 64,
                  color: active ? AppColors.primaryBlue : const Color(0xFF94A3B8),
                ),
                if (picked)
                  const Positioned(
                    right: -6,
                    top: -6,
                    child: Icon(Icons.check_circle, size: 16, color: Color(0xFF16A34A)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              b.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? const Color(0xFF0F172A) : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lengthList(List<OptionItem> lengths) {
    final body = _activeBody;
    OptionItem? bodyInfo;
    for (final b in VehicleCatalog.bodies) {
      if (b.code == body) bodyInfo = b;
    }
    final rows = <Widget>[];
    final desc = bodyInfo?.description;
    if (desc != null && desc.isNotEmpty) {
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(desc, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
      ));
    }
    if (widget.single) {
      rows.add(_lengthRow(
        key: 'length-any',
        label: 'Any length'.tr,
        selected: _length == null,
        onTap: () => setState(() => _length = null),
        radio: true,
      ));
      for (final l in lengths) {
        rows.add(_lengthRow(key: 'length-${l.code}', label: l.label, selected: _length == l.code, onTap: () => _tapLength(l.code), radio: true));
      }
    } else {
      final allPicked = lengths.isNotEmpty && lengths.every((l) => _lengths.contains(l.code));
      rows.add(_lengthRow(
        key: 'length-all',
        label: 'Select all lengths'.tr,
        selected: allPicked,
        onTap: () => _toggleAllLengths(lengths),
      ));
      for (final l in lengths) {
        rows.add(_lengthRow(key: 'length-${l.code}', label: l.label, selected: _lengths.contains(l.code), onTap: () => _tapLength(l.code)));
      }
      if (body != null) {
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: TextButton.icon(
            onPressed: () => _toggleBodyOnly(body),
            icon: Icon(_bodies.contains(body) ? Icons.remove_circle_outline : Icons.add_circle_outline, size: 18),
            label: Text(_bodies.contains(body)
                ? 'Remove @body'.trParams({'body': bodyInfo?.label ?? body})
                : 'Any @body truck'.trParams({'body': bodyInfo?.label ?? body})),
          ),
        ));
      }
    }
    return ListView(children: rows);
  }

  Widget _lengthRow({
    required String key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool radio = false,
  }) {
    return InkWell(
      key: ValueKey(key),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: const Color(0xFF0F172A),
                  )),
            ),
            Icon(
              radio
                  ? (selected ? Icons.radio_button_checked : Icons.radio_button_unchecked)
                  : (selected ? Icons.check_box : Icons.check_box_outline_blank),
              color: selected ? AppColors.primaryBlue : const Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}
