import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/attendance_models.dart';

/// "09:42 AM", or "-" when there is no time.
String clock(DateTime? t) => t == null ? '-' : DateFormat('hh:mm a').format(t);

/// "Wed, 16 Dec".
String shortDate(DateTime d) => DateFormat('EEE, d MMM', Get.locale?.languageCode).format(d);

/// Opens Google Maps at a point.
Future<void> openMap(double lat, double lng) async {
  final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Coloured pill with the status label (colour from the server).
class StatusPill extends StatelessWidget {
  final AttendanceStatus? status;
  final bool dense;
  const StatusPill(this.status, {super.key, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final s = status;
    if (s == null) return const SizedBox.shrink();
    final c = s.colour;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(
        s.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: dense ? 11 : 12),
      ),
    );
  }
}

/// Small coloured flag: "Outside site", "Late 20m", "Offline".
class FlagChip extends StatelessWidget {
  final String text;
  final Color color;
  final IconData icon;
  const FlagChip(this.text, {super.key, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// White rounded card with an optional title.
class AttendanceCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  const AttendanceCard({super.key, this.title, this.trailing, required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[
          Row(children: [
            Expanded(
              child: Text(title!,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textPrimary)),
            ),
            if (trailing != null) trailing!,
          ]),
          const SizedBox(height: 10),
        ],
        child,
      ]),
    );
  }
}

/// One punch in a timeline: time, in/out, where, and flags.
class PunchTile extends StatelessWidget {
  final Punch punch;
  final bool last;
  final VoidCallback? onSelfie;
  const PunchTile(this.punch, {super.key, this.last = false, this.onSelfie});

  @override
  Widget build(BuildContext context) {
    final p = punch;
    final color = p.isMark
        ? AppColors.primaryBlue
        : p.isIn
            ? AppColors.success
            : AppColors.accentOrange;
    final title = p.isMark ? 'Marked by supervisor'.tr : (p.isIn ? 'Punch in'.tr : 'Punch out'.tr);
    final where = p.siteName != null && !p.outsideSite ? p.siteName : p.address;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 22,
          child: Column(children: [
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            if (!last) Expanded(child: Container(width: 2, color: AppColors.border)),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(clock(p.time),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: p.superseded ? AppColors.textHint : AppColors.textPrimary,
                      decoration: p.superseded ? TextDecoration.lineThrough : null,
                    )),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13),
                      overflow: TextOverflow.ellipsis),
                ),
                if (p.hasSelfie && onSelfie != null)
                  InkWell(
                    onTap: onSelfie,
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.face_retouching_natural, size: 18, color: AppColors.textSecondary),
                    ),
                  ),
                if (p.hasLocation)
                  InkWell(
                    onTap: () => openMap(p.latitude!, p.longitude!),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.map_outlined, size: 18, color: AppColors.primaryBlue),
                    ),
                  ),
              ]),
              if (where != null) ...[
                const SizedBox(height: 2),
                Text(where, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary), maxLines: 2),
              ],
              if (p.note != null && (p.isMark || p.source == 'CORRECTION' || p.source == 'SYSTEM')) ...[
                const SizedBox(height: 2),
                Text(p.note!.tr, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (p.source != null && p.source != 'APP' && p.sourceLabel != null)
                  FlagChip(p.sourceLabel!, color: AppColors.primaryBlue, icon: Icons.info_outline),
                if (p.outsideSite) FlagChip('Outside site'.tr, color: AppColors.warning, icon: Icons.wrong_location_outlined),
                if (p.offline) FlagChip('Sent later'.tr, color: AppColors.textSecondary, icon: Icons.cloud_off_outlined),
                if (p.mocked) FlagChip('Fake location'.tr, color: AppColors.error, icon: Icons.gpp_maybe_outlined),
                if (p.superseded) FlagChip('Replaced by correction'.tr, color: AppColors.textHint, icon: Icons.history),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Grey centred message for empty lists and errors, with an optional retry.
class AttendanceEmpty extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;
  const AttendanceEmpty({super.key, required this.icon, required this.text, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 44, color: AppColors.textHint),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: Text('Try again'.tr)),
        ],
      ]),
    );
  }
}
