import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// "Post on Marketplace" button that tucks itself away so it never covers card actions.
///
/// Expanded: the usual pill with icon + label. Collapsed: a small tab docked half-way off
/// the right edge, showing only a chevron and "+". Tapping the tab slides the full button
/// back out; tapping the full button opens the post menu.
class CollapsiblePostButton extends StatelessWidget {
  final bool collapsed;
  final VoidCallback onPressed;
  final VoidCallback onExpand;

  const CollapsiblePostButton({
    super.key,
    required this.collapsed,
    required this.onPressed,
    required this.onExpand,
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
      label: collapsed ? 'Show post button' : 'Post on Marketplace',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        width: collapsed ? _collapsedWidth : _expandedWidth,
        height: _height,
        transform: Matrix4.translationValues(collapsed ? _edgeMargin : 0, 0, 0),
        decoration: BoxDecoration(
          color: AppColors.primaryBlue,
          borderRadius: collapsed
              ? const BorderRadius.horizontal(left: Radius.circular(_height / 2))
              : BorderRadius.circular(_height / 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryBlue.withValues(alpha: collapsed ? 0.25 : 0.35),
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
                      ? const Padding(
                          key: ValueKey('collapsed'),
                          padding: EdgeInsets.only(left: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.chevron_left, color: Colors.white, size: 18),
                              Icon(Icons.add, color: Colors.white, size: 20),
                            ],
                          ),
                        )
                      : const Row(
                          key: ValueKey('expanded'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Post on Marketplace',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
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
