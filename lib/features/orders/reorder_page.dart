import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-30 — Recommander une commande passée.
class ReorderPage extends StatefulWidget {
  const ReorderPage({super.key});

  @override
  State<ReorderPage> createState() => _ReorderPageState();
}

class _ReorderPageState extends State<ReorderPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = context.read<OrderController>();
      if (c.state == LoadState.idle) c.load();
    });
  }

  Future<void> _reorder(CustomerOrder order) async {
    final cart = context.read<CartController>();
    if (!cart.isEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Remplacer le panier ?'),
          content: const Text(
            'Cette commande remplacera les articles actuels. Les prix et disponibilités seront vérifiés.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Remplacer'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    try {
      await cart.reorder(order.id);
      if (mounted) context.go(AppRoutes.cart);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              cart.syncError ??
                  'Commande indisponible. Le panier est conservé.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderController>();
    final t = Theme.of(context).textTheme;
    final past = orders.past;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Recommander')),
      body: switch (orders.state) {
        LoadState.loading || LoadState.idle => const Padding(
          padding: EdgeInsets.all(AppSpacing.m),
          child: CatalogSkeleton(itemCount: 2),
        ),
        LoadState.error => AppStateMessage(
          icon: Icons.wifi_off,
          tone: AppStateTone.danger,
          title: 'Chargement impossible',
          message: orders.error ?? 'Erreur inconnue.',
          actionLabel: 'Réessayer',
          onAction: () => context.read<OrderController>().load(),
        ),
        LoadState.ready when past.isEmpty && orders.nextCursor == null =>
          AppStateMessage(
            icon: Icons.replay_outlined,
            title: 'Aucune commande passée',
            message:
                'Tes commandes terminées pourront être relancées en un appui.',
            actionLabel: 'Découvrir le menu',
            onAction: () => context.go(AppRoutes.home),
          ),
        LoadState.ready => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            AppSpacing.s,
            AppSpacing.m,
            AppSpacing.l,
          ),
          children: [
            ...past.map(
              (o) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Commande n° ${Formatters.shortId(o.id)}',
                              style: t.titleSmall,
                            ),
                          ),
                          Text(
                            Formatters.price(o.total),
                            style: t.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Formatters.dateTime(o.createdAt),
                        style: t.labelSmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s + 2),
                      Row(
                        children: [
                          ...o.items
                              .take(3)
                              .map(
                                (i) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FoodImage(
                                    asset: i.imageAsset,
                                    width: 42,
                                    height: 42,
                                    radius: AppRadius.sm,
                                  ),
                                ),
                              ),
                          Expanded(
                            child: Text(
                              o.items
                                  .map((i) => '${i.quantity}× ${i.productName}')
                                  .join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodySmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s + 2),
                      ElevatedButton.icon(
                        onPressed: () => _reorder(o),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text('Recommander'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (orders.nextCursor != null)
              OutlinedButton(
                onPressed: orders.loadingMore ? null : orders.loadMore,
                child: const Text('Charger la suite'),
              ),
          ],
        ),
      },
    );
  }
}
