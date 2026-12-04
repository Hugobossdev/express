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
import 'package:miadounou/features/orders/express_tracking.dart';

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
          // Bold white label on deep orange: large text (3.8:1 >= 3:1).
          indicator: BoxDecoration(
            color: AppColors.primaryDeep,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: AppShadows.soft,
          ),
          splashBorderRadius: BorderRadius.circular(AppRadius.pill),
          labelColor: Colors.white,
          unselectedLabelColor: AppColors.ink,
          labelStyle: label?.copyWith(fontWeight: FontWeight.w700),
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

/// History filter: every finished order, the delivered ones, or the ones that
/// never reached the customer (cancelled or failed delivery).
enum HistoryFilter { all, delivered, notDelivered }

String _fold(String s) {
  const from = 'àâäáãèéêëìíîïòóôöõùúûüçñœ';
  const to = 'aaaaaeeeeiiiiooooouuuucno';
  final out = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    out.write(i < 0 ? c : to[i]);
  }
  return out.toString();
}

/// Orders of [orders] matching [query] (dish name, order number or date as
/// shown on the card, accents and case ignored) and [filter].
List<CustomerOrder> filterHistory(
  List<CustomerOrder> orders, {
  String query = '',
  HistoryFilter filter = HistoryFilter.all,
}) {
  final words = _fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return [
    for (final order in orders)
      if (switch (filter) {
            HistoryFilter.all => true,
            HistoryFilter.delivered =>
              expressCustomerStatus(order, null) == 'delivered',
            HistoryFilter.notDelivered =>
              expressCustomerStatus(order, null) != 'delivered',
          } &&
          words.every(
            _fold(
              [
                ...order.items.map((i) => i.productName),
                Formatters.shortId(order.id),
                Formatters.dateTime(order.createdAt),
              ].join(' '),
            ).contains,
          ))
        order,
  ];
}

class _OrderList extends StatefulWidget {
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
  State<_OrderList> createState() => _OrderListState();
}

class _OrderListState extends State<_OrderList> {
  final _search = TextEditingController();
  HistoryFilter _filter = HistoryFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OrderController>();
    final all = widget.active ? controller.active : controller.past;
    if (all.isEmpty && controller.nextCursor == null) {
      return AppStateMessage(
        icon: Icons.receipt_long_outlined,
        title: widget.emptyTitle,
        message: widget.emptyMessage,
        actionLabel: 'Découvrir le menu',
        onAction: () => context.go(AppRoutes.home),
      );
    }
    final narrowed =
        !widget.active &&
        (_search.text.trim().isNotEmpty || _filter != HistoryFilter.all);
    final orders = widget.active
        ? all
        : filterHistory(all, query: _search.text, filter: _filter);
    final t = Theme.of(context).textTheme;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => context.read<OrderController>().load(),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          if (!widget.active) ...[
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Plat, n° de commande ou date',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer la recherche',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: AppSpacing.s,
              children: [
                for (final (filter, label) in const [
                  (HistoryFilter.all, 'Toutes'),
                  (HistoryFilter.delivered, 'Livrées'),
                  (HistoryFilter.notDelivered, 'Annulées ou non livrées'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s + 4),
            // Search runs on the pages already loaded: say so instead of
            // pretending older orders do not exist.
            if (narrowed && controller.nextCursor != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                child: Text(
                  'Recherche parmi les ${all.length} commandes chargées. '
                  'Charge la suite pour chercher plus loin.',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ),
            if (narrowed && orders.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                child: AppNotice(
                  tone: AppNoticeTone.info,
                  icon: Icons.search_off,
                  message: 'Aucune commande ne correspond.',
                ),
              ),
          ],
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
                    backgroundColor: AppColors.primaryDeep,
                    foregroundColor: AppColors.white,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                    textStyle: t.labelLarge,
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
    // Same server status and wording as the tracking page and the banner.
    final status = expressCustomerStatus(order, null);
    final label = expressStatusLabel(status);
    final color = switch (expressStatusTone(status)) {
      ExpressTone.waiting => AppColors.warning,
      ExpressTone.progress => AppColors.action,
      ExpressTone.success => AppColors.success,
      ExpressTone.problem => AppColors.danger,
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
