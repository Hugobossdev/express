import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Dashboard entry to the EXPRESS tracking of the most recent active order.
/// Hidden when no order is in progress; status comes from the Core API.
class ActiveOrderBanner extends StatelessWidget {
  const ActiveOrderBanner({super.key});

  OrderController? _orders(BuildContext context) {
    try {
      return Provider.of<OrderController>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _orders(context)?.active ?? const [];
    if (active.isEmpty) return const SizedBox.shrink();
    final order = active.reduce(
      (a, b) => a.createdAt.isAfter(b.createdAt) ? a : b,
    );
    final t = Theme.of(context).textTheme;
    final status = expressStatusLabel(expressCustomerStatus(order, null));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s,
        AppSpacing.m,
        0,
      ),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delivery_dining_outlined,
                    size: 22,
                    color: AppColors.action,
                  ),
                ),
                const SizedBox(width: 12),
                // The status is the news; "Commande en cours" only frames it.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Commande en cours',
                        style: t.labelMedium?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      Text(
                        status,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(fontSize: 15),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('home-track-active-order'),
                  onPressed: () =>
                      context.push('${AppRoutes.tracking}/${order.id}'),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 20),
                  label: const Text('Suivre'),
                ),
              ],
            ),
            // Help where a problem with the order shows up, not only in
            // the account.
            Padding(
              padding: const EdgeInsets.only(left: 52),
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.helpCenter),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  textStyle: t.labelMedium,
                ),
                icon: const Icon(Icons.support_agent_outlined, size: 18),
                label: const Text('Besoin d\'aide ?'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
