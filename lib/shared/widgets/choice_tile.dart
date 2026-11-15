import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// One option of an exclusive choice (variant, payment method, delivery
/// time): a full-width bordered row.
///
/// The selected option carries the action colour, a soft fill and a filled
/// radio mark, so colour is never the only cue. [child] holds what this
/// choice needs next (fields, a follow-up action) and only shows while the
/// option is selected.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.trailing,
    this.enabled = true,
    this.child,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  /// Shown before the title (an operator badge). The radio mark then moves
  /// to the end of the row.
  final Widget? leading;

  /// Shown after the title (a price difference).
  final Widget? trailing;
  final bool enabled;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mark = Icon(
      selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      size: 22,
      color: selected
          ? AppColors.action
          : enabled
          ? AppColors.secondaryText
          : AppColors.border,
    );
    final details = child;
    return Material(
      color: selected ? AppColors.surfaceSoft : AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: selected ? AppColors.action : AppColors.border,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            inMutuallyExclusiveGroup: true,
            checked: selected,
            enabled: enabled,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      leading ?? mark,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: t.titleSmall?.copyWith(
                                fontSize: 15,
                                color: enabled
                                    ? AppColors.text
                                    : AppColors.secondaryText,
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                // Grey on the soft fill would sit at the
                                // contrast limit: the selected row uses ink.
                                style: t.bodySmall?.copyWith(
                                  color: selected
                                      ? AppColors.ink
                                      : AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(width: 12),
                        trailing!,
                      ],
                      if (leading != null) ...[
                        const SizedBox(width: 12),
                        mark,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (details != null)
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.base,
              curve: AppMotion.enter,
              alignment: Alignment.topCenter,
              child: selected
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: details,
                    )
                  : const SizedBox(width: double.infinity),
            ),
        ],
      ),
    );
  }
}
