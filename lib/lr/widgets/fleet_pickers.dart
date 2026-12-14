import 'package:cargo_setu/vehicle_management/models/driver_model.dart';
import 'package:cargo_setu/vehicle_management/models/vehicle_model.dart';
import 'package:cargo_setu/vehicle_management/services/vehicle_service.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// A bottom sheet listing [rows] (value, title, subtitle); returns the tapped value.
Future<T?> pickFromSheet<T>(BuildContext context, String title, List<(T, String, String)> rows) =>
    showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final r in rows)
                  ListTile(title: Text(r.$2), subtitle: Text(r.$3), onTap: () => Navigator.of(ctx).pop(r.$1)),
              ]),
            ),
          ]),
        ),
      ),
    );

/// Picks a vehicle from the company's fleet.
Future<VehicleModel?> pickFleetVehicle(BuildContext context) async {
  try {
    final vehicles = await VehicleService().getVehicles();
    if (!context.mounted) return null;
    if (vehicles.isEmpty) {
      AppSnackbar.info('No vehicles in your fleet yet. Type the truck number instead.'.tr);
      return null;
    }
    return await pickFromSheet<VehicleModel>(context, 'Pick a vehicle', [
      for (final v in vehicles) (v, v.registrationNumber, v.displayName),
    ]);
  } catch (_) {
    AppSnackbar.error('Could not load vehicles.'.tr);
    return null;
  }
}

/// Picks one of the company's drivers.
Future<DriverModel?> pickFleetDriver(BuildContext context) async {
  try {
    final drivers = await VehicleService().getDrivers();
    if (!context.mounted) return null;
    if (drivers.isEmpty) {
      AppSnackbar.info('No drivers added yet. Type the driver name instead.'.tr);
      return null;
    }
    return await pickFromSheet<DriverModel>(context, 'Pick a driver', [
      for (final d in drivers) (d, d.name, d.phoneNumber),
    ]);
  } catch (_) {
    AppSnackbar.error('Could not load drivers.'.tr);
    return null;
  }
}
