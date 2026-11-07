import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';
import 'package:miadounou/features/orders/order_actions.dart';

/// EX-28 — Liste des commandes (en cours / historique).
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = context.read<OrderController>();
      if (controller.state == LoadState.idle) controller.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderController>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Mes commandes'),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.secondaryText,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'En cours'),
              Tab(text: 'Historique'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => context.read<OrderController>().load(),
            ),
          ],
        ),
        body: orders.orders.isNotEmpty
            ? Column(
                children: [
                  if (orders.state == LoadState.loading)
                    const LinearProgressIndicator(),
                  if (orders.listStale) ...[
                    AppNotice(
                      tone: AppNoticeTone.warning,
                      title: 'Commandes à actualiser',
                      message:
                          'Dernière lecture réussie : ${Formatters.dateTime(orders.listLastSuccessfulRead!)}. Les commandes reçues sont conservées.',
                    ),
                    TextButton(
                      onPressed: orders.load,
                      child: const Text('Réessayer'),
                    ),
                  ],
                  Expanded(
                    child: TabBarView(
                      children: [
                        _OrderList(
                          orders: orders.active,
                          emptyTitle: 'Aucune commande en cours',
                          emptyMessage: 'Tes commandes actives apparaîtront ici avec leur suivi.',
                        ),
                        _OrderList(
                          orders: orders.past,
                          emptyTitle: 'Historique vide',
                          emptyMessage: 'Tes commandes livrées et annulées seront listées ici.',
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : switch (orders.state) {
                LoadState.loading || LoadState.idle => const Padding(
                  padding: EdgeInsets.all(AppSpacing.m),
                  child: CatalogSkeleton(itemCount: 3),
                ),
                LoadState.error => AppStateMessage(
                  icon: Icons.wifi_off,
                  tone: AppStateTone.danger,
                  title: 'Chargement impossible',
                  message: orders.error ?? 'Erreur inconnue.',
                  actionLabel: 'Réessayer',
                  onAction: () => context.read<OrderController>().load(),
                ),
                LoadState.ready => TabBarView(
                  children: [
                    _OrderList(
                      orders: orders.active,
                      emptyTitle: 'Aucune commande en cours',
                      emptyMessage: 'Tes commandes actives apparaîtront ici avec leur suivi.',
                    ),
                    _OrderList(
                      orders: orders.past,
                      emptyTitle: 'Historique vide',
                      emptyMessage: 'Tes commandes livrées et annulées seront listées ici.',
                    ),
                  ],
                ),
              },
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  const _OrderList({
    required this.orders,
    required this.emptyTitle,
    required this.emptyMessage,
  });
  final List<DemoOrder> orders;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OrderController>();
    if (orders.isEmpty && controller.nextCursor == null) {
      return AppStateMessage(
        icon: Icons.receipt_long_outlined,
        title: emptyTitle,
        message: emptyMessage,
        actionLabel: 'Découvrir le menu',
        onAction: () => context.go(AppRoutes.home),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => context.read<OrderController>().load(),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          ...orders.map(
            (o) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: OrderCard(order: o),
            ),
          ),
          if (controller.error != null) Text(controller.error!),
          if (controller.nextCursor != null)
            OutlinedButton(
              onPressed: controller.loadingMore ? null : controller.loadMore,
              child: Text(
                controller.loadingMore ? 'Chargement…' : 'Charger la suite',
              ),
            ),
          if (AppEnvironment.useDemoData) const Center(child: DemoDataBadge()),
          const SizedBox(height: AppSpacing.l),
        ],
      ),
    );
  }
}

/// Order summary card with status pill and quick actions.
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order});
  final DemoOrder order;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      onTap: () => context.push('${AppRoutes.orderDetail}/${order.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(order.id, style: t.titleSmall)),
              OrderStatusPill(order: order),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            Formatters.dateTime(order.createdAt),
            style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
          ),
          if (order.simulatedPayment) ...[
            const SizedBox(height: AppSpacing.s),
            Text('Paiement simulé — aucun débit', style: t.bodySmall),
          ],
          const SizedBox(height: AppSpacing.s + 4),
          Row(
            children: [
              ...order.items
                  .take(3)
                  .map(
                    (i) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FoodImage(
                        asset: i.imageAsset,
                        width: 44,
                        height: 44,
                        radius: AppRadius.sm,
                      ),
                    ),
                  ),
              Expanded(
                child: Text(
                  order.items
                      .map((i) => '${i.quantity}× ${i.productName}')
                      .join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          OrderActions(order: order),
          Row(
            children: [
              Expanded(
                child: Text(
                  Formatters.price(order.total),
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              if (!order.isTerminated)
                TextButton.icon(
                  onPressed: () =>
                      context.push('${AppRoutes.tracking}/${order.id}'),
                  icon: const Icon(Icons.delivery_dining_outlined, size: 17),
                  label: const Text('Suivre'),
                )
              else
                TextButton.icon(
                  onPressed: () =>
                      context.push('${AppRoutes.orderDetail}/${order.id}'),
                  icon: const Icon(Icons.receipt_outlined, size: 17),
                  label: const Text('Facture'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({super.key, required this.order});
  final DemoOrder order;

  @override
  Widget build(BuildContext context) {
    final (label, color) = order.orderStatus == OrderStatus.cancelled
        ? ('Annulée', AppColors.danger)
        : !order.isTerminated && order.paymentStatus == PaymentStatus.pending
        ? ('Paiement en attente', AppColors.warning)
        : switch (order.deliveryStatus) {
            DeliveryStatus.delivered => ('Livrée', AppColors.success),
            DeliveryStatus.cancelled => ('Annulée', AppColors.danger),
            DeliveryStatus.onTheWay => ('En route', AppColors.primary),
            DeliveryStatus.assigned => ('Coursier assigné', AppColors.primary),
            DeliveryStatus.waiting => (
              order.productionStatus.label,
              AppColors.warning,
            ),
            _ => (order.deliveryStatus.label, AppColors.warning),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}
