import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/theme.dart';

/// What is left of the budget after each change. Over it, one saving and the
/// right to spend more are offered; nothing changes without a tap.
class BudgetLine extends StatelessWidget {
  const BudgetLine({super.key});

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final left = b.remaining!;
    final over = left < 0;
    final saving = b.savings.firstOrNull;
    final cost = b.budget!.fee + b.totalPrice;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              over
                  ? 'Dépasse ton budget de ${Formatters.price(-left)}'
                  : 'Reste ${Formatters.price(left)} sur ${Formatters.price(b.budget!.cap)}',
              style: t.labelLarge?.copyWith(
                color: over ? AppColors.danger : AppColors.success,
              ),
            ),
          ),
          if (over)
            Wrap(
              spacing: AppSpacing.s,
              children: [
                if (saving != null)
                  TextButton(
                    onPressed: b.submitting ? null : saving.apply,
                    child: Text(
                      '${saving.label} (${Formatters.priceDelta(-saving.saving)})',
                    ),
                  ),
                TextButton(
                  onPressed: b.submitting ? null : b.raiseBudget,
                  child: Text('Passer à ${Formatters.price(cost)}'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
