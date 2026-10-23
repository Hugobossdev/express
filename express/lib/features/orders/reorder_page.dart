import 'package:flutter/material.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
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
  bool _reordering = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = context.read<OrderController>();
      if (c.state == LoadState.idle) c.load();
    });
  }

  Future<void> _reorder(DemoOrder order) async {
    if (_reordering) return;
    if (!AppEnvironment.useDemoData) {
      final cart = context.read<CartController>();
      final orders = context.read<OrderController>();
      setState(() => _reordering = true);
      try {
        await cart.reorder(() => orders.reorder(order.id));
        if (!mounted) return;
        context.go(AppRoutes.cart);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Impossible de recommander : $error')),
          );
        }
      } finally {
        if (mounted) setState(() => _reordering = false);
      }
      return;
    }
    final catalog = context.read<CatalogController>();
    final cart = context.read<CartController>();
    var added = 0;
    var skipped = 0;
    for (final item in order.items) {
      final product = catalog.products
          .where((p) => p.name == item.productName && p.available)
          .toList();
      if (product.isEmpty) {
        skipped++;
        continue;
      }
      await cart.addItem(
        CartItem.fromBuilder(
          id: 'ci_${DateTime.now().microsecondsSinceEpoch}_$added',
          product: product.first,
          variant: null,
          modifiers: const [],
          quantity: item.quantity,
          note: item.details.isEmpty ? null : item.details,
        ),
      );
      added++;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          skipped == 0
              ? '$added article(s) ajouté(s) au panier'
              : '$added ajouté(s), $skipped indisponible(s)',
        ),
      ),
    );
    if (added > 0) context.go(AppRoutes.cart);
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
        LoadState.ready when past.isEmpty => AppStateMessage(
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
                          Expanded(child: Text(o.id, style: t.titleSmall)),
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
                        onPressed: _reordering ? null : () => _reorder(o),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: Text(
                          AppEnvironment.useDemoData
                              ? 'Recommander'
                              : 'Remplacer le panier par cette commande',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Center(child: DemoDataBadge()),
          ],
        ),
      },
    );
  }
}
