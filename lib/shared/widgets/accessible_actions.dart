import 'package:flutter/material.dart';

import 'package:miadounou/theme.dart';

/// Local action contrast for corrected transactional surfaces. Brand backgrounds
/// and the rest of the application's existing theme remain unchanged.
class AccessibleActions extends StatelessWidget {
  const AccessibleActions({super.key, required this.child});
  final Widget child;
  static const action = AppColors.action;
  static const error = Color(0xFFB3261E);
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabledColor = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled) ? null : action,
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: action, error: error),
        chipTheme: theme.chipTheme.copyWith(selectedColor: action),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: (theme.elevatedButtonTheme.style ?? const ButtonStyle())
              .copyWith(backgroundColor: enabledColor),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: (theme.filledButtonTheme.style ?? const ButtonStyle())
              .copyWith(backgroundColor: enabledColor),
        ),
        textButtonTheme: TextButtonThemeData(
          style: (theme.textButtonTheme.style ?? const ButtonStyle()).copyWith(
            foregroundColor: enabledColor,
          ),
        ),
      ),
      child: child,
    );
  }
}
