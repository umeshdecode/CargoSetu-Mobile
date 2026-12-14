import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/collapsible_action_button.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// "Post on Marketplace" button that tucks itself away so it never covers card actions.
///
/// Thin wrapper around the shared [CollapsibleActionButton] with marketplace's own
/// color, icon and label.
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

  @override
  Widget build(BuildContext context) {
    return CollapsibleActionButton(
      collapsed: collapsed,
      onPressed: onPressed,
      onExpand: onExpand,
      icon: Icons.add,
      label: 'Post on Marketplace'.tr,
      backgroundColor: AppColors.primaryBlue,
    );
  }
}
