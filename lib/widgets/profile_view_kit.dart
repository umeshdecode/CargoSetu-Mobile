import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' show Trans;

/// Building blocks for read-only "profile" screens (my profile, company profile).
/// They follow the quotation builder look: white cards with a tinted icon, sections that
/// fold to a one-line summary, and label/value rows that say "Not added" when empty.

/// A card that folds to its header and a one-line [summary]. Tap the header to open or fold.
class ProfileFoldSection extends StatefulWidget {
  final IconData icon;
  final String title;
  final String summary;
  final bool initiallyOpen;
  final Color? accent;
  final List<Widget> children;

  const ProfileFoldSection({
    super.key,
    required this.icon,
    required this.title,
    required this.summary,
    required this.children,
    this.initiallyOpen = false,
    this.accent,
  });

  @override
  State<ProfileFoldSection> createState() => _ProfileFoldSectionState();
}

class _ProfileFoldSectionState extends State<ProfileFoldSection> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _open ? null : () => setState(() => _open = true),
      child: AppFormSection(
        icon: widget.icon,
        title: widget.title,
        subtitle: widget.summary.isEmpty ? null : widget.summary,
        accent: widget.accent,
        showBody: _open,
        trailing: IconButton(
          tooltip: _open ? 'Fold @title'.trParams({'title': '${widget.title}'}) : 'Open @title'.trParams({'title': '${widget.title}'}),
          visualDensity: VisualDensity.compact,
          icon: Icon(_open ? Icons.expand_less : Icons.expand_more, color: AppColors.textSecondary),
          onPressed: () => setState(() => _open = !_open),
        ),
        children: widget.children,
      ),
    );
  }
}

/// One label/value line with a small icon. Empty values show a grey "Not added".
/// [copyable] adds a copy button (GSTIN, PAN, account numbers, IFSC, UPI).
class ProfileInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final bool copyable;
  final Widget? trailing;
  final String emptyText;

  const ProfileInfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.copyable = false,
    this.trailing,
    this.emptyText = 'Not added',
  });

  @override
  Widget build(BuildContext context) {
    final text = value?.trim() ?? '';
    final empty = text.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.bgLight,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Icon(icon, size: 18, color: AppColors.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  empty ? emptyText : text,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.3,
                    color: empty ? AppColors.textHint : AppColors.textPrimary,
                    fontWeight: empty ? FontWeight.w400 : FontWeight.w600,
                    fontStyle: empty ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
          if (copyable && !empty)
            IconButton(
              tooltip: 'Copy @label'.trParams({'label': '$label'}),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 18, color: AppColors.textHint),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                ScaffoldMessenger.maybeOf(context)
                  ?..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    content: Text('@label copied'.trParams({'label': '$label'})),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ));
              },
            ),
        ],
      ),
    );
  }
}

/// Small rounded label, used on the header cards ("Owner", "GST registered").
class ProfileChip extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  final bool onDark;

  const ProfileChip(this.text, {super.key, this.icon, this.color = AppColors.primaryBlue, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.16) : color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: onDark ? Colors.white.withValues(alpha: 0.25) : color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg, letterSpacing: 0.2)),
          ),
        ],
      ),
    );
  }
}

/// Round white button with an icon and a caption under it (Call, WhatsApp, Email...).
class ProfileQuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const ProfileQuickAction({super.key, required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(height: 6),
              Text(label,
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Orange card listing what is still missing, with a button to fix it.
class ProfileMissingCard extends StatelessWidget {
  final String title;
  final List<String> items;
  final String actionLabel;
  final VoidCallback onAction;

  const ProfileMissingCard({
    super.key,
    required this.title,
    required this.items,
    required this.onAction,
    this.actionLabel = 'Complete now',
  });

  @override
  Widget build(BuildContext context) {
    const fg = Color(0xFF9A3412);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.accentOrangeLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.task_alt_rounded, size: 20, color: AppColors.accentOrange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in items) ProfileChip(item, icon: Icons.add_rounded, color: AppColors.accentOrange),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: AppColors.accentOrange),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin divider between rows inside a section.
class ProfileRowDivider extends StatelessWidget {
  const ProfileRowDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, indent: 46, color: Color(0xFFF1F5F9));
}

/// Shared styles for the profile screens.
class ProfileStyle {
  ProfileStyle._();

  static const double gap = 14;
  static const EdgeInsets pagePadding = EdgeInsets.fromLTRB(16, 16, 16, 32);
  static const Color border = AppFormStyle.border;

  /// Turns "#1E40AF" into a colour, or null when it is not a 6-digit hex.
  static Color? hexColor(String? hex) {
    final h = hex?.trim() ?? '';
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(h)) return null;
    return Color(int.parse('FF${h.substring(1)}', radix: 16));
  }

  /// A darker shade of [c] for the second stop of a header gradient.
  static Color darker(Color c, [double amount = 0.22]) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0)).toColor();
  }
}
