import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'trip_tracking_model.dart';

/// Name of one of the six trip steps.
String tripStepLabel(String code) {
  switch (code) {
    case 'ORDER_CONFIRMED':
      return 'Order confirmed'.tr;
    case 'REACHED_LOADING':
      return 'Reached loading point'.tr;
    case 'LOADING_COMPLETED':
      return 'Loading completed'.tr;
    case 'IN_TRANSIT':
      return 'In transit'.tr;
    case 'REACHED_UNLOADING':
      return 'Reached unloading point'.tr;
    case 'DELIVERED':
      return 'Delivered'.tr;
    default:
      return code;
  }
}

/// What the driver taps to move to [code].
String driverStepAction(String code) {
  switch (code) {
    case 'REACHED_LOADING':
      return 'I reached the loading point'.tr;
    case 'LOADING_COMPLETED':
      return 'Loading done'.tr;
    case 'IN_TRANSIT':
      return 'Start the trip'.tr;
    case 'REACHED_UNLOADING':
      return 'I reached the unloading point'.tr;
    case 'DELIVERED':
      return 'Goods delivered'.tr;
    default:
      return tripStepLabel(code);
  }
}

String tripExceptionLabel(String code) {
  switch (code) {
    case 'DELAYED':
      return 'Delayed'.tr;
    case 'BREAKDOWN':
      return 'Breakdown'.tr;
    case 'ACCIDENT':
      return 'Accident'.tr;
    case 'DISPUTED':
      return 'Under dispute'.tr;
    case 'CANCELLED':
      return 'Cancelled'.tr;
    default:
      return code;
  }
}

String _when(DateTime t) => DateFormat('d MMM, h:mm a').format(t);

/// Six-step trip timeline with the time of each step, like the load apps drivers already know.
class TripStepTimeline extends StatelessWidget {
  final TripTrackingModel trip;
  const TripStepTimeline({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    final steps = trip.steps.isNotEmpty
        ? trip.steps
        : [
            for (var i = 0; i < 6; i++)
              TripStepModel(
                number: i + 1,
                code: TripTrackingModel.stepCodes[i],
                done: i + 1 < trip.step,
                current: i + 1 == trip.step,
              ),
          ];
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          _row(steps[i], last: i == steps.length - 1, nextDone: i + 1 < steps.length && (steps[i + 1].done || steps[i + 1].current)),
      ],
    );
  }

  Widget _row(TripStepModel s, {required bool last, required bool nextDone}) {
    const green = Color(0xFF16A34A);
    final reached = s.done || s.current;
    final color = s.done ? green : (s.current ? AppColors.primaryBlue : const Color(0xFFCBD5E1));
    return IntrinsicHeight(
      key: ValueKey('trip-step-${s.code}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: s.done ? green : Colors.white,
                    border: Border.all(color: color, width: 2.5),
                  ),
                  child: s.done
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : (s.current
                          ? Center(
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryBlue),
                              ),
                            )
                          : null),
                ),
                if (!last)
                  Expanded(
                    child: Container(width: 2.5, color: nextDone ? green : const Color(0xFFE2E8F0)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16, top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tripStepLabel(s.code),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: reached ? FontWeight.w700 : FontWeight.w500,
                      color: reached ? AppColors.textPrimary : AppColors.textHint,
                    ),
                  ),
                  if (s.at != null)
                    Text(_when(s.at!), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))
                  else if (s.current)
                    Text('Now'.tr, style: const TextStyle(fontSize: 12, color: AppColors.primaryBlue)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Six-part bar for order cards: how far the trip has got.
class TripProgressBar extends StatelessWidget {
  final int step;
  final String? exception;
  const TripProgressBar({super.key, required this.step, this.exception});

  @override
  Widget build(BuildContext context) {
    final problem = exception != null && exception != 'CANCELLED';
    final label = step <= 0
        ? 'Waiting for truck and driver'.tr
        : (problem ? tripExceptionLabel(exception!) : tripStepLabel(TripTrackingModel.stepCodes[(step - 1).clamp(0, 5)]));
    return Column(
      key: const ValueKey('trip-progress'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 6; i++) ...[
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: i <= step
                        ? (problem ? const Color(0xFFF59E0B) : (step >= 6 ? const Color(0xFF16A34A) : AppColors.primaryBlue))
                        : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              if (i < 6) const SizedBox(width: 3),
            ],
          ],
        ),
        const SizedBox(height: 5),
        Text(
          step > 0 ? '@label · step @n of 6'.trParams({'label': label, 'n': '$step'}) : label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
