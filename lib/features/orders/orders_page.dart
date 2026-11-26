import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/motion.dart';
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

    const tabs = TabBarView(
      children: [
        _OrderList(
          active: true,
          emptyTitle: 'Aucune commande en cours',
          emptyMessage:
              'Tes commandes actives apparaîtront ici avec leur suivi.',
        ),
        _OrderList(
          active: false,
          emptyTitle: 'Historique vide',
          emptyMessage: 'Tes commandes livrées et annulées seront listées ici.',
        ),
      ],
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Mes commandes'),
          bottom: const _OrderTabs(),
          actions: [
            IconButton(
              tooltip: 'Actualiser les commandes',
              icon: const Icon(Icons.refresh),
              onPressed: () => context.read<OrderController>().load(),
            ),
          ],
        ),
        // One entrance for both tabs: swiping between them replays nothing.
        body: EntranceGroup(
          child: orders.orders.isNotEmpty
              ? Column(
                  children: [
                    if (orders.state == LoadState.loading)
                      const LinearProgressIndicator(
                        minHeight: 3,
                        backgroundColor: AppColors.border,
                      ),
                    if (orders.listStale)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.m,
                          AppSpacing.s,
                          AppSpacing.m,
                          0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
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
                        ),
                      ),
                    const Expanded(child: tabs),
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
                  LoadState.ready => tabs,
                },
        ),
      ),
    );
  }
}

/// The two lists as a segmented control: the current one sits on a white
/// thumb, and its label is bolder, so colour is not the only cue.
class _OrderTabs extends StatelessWidget implements PreferredSizeWidget {
  const _OrderTabs();

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final label = Theme.of(context).textTheme.labelLarge;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        0,
        AppSpacing.m,
        AppSpacing.s + 4,
      ),
      child: Container(
        height: 56, // 48 px d'onglet + 2 × 4 px de marge
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: TabBar(
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: AppShadows.soft,
          ),
          splashBorderRadius: BorderRadius.circular(AppRadius.pill),
          labelColor: AppColors.action,
          unselectedLabelColor: AppColors.ink,
          labelStyle: label?.copyWith(fontWeight: FontWeight.w600),
          unselectedLabelStyle: label?.copyWith(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(height: 48, text: 'En cours'),
            Tab(height: 48, text: 'Historique'),
          ],
        ),
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  const _OrderList({
    required this.active,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  /// Orders in progress, or the history.
  final bool active;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OrderController>();
    final orders = active ? controller.active : controller.past;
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
          for (final (index, order) in orders.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: EntranceItem(
                index: index,
                child: OrderCard(order: order),
              ),
            ),
          if (controller.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: AppNotice(
                tone: AppNoticeTone.danger,
                icon: Icons.error_outline,
                message: controller.error!,
              ),
            ),
          if (controller.nextCursor != null)
            OutlinedButton(
              onPressed: controller.loadingMore ? null : controller.loadMore,
              child: Text(
                controller.loadingMore ? 'Chargement…' : 'Charger la suite',
              ),
            ),
          const SizedBox(height: AppSpacing.l),
        ],
      ),
    );
  }
}

/// One order at a glance: where it stands, what was ordered, what it cost
/// and the next thing to do with it.
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order});
  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      onTap: () => context.push('${AppRoutes.orderDetail}/${order.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // On a narrow phone the date drops under a long status.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                OrderStatusPill(order: order),
                Text(
                  Formatters.dateTime(order.createdAt),
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s + 4),
          Row(
            children: [
              if (order.items.isNotEmpty) ...[
                _ItemThumbs(items: order.items),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (order.items.isNotEmpty)
                      Text(
                        order.items
                            .map((i) => '${i.quantity}× ${i.productName}')
                            .join(', '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(fontSize: 14),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      'Commande n° ${Formatters.shortId(order.id)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.labelSmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (order.simulatedPayment) ...[
            const SizedBox(height: AppSpacing.s + 2),
            Row(
              children: [
                const Icon(
                  Icons.science_outlined,
                  size: 16,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Paiement simulé, aucun débit',
                    style: t.bodySmall?.copyWith(color: AppColors.text),
                  ),
                ),
              ],
            ),
          ],
          const Divider(height: 24),
          OrderActions(order: order),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Formatters.price(order.total),
                    maxLines: 1,
                    style: t.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              if (!order.isTerminated)
                FilledButton.icon(
                  onPressed: () =>
                      context.push('${AppRoutes.tracking}/${order.id}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.white,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                    textStyle: t.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: const Icon(Icons.delivery_dining_outlined, size: 18),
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

/// Up to three dishes of the order, overlapping, then "+N" for the rest.
class _ItemThumbs extends StatelessWidget {
  const _ItemThumbs({required this.items});
  final List<OrderItem> items;

  static const double _size = 46;
  static const double _step = 30;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(3).toList();
    final extra = items.length - shown.length;
    final count = shown.length + (extra > 0 ? 1 : 0);
    Widget framed(Widget child) => Container(
      width: _size,
      height: _size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.sm + 2),
      ),
      child: child,
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: _size + _step * (count - 1),
        height: _size,
        child: Stack(
          children: [
            for (final (i, item) in shown.indexed)
              Positioned(
                left: i * _step,
                child: framed(
                  FoodImage(
                    asset: item.imageAsset,
                    width: _size - 4,
                    height: _size - 4,
                    radius: AppRadius.sm,
                  ),
                ),
              ),
            if (extra > 0)
              Positioned(
                left: shown.length * _step,
                child: framed(
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Center(
                      child: Text(
                        '+$extra',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: AppColors.action,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Where the order stands, in one short label. The dot carries the colour;
/// the label stays in ink so it reads on every tint.
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({super.key, required this.order});
  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final (label, color) = order.orderStatus == OrderStatus.cancelled
        ? ('Annulée', AppColors.danger)
        : !order.isTerminated && order.paymentStatus == PaymentStatus.pending
        ? ('Paiement en attente', AppColors.warning)
        : switch (order.deliveryStatus) {
            DeliveryStatus.delivered => ('Livrée', AppColors.success),
            DeliveryStatus.cancelled => ('Annulée', AppColors.danger),
            DeliveryStatus.onTheWay => ('En route', AppColors.action),
            DeliveryStatus.assigned => ('Livreur assigné', AppColors.action),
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
