import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;
import 'package:intl/intl.dart';

import '../models/load_post_model.dart';
import '../models/marketplace_enums.dart';
import 'price_breakup_card.dart' show inr;
import 'truck_body_icon.dart';
import 'vehicle_type_picker.dart';

/// "Today, 6 AM", "Tomorrow, 9 AM", "21 Dec" or "Ready now" when no date is set.
String loadingWhen(String? isoDate, {DateTime? now}) {
  if (isoDate == null || isoDate.isEmpty) return 'Ready now'.tr;
  final DateTime when;
  try {
    when = DateTime.parse(isoDate).toLocal();
  } catch (_) {
    return isoDate;
  }
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(when);
  final diff = day.difference(today).inDays;
  final hasTime = when.hour != 0 || when.minute != 0;
  final time = hasTime ? DateFormat(when.minute == 0 ? 'h a' : 'h:mm a').format(when) : null;
  String withTime(String d) => time == null ? d : '$d, $time';
  if (diff == 0) return withTime('Today'.tr);
  if (diff == 1) return withTime('Tomorrow'.tr);
  if (diff < 0) return withTime(DateFormat('dd MMM').format(when));
  return withTime(DateFormat('dd MMM').format(when));
}

/// Cargo name from the MKT_CARGO_TYPE option list, falling back to the app's own label.
String cargoLabel(CargoType type) =>
    OptionController.to.find(OptionLists.mktCargoType, type.name)?.label ?? type.displayName;

/// Payment terms label from MKT_PAYMENT_TERM, falling back to the app's own label.
String paymentTermLabel(PaymentTermType term) =>
    OptionController.to.find(OptionLists.mktPaymentTerm, term.name)?.label ?? term.displayName;

/// Advance percent a load asks for, from its payment terms.
int? advancePercentOf(LoadPostModel load) {
  switch (load.paymentTerms) {
    case PaymentTermType.FULL_ADVANCE:
    case PaymentTermType.CASH_TO_DRIVER:
      return 100;
    case PaymentTermType.HALF_ADVANCE:
      return 50;
    case PaymentTermType.ADVANCE_PERCENT:
      return load.advancePercentage;
    default:
      return null;
  }
}

String truckLabelOf(LoadPostModel load) =>
    VehicleCatalog.label(load.requiredBodyType, load.requiredLengthCode) ??
    ((load.requiredTruckType?.isNotEmpty ?? false) ? load.requiredTruckType! : 'Any truck'.tr);

/// Marketplace load card: truck picture, route, when it loads, price and one action.
/// Shows no internal database ids.
class LoadCardWidget extends StatelessWidget {
  final LoadPostModel load;
  final VoidCallback onTap;
  final VoidCallback onBidTap;

  const LoadCardWidget({
    super.key,
    required this.load,
    required this.onTap,
    required this.onBidTap,
  });

  bool get _hasPrice => load.askingPrice != null && load.askingPrice! > 0;

  @override
  Widget build(BuildContext context) {
    final distKm = load.routeDistanceKm ??
        LocationService.estimateCityDistanceKm(
          originLat: load.originLat,
          originLng: load.originLng,
          originCity: load.originCity,
          destLat: load.destinationLat,
          destLng: load.destinationLng,
          destCity: load.destinationCity,
        );
    final advance = advancePercentOf(load);
    final shape = VehicleCatalog.shapeOf(load.requiredBodyType) ?? 'open';
    final open = load.status == ListingStatus.PUBLISHED ||
        load.status == ListingStatus.NEGOTIATING ||
        load.status == ListingStatus.MATCHED;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('load-card-${load.listingId ?? load.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Truck needed + badges
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: TruckBodyIcon(shape: shape, width: 40, color: AppColors.primaryBlue),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        truckLabelOf(load),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (load.isOwn)
                      _Badge(text: 'Your post'.tr, color: AppColors.primaryBlue)
                    else if (load.instantBook && _hasPrice && open)
                      _Badge(
                        key: const ValueKey('instant-badge'),
                        text: 'Instant book'.tr,
                        color: const Color(0xFF15803D),
                        icon: Icons.bolt_rounded,
                      ),
                    if (!open) ...[
                      const SizedBox(width: 6),
                      _Badge(text: load.status.displayName, color: AppColors.textSecondary),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // Route + price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _Route(load: load)),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _hasPrice ? inr(load.askingPrice!) : 'Open to bids'.tr,
                          style: TextStyle(
                            fontSize: _hasPrice ? 19 : 14,
                            fontWeight: FontWeight.w800,
                            color: _hasPrice ? AppColors.textPrimary : AppColors.accentOrange,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          !_hasPrice
                              ? 'Quote your rate'.tr
                              : load.priceType == 'PER_TON'
                                  ? 'per ton'.tr
                                  : 'Fixed freight'.tr,
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Facts
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Fact(icon: Icons.schedule_rounded, text: loadingWhen(load.pickupFrom)),
                    if (distKm != null && distKm > 0)
                      _Fact(icon: Icons.route_rounded, text: '${distKm.round()} km'),
                    if (load.weight != null)
                      _Fact(
                        icon: Icons.scale_outlined,
                        text: '${_num(load.weight!)} ${load.weightUnit.displayName}',
                      ),
                    _Fact(icon: Icons.inventory_2_outlined, text: cargoLabel(load.cargoType)),
                    if (advance != null && advance > 0)
                      _Fact(
                        icon: Icons.payments_outlined,
                        text: '@pct% advance'.trParams({'pct': '$advance'}),
                        highlight: true,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 10),

                // Footer: who posted + action
                Row(
                  children: [
                    Expanded(
                      child: load.isOwn
                          ? Text(
                              load.createdAt != null
                                  ? 'Posted @formatPosted'.trParams({'formatPosted': _formatPosted(load.createdAt!)})
                                  : 'Posted by you'.tr,
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            )
                          : Row(
                              children: [
                                if (load.verificationStatus == 'VERIFIED') ...[
                                  const Icon(Icons.verified_rounded, size: 15, color: AppColors.primaryBlue),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: Text(
                                    (load.companyName?.isNotEmpty ?? false) ? load.companyName! : 'Shipper'.tr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    if (!load.isOwn && open)
                      FilledButton(
                        key: const ValueKey('load-card-action'),
                        onPressed: onBidTap,
                        style: FilledButton.styleFrom(
                          backgroundColor: load.instantBook && _hasPrice
                              ? const Color(0xFF15803D)
                              : AppColors.primaryBlue,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          load.instantBook && _hasPrice ? 'Book now'.tr : 'Place bid'.tr,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  /// "21 Nov, 2:30 PM" in the device's local time.
  static String _formatPosted(String isoDate) {
    try {
      return DateFormat('dd MMM, h:mm a').format(DateTime.parse(isoDate).toLocal());
    } catch (_) {
      return isoDate;
    }
  }
}

class _Route extends StatelessWidget {
  final LoadPostModel load;
  const _Route({required this.load});

  @override
  Widget build(BuildContext context) {
    Widget stop(String city, String? state, Color dot) => Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: dot, width: 3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: city,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  children: [
                    if (state != null && state.isNotEmpty)
                      TextSpan(
                        text: '  $state',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        stop(load.originCity, load.originState, const Color(0xFF16A34A)),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Container(width: 2, height: 14, color: AppColors.border),
        ),
        stop(load.destinationCity, load.destinationState, const Color(0xFFDC2626)),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool highlight;
  const _Fact({required this.icon, required this.text, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final color = highlight ? const Color(0xFF15803D) : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFF0FDF4) : AppColors.bgLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const _Badge({super.key, required this.text, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 2)],
          Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}
