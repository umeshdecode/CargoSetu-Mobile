import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'truck_body_icon.dart';
import 'vehicle_type_picker.dart';

/// Row of truck chips on the load board: "All trucks", one chip per body type, and "More"
/// to pick lengths too. Body types come from the database, so a new one needs no app update.
class VehicleFilterBar extends StatefulWidget {
  final VehicleFilter filter;
  final ValueChanged<VehicleFilter> onChanged;

  const VehicleFilterBar({super.key, required this.filter, required this.onChanged});

  @override
  State<VehicleFilterBar> createState() => _VehicleFilterBarState();
}

class _VehicleFilterBarState extends State<VehicleFilterBar> {
  @override
  void initState() {
    super.initState();
    VehicleCatalog.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _toggle(String body) {
    final next = {...widget.filter.bodies};
    if (!next.remove(body)) next.add(body);
    widget.onChanged(VehicleFilter(bodies: next, lengths: widget.filter.lengths));
  }

  Future<void> _more() async {
    final picked = await VehicleTypePicker.pickMany(context, filter: widget.filter);
    if (picked != null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bodies = VehicleCatalog.bodies;
    if (bodies.isEmpty) return const SizedBox.shrink();
    final f = widget.filter;
    final lengths = f.lengths.length;
    return Container(
      color: Colors.white,
      height: 74,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        children: [
          _chip(
            key: const ValueKey('vehicle-chip-all'),
            label: 'All trucks'.tr,
            selected: f.isEmpty,
            icon: const Icon(Icons.local_shipping_outlined, size: 22),
            onTap: () => widget.onChanged(const VehicleFilter()),
          ),
          for (final b in bodies)
            _chip(
              key: ValueKey('vehicle-chip-${b.code}'),
              label: b.label,
              selected: f.bodies.contains(b.code),
              icon: TruckBodyIcon(
                shape: b.metaString('shape') ?? 'open',
                width: 34,
                color: f.bodies.contains(b.code) ? AppColors.primaryBlue : AppColors.textSecondary,
              ),
              onTap: () => _toggle(b.code),
            ),
          _chip(
            key: const ValueKey('vehicle-chip-more'),
            label: lengths > 0 ? 'Length (@n)'.trParams({'n': '$lengths'}) : 'Length'.tr,
            selected: lengths > 0,
            icon: const Icon(Icons.straighten, size: 22),
            onTap: _more,
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required Key key,
    required String label,
    required bool selected,
    required Widget icon,
    required VoidCallback onTap,
  }) {
    final fg = selected ? AppColors.primaryBlue : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: selected ? AppColors.primaryBlueLight : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.primaryBlue : AppColors.border),
        ),
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minWidth: 72),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconTheme(data: IconThemeData(color: fg), child: SizedBox(height: 24, child: Center(child: icon))),
                const SizedBox(height: 3),
                Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
