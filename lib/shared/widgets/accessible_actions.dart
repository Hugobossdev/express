import 'package:flutter/material.dart';

import 'package:miadounou/theme.dart';

/// Readable action colours (ink text, chips) on transactional surfaces.
class AccessibleActions extends StatelessWidget {
  const AccessibleActions({super.key, required this.child});
  final Widget child;
  static const action = AppColors.action;
  static const error = AppColors.danger;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Buttons keep the app theme: vivid deep orange with a bold label, and
    // the peach disabled fill (the old ink override fell back to grey).
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: action, error: error),
        chipTheme: theme.chipTheme.copyWith(selectedColor: action),
      ),
      child: child,
    );
  }
}
