import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// A FAB that tucks itself away so it never covers list content below it.
///
/// Expanded: the usual pill with icon + label. Collapsed: a small tab docked half-way off
/// the right edge, showing a chevron and the caller's icon. Tapping the tab slides the full
/// button back out; tapping the full button runs [onPressed].
class CollapsibleActionButton extends StatelessWidget {
  final bool collapsed;
  final VoidCallback onPressed;
  final VoidCallback onExpand;
  final IconData icon;
  final String label;
  final Color backgroundColor;

  const CollapsibleActionButton({
    super.key,
    required this.collapsed,
    required this.onPressed,
    required this.onExpand,
    required this.icon,
    required this.label,
    required this.backgroundColor,
  });

  static const double _expandedWidth = 214;
  static const double _collapsedWidth = 56;
  static const double _height = 52;

  /// The FAB slot sits 16 px from the screen edge; collapsed, push the tab into that
  /// margin so it hugs the edge and reads as "tucked in".
  static const double _edgeMargin = 16;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: collapsed ? 'Show @label button'.trParams({'label': '$label'}) : label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        width: collapsed ? _collapsedWidth : _expandedWidth,
        height: _height,
        transform: Matrix4.translationValues(collapsed ? _edgeMargin : 0, 0, 0),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: collapsed
              ? const BorderRadius.horizontal(left: Radius.circular(_height / 2))
              : BorderRadius.circular(_height / 2),
          boxShadow: [
            BoxShadow(
              color: backgroundColor.withValues(alpha: collapsed ? 0.25 : 0.35),
              blurRadius: collapsed ? 6 : 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: collapsed
                ? const BorderRadius.horizontal(left: Radius.circular(_height / 2))
                : BorderRadius.circular(_height / 2),
            onTap: collapsed ? onExpand : onPressed,
            child: ClipRect(
              // Lets the label keep its natural width while the pill animates, so the
              // transition never throws a RenderFlex overflow.
              child: OverflowBox(
                minWidth: 0,
                maxWidth: _expandedWidth,
                alignment: collapsed ? Alignment.centerLeft : Alignment.center,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(scale: anim, child: child),
                  ),
                  child: collapsed
                      ? Padding(
                          key: const ValueKey('collapsed'),
                          padding: const EdgeInsets.only(left: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.chevron_left, color: Colors.white, size: 18),
                              Icon(icon, color: Colors.white, size: 20),
                            ],
                          ),
                        )
                      : Row(
                          key: const ValueKey('expanded'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: Colors.white, size: 20),
                            const SizedBox(width: 8),
                            // Long labels (e.g. in Hindi or with large system fonts) shrink instead of overflowing.
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
