import '../../core/realtime/order_realtime.dart';
import '../../core/repositories/http_api_client.dart';

import 'package:miadounou/features/orders/delivery_map.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/orders/orders_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';
import 'package:miadounou/features/orders/order_actions.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/features/orders/delivery_proof_card.dart';

/// EX-26 / EX-27 — Suivi de commande.
class OrderTrackingPage extends StatefulWidget {
  const OrderTrackingPage({super.key, required this.orderId});
  final String orderId;

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage>
    with WidgetsBindingObserver {
  bool _paused = false;
  bool _live = false;
  bool _refreshAgain = false;
  OrderRealtime? _realtime;
  Timer? _timer;
  bool _refreshingLiveData = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final c = context.read<OrderController>();
      if (c.state == LoadState.idle) await c.load();
      if (!mounted) return;
      _connectRealtime();
      if (!AppEnvironment.useDemoData) unawaited(_refreshLiveData());
    });
    // Demo mode advances locally; real mode refreshes server-owned status/GPS.
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted || _paused) return;
      final order = context.read<OrderController>().byId(widget.orderId);
      if (order?.isTerminated == true) {
        _realtime?.pause(true);
        return;
      }
      if (AppEnvironment.useDemoData) {
        context.read<OrderController>().advance(widget.orderId);
      } else {
        unawaited(_refreshLiveData());
      }
    });
  }

  void _connectRealtime() {
    _realtime?.dispose();
    _live = false;
    final api = context.read<HttpApiClient?>();
    if (!AppEnvironment.useDemoData && api != null) {
      _realtime = OrderRealtime(
        api,
        widget.orderId,
        onChanged: () => unawaited(_refreshLiveData()),
        onConnection: (value) {
          if (mounted && _live != value) setState(() => _live = value);
        },
      );
      _realtime!.pause(_paused);
    }
  }

  @override
  void didUpdateWidget(covariant OrderTrackingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId) {
      _connectRealtime();
      if (!AppEnvironment.useDemoData) unawaited(_refreshLiveData());
    }
  }

  Future<void> _refreshLiveData() async {
    if (!mounted || _paused) return;
    if (_refreshingLiveData) {
      _refreshAgain = true;
      return;
    }
    _refreshingLiveData = true;
    try {
      final controller = context.read<OrderController>();
      await Future.wait([
        controller.refreshOrder(widget.orderId),
        controller.refreshTracking(widget.orderId),
      ]);
    } catch (error) {
      debugPrint('OrderTrackingPage live refresh failed: $error');
    } finally {
      _refreshingLiveData = false;
      if (mounted && !_paused) {
        if (context
                .read<OrderController>()
                .byId(widget.orderId)
                ?.isTerminated ==
            true) {
          _realtime?.pause(true);
        } else {
          _realtime?.syncToken();
        }
        if (_refreshAgain) {
          _refreshAgain = false;
          unawaited(_refreshLiveData());
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _paused = state != AppLifecycleState.resumed;
    // A finished order has nothing left to stream: keep the socket closed.
    final finished =
        context.read<OrderController>().byId(widget.orderId)?.isTerminated ==
        true;
    _realtime?.pause(_paused || finished);
    if (!_paused && !finished && !AppEnvironment.useDemoData) {
      unawaited(_refreshLiveData());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _realtime?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OrderController>();
    final order = controller.byId(widget.orderId);
    final t = Theme.of(context).textTheme;

    if (order == null &&
        (controller.state == LoadState.loading ||
            controller.state == LoadState.idle)) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Suivi')),
        body: const Padding(
          padding: EdgeInsets.all(AppSpacing.m),
          child: CatalogSkeleton(itemCount: 2),
        ),
      );
    }
    if (order == null &&
        (controller.state == LoadState.error ||
            controller.refreshErrors[widget.orderId] != null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Suivi')),
        body: AppStateMessage(
          icon: Icons.wifi_off,
          title: 'Lecture du suivi impossible',
          message:
              controller.refreshErrors[widget.orderId] ??
              'Impossible de lire les commandes. Réessaie.',
          actionLabel: 'Réessayer',
          onAction: _refreshLiveData,
        ),
      );
    }
    if (order == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Suivi')),
        body: AppStateMessage(
          icon: Icons.search_off_outlined,
          title: 'Commande introuvable',
          message: AppEnvironment.useDemoData
              ? 'Cette commande n\'existe pas dans les données de démonstration.'
              : 'Cette commande n\'est plus accessible ou n\'existe pas.',
          actionLabel: 'Mes commandes',
          onAction: () => context.go(AppRoutes.orders),
        ),
      );
    }

    final liveTracking = controller.tracking[widget.orderId];
    // Server-computed status (EXPRESS status manager); local derivation only in demo.
    final status = expressCustomerStatus(order, liveTracking);
    final step = expressStepIndex(status);
    final courierAssigned = AppEnvironment.useDemoData
        ? step >= 3 && step < 6
        : liveTracking?.hasCourier == true;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Suivi · ${order.id}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.orders),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          if (controller.trackingErrors[widget.orderId] != null) ...[
            AppNotice(
              tone: AppNoticeTone.warning,
              title: 'Position indisponible',
              message: controller.trackingErrors[widget.orderId]!,
            ),
            if (controller.trackingLastSuccessfulRead[widget.orderId] != null)
              Text(
                'Dernière lecture de position : ${Formatters.dateTime(controller.trackingLastSuccessfulRead[widget.orderId]!)}',
              ),
            TextButton(
              onPressed: _refreshLiveData,
              child: const Text('Réessayer la position'),
            ),
          ],
          if (controller.refreshErrors[widget.orderId] != null) ...[
            AppNotice(
              tone: AppNoticeTone.warning,
              title: 'Suivi à actualiser',
              message: controller.refreshErrors[widget.orderId]!,
            ),
            TextButton(
              onPressed: _refreshLiveData,
              child: const Text('Réessayer'),
            ),
          ],
          if (controller.lastSuccessfulRead[widget.orderId] != null)
            Text(
              'Dernière lecture réussie : ${TimeOfDay.fromDateTime(controller.lastSuccessfulRead[widget.orderId]!.toLocal()).format(context)}',
            ),
          _OrderHeader(order: order, statusLabel: expressStatusLabel(status)),
          const SizedBox(height: AppSpacing.s),
          if (status == 'pending_payment')
            const Text('Commande créée · paiement en attente de confirmation'),
          if (!AppEnvironment.useDemoData)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                order.isTerminated
                    ? 'Commande terminée'
                    : controller.stale(widget.orderId)
                    ? 'Derniers états reçus · actualisation en échec'
                    : _live
                    ? 'Suivi en direct connecté'
                    : 'Actualisation automatique toutes les 10 secondes',
              ),
            ),
          LiveDeliveryMap(order: order, position: liveTracking),
          if (!AppEnvironment.useDemoData &&
              positionIsStale(liveTracking?.recordedAt)) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Dernière position connue à ${TimeOfDay.fromDateTime(liveTracking!.recordedAt!.toLocal()).format(context)} · elle peut ne plus être exacte.',
              style: t.bodySmall?.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: AppSpacing.s),
          AppNotice(
            icon: Icons.info_outline,
            message: AppEnvironment.useDemoData
                ? 'Carte illustrative. Aucune position GPS réelle n\'est suivie dans cette démonstration.'
                : liveTracking?.hasCourierPosition == true
                ? 'Position récente du coursier reçue depuis le Core API. Elle est disponible uniquement pendant la livraison autorisée.'
                : 'La position GPS sera affichée uniquement si la mission, la fraîcheur et le consentement du coursier l’autorisent.',
          ),
          const SizedBox(height: AppSpacing.l),
          Row(
            children: [
              Expanded(child: Text('Progression', style: t.titleMedium)),
              OrderStatusPill(order: order),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          OrderTimeline(
            currentStep: step,
            cancelled: status == 'cancelled',
            failed: status == 'delivery_failed',
          ),
          const SizedBox(height: AppSpacing.l),
          if (courierAssigned)
            CourierCard(
              firstName: liveTracking?.courierFirstName,
              vehicleType: liveTracking?.courierVehicleType,
            ),
          if (!AppEnvironment.useDemoData &&
              liveTracking?.hasCourierPosition == true &&
              AppEnvironment.isHttpUrl(
                AppEnvironment.externalMapsSearchUrl,
              )) ...[
            const SizedBox(height: AppSpacing.s),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                AppEnvironment.externalMapPosition(
                  liveTracking!.courierLatitude!,
                  liveTracking.courierLongitude!,
                )!,
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Ouvrir la position dans Maps'),
            ),
          ],
          if (courierAssigned) const SizedBox(height: AppSpacing.m),
          // Code de remise : seulement pendant la livraison (après retrait), jamais en démonstration.
          if (!AppEnvironment.useDemoData &&
              (status == 'picked_up' || status == 'on_the_way') &&
              context.read<HttpApiClient?>() != null) ...[
            DeliveryProofCard(
              orderId: widget.orderId,
              api: context.read<HttpApiClient?>()!,
            ),
            const SizedBox(height: AppSpacing.m),
          ],
          if (liveTracking != null && liveTracking.timeline.isNotEmpty) ...[
            Text('Chronologie', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            OrderChronology(events: liveTracking.timeline),
            const SizedBox(height: AppSpacing.m),
          ],
          Text('Articles', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Column(
              children: [
                for (final item in order.items)
                  SummaryRow(
                    label: '${item.quantity} × ${item.productName}',
                    value: Formatters.price(item.unitPrice * item.quantity),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              children: [
                SummaryRow(
                  label: 'Créneau',
                  value: order.slot ?? 'Au plus vite',
                ),
                SummaryRow(label: 'Adresse', value: order.address.label),
                SummaryRow(label: 'Paiement', value: order.paymentMethodLabel),
                SummaryRow(
                  label: 'Statut du paiement',
                  value: order.paymentStatus.label,
                ),
                const Divider(height: 20),
                SummaryRow(
                  label: 'Total',
                  value: Formatters.price(order.total),
                  emphasize: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          OutlinedButton.icon(
            onPressed: () =>
                context.push('${AppRoutes.orderDetail}/${order.id}'),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('Voir le détail de la commande'),
          ),
          const SizedBox(height: AppSpacing.s),
          OutlinedButton.icon(
            onPressed: () =>
                context.push('${AppRoutes.claim}?commande=${order.id}'),
            icon: const Icon(Icons.report_outlined, size: 18),
            label: const Text('Signaler un problème'),
          ),
          // Tracking is live (OrderRealtime); only the demo needs a manual step.
          if (AppEnvironment.useDemoData && !order.isTerminated) ...[
            const SizedBox(height: AppSpacing.s),
            TextButton.icon(
              onPressed: () =>
                  context.read<OrderController>().advance(order.id),
              icon: const Icon(Icons.fast_forward_rounded, size: 18),
              label: const Text('Avancer la simulation'),
            ),
          ],
          const SizedBox(height: AppSpacing.s),
          if (AppEnvironment.useDemoData)
            const Center(child: DemoDataBadge(label: 'Suivi simulé')),
        ],
      ),
    );
  }
}

/// Vertical timeline of the order progression.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({
    super.key,
    required this.currentStep,
    this.cancelled = false,
    this.failed = false,
  });
  final int currentStep;
  final bool cancelled;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (failed) {
      return const AppNotice(
        tone: AppNoticeTone.danger,
        icon: Icons.report_problem_outlined,
        title: 'Échec de livraison',
        message: 'La livraison n’a pas pu aboutir. Notre équipe vous contacte ; vous pouvez aussi signaler un problème.',
      );
    }
    if (cancelled) {
      return AppNotice(
        tone: AppNoticeTone.danger,
        icon: Icons.cancel_outlined,
        title: 'Commande annulée',
        message: AppEnvironment.useDemoData
            ? 'Cette commande de démonstration a été annulée.'
            : 'Cette commande a été annulée.',
      );
    }
    return Column(
      children: List.generate(kExpressSteps.length, (i) {
        final done = i <= currentStep;
        final active = i == currentStep;
        final last = i == kExpressSteps.length - 1;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: done ? AppColors.primary : AppColors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: done ? AppColors.primary : AppColors.border,
                        width: 2,
                      ),
                    ),
                    child: done
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : const SizedBox.shrink(),
                  ),
                  if (!last)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: i < currentStep
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: last ? 0 : AppSpacing.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kExpressSteps[i].$2,
                        style: t.titleSmall?.copyWith(
                          fontSize: 14.5,
                          color: done
                              ? AppColors.text
                              : AppColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        active && i != kExpressSteps.length - 1
                            ? 'En cours…'
                            : (done ? 'Terminé' : 'À venir'),
                        style: t.labelSmall?.copyWith(
                          color: active
                              ? AppColors.action
                              : AppColors.secondaryText,
                          fontWeight: active
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Real last-mile map. It only renders coordinates authorized by the Core API.
class LiveDeliveryMap extends StatelessWidget {
  const LiveDeliveryMap({super.key, required this.order, this.position});
  final DemoOrder order;
  final TrackingSnapshot? position;
  @override
  Widget build(BuildContext context) =>
      DeliveryMap(order: order, position: position);
}

/// Courier assigned to the order: first name and vehicle type only, as sent
/// by the Core API. No phone number, plate or rating is shown or invented.
class CourierCard extends StatelessWidget {
  const CourierCard({super.key, this.firstName, this.vehicleType});
  final String? firstName;
  final String? vehicleType;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final name = AppEnvironment.useDemoData
        ? 'Koffi (démo)'
        : (firstName?.isNotEmpty == true ? firstName! : 'Votre livreur');
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.surfaceSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_rounded, color: AppColors.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: t.titleSmall?.copyWith(fontSize: 14.5)),
                Text(
                  AppEnvironment.useDemoData
                      ? 'Moto · données de démonstration'
                      : '${vehicleLabel(vehicleType)} · mission en cours',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Real chronology of the order, from the Core API events (oldest first).
class OrderChronology extends StatelessWidget {
  const OrderChronology({super.key, required this.events});
  final List<TrackingEvent> events;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final event in events)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      TimeOfDay.fromDateTime(event.at.toLocal())
                          .format(context),
                      style: t.labelSmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ),
                  Expanded(child: Text(event.label, style: t.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.order, required this.statusLabel});
  final DemoOrder order;
  final String statusLabel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Commande n° ${order.id}', style: t.titleSmall),
          const SizedBox(height: 2),
          Text(
            'Passée le ${Formatters.dateTime(order.createdAt)}',
            style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            statusLabel,
            style: t.titleMedium?.copyWith(color: AppColors.action),
          ),
        ],
      ),
    );
  }
}

/// EX-29 — Détail d'une commande et facture.
class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({super.key, required this.orderId});
  final String orderId;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  bool _loading = true;
  String? _error;
  String get orderId => widget.orderId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<OrderController>().refreshOrder(orderId);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Impossible de charger la commande. Réessaie.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OrderController>();
    final order = controller.byId(orderId);
    final t = Theme.of(context).textTheme;

    if (_loading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Commande')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : AppStateMessage(
                icon: Icons.wifi_off,
                title: 'Chargement impossible',
                message: _error!,
                actionLabel: 'Réessayer',
                onAction: _load,
              ),
      );
    }

    if (order == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Commande')),
        body: AppStateMessage(
          icon: Icons.search_off_outlined,
          title: 'Commande introuvable',
          message: AppEnvironment.useDemoData
              ? 'Impossible de retrouver cette commande de démonstration.'
              : 'Impossible de retrouver cette commande.',
          actionLabel: 'Mes commandes',
          onAction: () => context.go(AppRoutes.orders),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(order.id)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  Formatters.dateTime(order.createdAt),
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ),
              OrderStatusPill(order: order),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Text('Articles', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Column(
              children: [
                ...order.items.map(
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        FoodImage(
                          asset: i.imageAsset,
                          width: 46,
                          height: 46,
                          radius: AppRadius.sm,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${i.quantity}× ${i.productName}',
                                style: t.titleSmall?.copyWith(fontSize: 14),
                              ),
                              if (i.details.isNotEmpty)
                                Text(
                                  i.details,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.bodySmall?.copyWith(
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          Formatters.price(i.lineTotal),
                          style: t.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Text(
            AppEnvironment.useDemoData ? 'Facture (démonstration)' : 'Facture',
            style: t.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Column(
              children: [
                SummaryRow(
                  label: 'Sous-total',
                  value: Formatters.price(order.subtotal),
                ),
                SummaryRow(
                  label: 'Livraison',
                  value: Formatters.price(order.deliveryFee),
                ),
                SummaryRow(
                  label: 'Emballage',
                  value: Formatters.price(order.serviceFee),
                ),
                if (order.discount > 0)
                  SummaryRow(
                    label: 'Remise',
                    value: '- ${Formatters.price(order.discount)}',
                    valueColor: AppColors.success,
                  ),
                const Divider(height: 20),
                SummaryRow(
                  label: 'Total',
                  value: Formatters.price(order.total),
                  emphasize: true,
                ),
                const SizedBox(height: 6),
                SummaryRow(
                  label: 'Statut paiement',
                  value: order.paymentStatus.label,
                ),
                SummaryRow(label: 'Moyen', value: order.paymentMethodLabel),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Text('Livraison', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Column(
              children: [
                SummaryRow(label: 'Adresse', value: order.address.label),
                SummaryRow(label: 'Quartier', value: order.address.district),
                SummaryRow(
                  label: 'Créneau',
                  value: order.slot ?? 'Au plus vite',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          if (!order.isTerminated) OrderActions(order: order),
          if (!order.isTerminated)
            ElevatedButton.icon(
              onPressed: () =>
                  context.push('${AppRoutes.tracking}/${order.id}'),
              icon: const Icon(Icons.delivery_dining_outlined, size: 19),
              label: const Text('Suivre la commande'),
            ),
          const SizedBox(height: AppSpacing.s),
          OutlinedButton.icon(
            onPressed: () =>
                context.push('${AppRoutes.claim}?commande=${order.id}'),
            icon: const Icon(Icons.report_outlined, size: 18),
            label: const Text('Ouvrir une réclamation'),
          ),
          const SizedBox(height: AppSpacing.s),
          if (order.deliveryStatus == DeliveryStatus.delivered)
            OutlinedButton.icon(
              onPressed: () =>
                  context.push('${AppRoutes.reviews}?commande=${order.id}'),
              icon: const Icon(Icons.rate_review_outlined, size: 18),
              label: const Text('Laisser un avis'),
            ),
          const SizedBox(height: AppSpacing.m),
          if (AppEnvironment.useDemoData)
            const Center(
              child: DemoDataBadge(label: 'Facture de démonstration'),
            ),
        ],
      ),
    );
  }
}
