import '../../core/realtime/order_realtime.dart';
import '../../core/repositories/delivery_messages.dart';
import '../../core/repositories/http_api_client.dart';

import 'package:miadounou/features/meals/add_to_week.dart';
import 'package:miadounou/features/orders/delivery_map.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/payment_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/orders/orders_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/theme.dart';
import 'package:miadounou/features/orders/order_actions.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/features/orders/delivery_proof_card.dart';
import 'package:miadounou/features/orders/dish_review_sheet.dart';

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
  String? _lastStatus;
  bool _refreshAgain = false;
  OrderRealtime? _realtime;
  Timer? _timer;
  bool _refreshingLiveData = false;
  int _ticks = 0;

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
      unawaited(_refreshLiveData());
    });
    // Refreshes server-owned status/GPS between realtime events.
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted || _paused) return;
      final order = context.read<OrderController>().byId(widget.orderId);
      if (order?.isTerminated == true) {
        _realtime?.pause(true);
        return;
      }
      // Events already trigger reads while the live channel is up: the poll
      // is then only a safety net, every 30 s instead of 10 s.
      if (_live && ++_ticks % 3 != 0) return;
      unawaited(_refreshLiveData());
    });
  }

  void _connectRealtime() {
    _realtime?.dispose();
    _live = false;
    final api = context.read<HttpApiClient?>();
    if (api != null) {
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
      unawaited(_refreshLiveData());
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
    if (!_paused && !finished) {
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
          message: 'Cette commande n\'est plus accessible ou n\'existe pas.',
          actionLabel: 'Mes commandes',
          onAction: () => context.go(AppRoutes.orders),
        ),
      );
    }

    final liveTracking = controller.tracking[widget.orderId];
    // Server-computed status (EXPRESS status manager).
    final status = expressCustomerStatus(order, liveTracking);
    final step = expressStepIndex(status);
    if (_lastStatus != null && _lastStatus != status) {
      // A short vibration when the order moves to a new stage.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => HapticFeedback.mediumImpact(),
      );
    }
    _lastStatus = status;
    final courierAssigned = liveTracking?.hasCourier == true;
    final lastRead = controller.lastSuccessfulRead[widget.orderId];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Suivi de commande'),
        leading: IconButton(
          tooltip: 'Retour',
          icon: Icon(Icons.adaptive.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.orders),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refreshLiveData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            AppSpacing.s,
            AppSpacing.m,
            AppSpacing.l,
          ),
          children: [
            // One outage, one notice: the order notice below already covers it.
            if (controller.trackingErrors[widget.orderId] != null &&
                controller.refreshErrors[widget.orderId] == null) ...[
              AppNotice(
                tone: AppNoticeTone.warning,
                title: 'Suivi non actualisé',
                message: controller.trackingErrors[widget.orderId]!,
              ),
              if (controller.trackingLastSuccessfulRead[widget.orderId] != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'Dernière lecture du suivi : ${Formatters.dateTime(controller.trackingLastSuccessfulRead[widget.orderId]!)}',
                    style: t.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _refreshLiveData,
                  child: const Text('Réessayer'),
                ),
              ),
            ],
            if (controller.refreshErrors[widget.orderId] != null) ...[
              AppNotice(
                tone: AppNoticeTone.warning,
                title: 'Suivi à actualiser',
                message: controller.refreshErrors[widget.orderId]!,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _refreshLiveData,
                  child: const Text('Réessayer'),
                ),
              ),
            ],
            // Announced by screen readers each time the server status changes.
            Semantics(
              liveRegion: true,
              label: 'Statut de la commande : ${expressStatusLabel(status)}',
              child: _StatusHero(
                order: order,
                statusLabel: expressStatusLabel(status),
                step: step,
                problem: status == 'cancelled' || status == 'delivery_failed',
                live: _live && !order.isTerminated,
                connection: order.isTerminated
                    ? 'Commande terminée'
                    : controller.stale(widget.orderId)
                    ? 'Dernières informations reçues · actualisation impossible'
                    : _live
                    ? 'Suivi en direct'
                    : 'Actualisation automatique toutes les 10 secondes',
                detail: expressStatusDetail(order, liveTracking, status),
                arrival: expressArrivalText(
                  liveTracking,
                  status,
                  DateTime.now(),
                ),
                lastRead: lastRead == null ? null : Formatters.time(lastRead),
              ),
            ),
            if (status == 'delivered') ...[
              const SizedBox(height: AppSpacing.m),
              ElevatedButton.icon(
                onPressed: () =>
                    context.push('${AppRoutes.reviews}?commande=${order.id}'),
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: const Text('Laisser un avis'),
              ),
              const SizedBox(height: AppSpacing.s),
              OutlinedButton.icon(
                onPressed: () => context.push(AppRoutes.reorder),
                icon: const Icon(Icons.replay, size: 18),
                label: const Text('Recommander'),
              ),
            ],
            if (expressOrderLate(
              order,
              liveTracking,
              status,
              DateTime.now(),
            )) ...[
              const SizedBox(height: AppSpacing.m),
              AppNotice(
                tone: AppNoticeTone.warning,
                icon: Icons.schedule,
                title: 'Ta commande prend du retard',
                message: 'Elle aurait dû avancer depuis un moment. Tu peux prévenir le support, il fera le point avec la cuisine.',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      context.push('${AppRoutes.claim}?commande=${order.id}'),
                  icon: const Icon(Icons.support_agent),
                  label: const Text('Contacter le support'),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.m),
            LiveDeliveryMap(order: order, position: liveTracking),
            if (positionIsStale(liveTracking?.recordedAt)) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Dernière position connue à ${Formatters.time(liveTracking!.recordedAt!)} · elle peut ne plus être exacte.',
                style: t.bodySmall?.copyWith(color: AppColors.warning),
              ),
            ],
            // Without a position the map card already says when it will show.
            if (liveTracking?.hasCourierPosition == true &&
                !positionIsStale(liveTracking?.recordedAt)) ...[
              const SizedBox(height: AppSpacing.s),
              const AppNotice(
                icon: Icons.info_outline,
                message: 'Position récente du livreur, visible seulement pendant la livraison.',
              ),
            ],
            const SizedBox(height: AppSpacing.l),
            // The headline above already names the status.
            Text('Progression', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            OrderTimeline(
              currentStep: step,
              beat: lastRead,
              cancelled: status == 'cancelled',
              // A failed cash order is cancelled at once: show why, not the
              // generic cancellation.
              failed:
                  status == 'delivery_failed' ||
                  liveTracking?.failureReason != null,
              failureMessage: deliveryFailureMessage(
                liveTracking?.failureReason,
                cash: order.paymentMethodLabel == kCashOnDeliveryLabel,
              ),
            ),
            const SizedBox(height: AppSpacing.l),
            if (courierAssigned)
              CourierCard(
                firstName: liveTracking?.courierFirstName,
                vehicleType: liveTracking?.courierVehicleType,
              ),
            if (courierAssigned &&
                deliveryMessagingStatuses.contains(
                  liveTracking?.deliveryStatus,
                )) ...[
              const SizedBox(height: AppSpacing.s),
              OutlinedButton.icon(
                onPressed: () =>
                    context.push('${AppRoutes.tracking}/${order.id}/messages'),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(
                  'Écrire à ${liveTracking?.courierFirstName?.isNotEmpty == true ? liveTracking!.courierFirstName! : 'ton livreur'}',
                ),
              ),
            ],
            if (liveTracking?.hasCourierPosition == true &&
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
            // Code de remise : seulement pendant la livraison (après retrait).
            if ((status == 'picked_up' || status == 'on_the_way') &&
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
              const SizedBox(height: AppSpacing.l),
            ],
            Text('Récapitulatif', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            AppCard(
              child: Column(
                children: [
                  for (final item in order.items)
                    SummaryRow(
                      label: '${item.quantity} × ${item.productName}',
                      value: Formatters.price(item.unitPrice * item.quantity),
                    ),
                  if (order.items.isNotEmpty) const Divider(height: 20),
                  SummaryRow(
                    label: 'Sous-total',
                    value: Formatters.price(order.subtotal),
                  ),
                  SummaryRow(
                    label: 'Livraison',
                    value: order.deliveryFee == 0
                        ? 'Offerte'
                        : Formatters.price(order.deliveryFee),
                  ),
                  if (order.serviceFee > 0)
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
                  if (order.coveredAmount > 0)
                    SummaryRow(
                      label: 'Couvert par l’abonnement',
                      value: '- ${Formatters.price(order.coveredAmount)}',
                      valueColor: AppColors.success,
                    ),
                  if (order.includedMeals case final meals?
                      when meals.returned > 0)
                    SummaryRow(
                      label: 'Abonnement',
                      value: meals.returned == 1
                          ? '1 repas rendu'
                          : '${meals.returned} repas rendus',
                    ),
                  const Divider(height: 20),
                  SummaryRow(
                    label: 'Créneau',
                    value: order.slot ?? 'Dès que possible',
                  ),
                  SummaryRow(label: 'Adresse', value: order.address.label),
                  SummaryRow(label: 'Paiement', value: order.paymentLabel),
                  SummaryRow(
                    label: 'Statut du paiement',
                    value: order.paymentStatusLabel,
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
            const SizedBox(height: AppSpacing.s),
          ],
        ),
      ),
    );
  }
}

/// The answer to "where is my order?": the server status in large type, how
/// far along it is, and how fresh this information is.
class _StatusHero extends StatelessWidget {
  const _StatusHero({
    required this.order,
    required this.statusLabel,
    required this.step,
    required this.problem,
    required this.live,
    required this.connection,
    this.lastRead,
    this.detail,
    this.arrival,
  });
  final CustomerOrder order;
  final String statusLabel;

  /// Why the order waits, in one sentence (server axes only).
  final String? detail;

  /// Server forecast as a range, or the real delivery time.
  final String? arrival;

  /// Index in [kExpressSteps]; -1 before confirmation or after a failure.
  final int step;
  final bool problem;
  final bool live;
  final String connection;
  final String? lastRead;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: AppColors.secondaryText);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Commande n° ${Formatters.shortId(order.id)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.labelMedium?.copyWith(color: AppColors.secondaryText),
          ),
          const SizedBox(height: 2),
          Text(
            'Passée le ${Formatters.dateTime(order.createdAt)}',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.s + 4),
          // A new status slides in from below as the old one fades out.
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.base,
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, ?current],
            ),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.3),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              statusLabel,
              key: ValueKey(statusLabel),
              style: t.titleLarge?.copyWith(
                fontSize: 24,
                height: 1.15,
                color: problem ? AppColors.danger : AppColors.primaryDeep,
              ),
            ),
          ),
          if (arrival != null) ...[
            const SizedBox(height: AppSpacing.xs),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.base,
              child: Text(
                arrival!,
                key: ValueKey(arrival),
                style: t.titleSmall?.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (detail != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              detail!,
              style: t.bodyMedium?.copyWith(
                color: AppColors.text,
                height: 1.35,
              ),
            ),
          ],
          if (step >= 0) ...[
            const SizedBox(height: AppSpacing.s + 4),
            ExcludeSemantics(
              child: StepProgressBar(
                current: step,
                total: kExpressSteps.length,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Étape ${step + 1} sur ${kExpressSteps.length}',
              style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
            ),
          ],
          const Divider(height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Filled when the live channel is connected, hollow otherwise.
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: live ? AppColors.success : AppColors.white,
                    border: Border.all(
                      color: live ? AppColors.success : AppColors.secondaryText,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connection,
                      style: t.bodySmall?.copyWith(color: AppColors.text),
                    ),
                    if (lastRead != null)
                      Text(
                        'Dernière lecture réussie : $lastRead',
                        style: muted,
                      ),
                  ],
                ),
              ),
            ],
          ),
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
    this.beat,
    this.cancelled = false,
    this.failed = false,
    this.failureMessage = '',
  });
  final int currentStep;

  /// Changes on each successful server read: the current step ripples once,
  /// so the page shows it is still listening to the kitchen.
  final Object? beat;
  final bool cancelled;
  final bool failed;
  final String failureMessage;

  /// One pictogram per entry of [kExpressSteps], in the same order.
  static const List<IconData> _icons = [
    Icons.receipt_long_outlined,
    Icons.soup_kitchen_outlined,
    Icons.room_service_outlined,
    Icons.sports_motorsports_outlined,
    Icons.shopping_bag_outlined,
    Icons.delivery_dining_outlined,
    Icons.home_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (failed) {
      return AppNotice(
        tone: AppNoticeTone.danger,
        icon: Icons.report_problem_outlined,
        title: 'Échec de livraison',
        message: failureMessage,
      );
    }
    if (cancelled) {
      return AppNotice(
        tone: AppNoticeTone.danger,
        icon: Icons.cancel_outlined,
        title: 'Commande annulée',
        message: 'Cette commande a été annulée.',
      );
    }
    return AppCard(
      child: Column(
        children: List.generate(kExpressSteps.length, (i) {
          final last = i == kExpressSteps.length - 1;
          // The final step has nothing after it: reaching it completes it.
          final active = i == currentStep && !last;
          final done = i <= currentStep && !active;
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    // Done: filled with a check. Current: outlined, with
                    // its pictogram. Upcoming: grey.
                    Ripple(
                      active: active,
                      trigger: beat,
                      color: AppColors.primary,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: done
                              ? AppColors.primary
                              : active
                              ? AppColors.surfaceSoft
                              : AppColors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: done
                                ? AppColors.primary
                                : active
                                ? AppColors.action
                                : AppColors.border,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          done ? Icons.check : _icons[i],
                          size: 18,
                          color: done
                              ? AppColors.white
                              : active
                              ? AppColors.action
                              : AppColors.secondaryText,
                        ),
                      ),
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
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 5,
                      bottom: last ? 0 : AppSpacing.m,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kExpressSteps[i].$2,
                          style: t.titleSmall?.copyWith(
                            fontSize: 14,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w600,
                            color: done || active
                                ? AppColors.text
                                : AppColors.secondaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          active ? 'En cours' : (done ? 'Terminé' : 'À venir'),
                          style: t.labelSmall?.copyWith(
                            color: active
                                ? AppColors.action
                                : AppColors.secondaryText,
                            fontWeight: active
                                ? FontWeight.w600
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
      ),
    );
  }
}

/// Real last-mile map. It only renders coordinates authorized by the Core API.
class LiveDeliveryMap extends StatelessWidget {
  const LiveDeliveryMap({super.key, required this.order, this.position});
  final CustomerOrder order;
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
    final name = (firstName?.isNotEmpty == true ? firstName! : 'Ton livreur');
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
            child: const Icon(Icons.person, color: AppColors.primaryDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: t.titleSmall?.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  '${vehicleLabel(vehicleType)} · livraison en cours',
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      Formatters.time(event.at),
                      style: t.labelMedium?.copyWith(
                        color: AppColors.secondaryText,
                        fontFeatures: const [FontFeature.tabularFigures()],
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

/// EX-29 — Détail d'une commande et facture.
class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({
    super.key,
    required this.orderId,
    this.confirmation = false,
  });
  final String orderId;

  /// Opened right after a payment: the page greets with the result, but
  /// only once the server reports this order as paid.
  final bool confirmation;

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
          message: 'Impossible de retrouver cette commande.',
          actionLabel: 'Mes commandes',
          onAction: () => context.go(AppRoutes.orders),
        ),
      );
    }

    final paid =
        order.paymentStatus == PaymentStatus.paid &&
        order.orderStatus != OrderStatus.cancelled;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Commande')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          if (widget.confirmation && paid) ...[
            _PaidBanner(order: order),
            const SizedBox(height: AppSpacing.s + 4),
          ],
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                Text(
                  'Commande n° ${Formatters.shortId(order.id)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleSmall,
                ),
                if (order.simulatedPayment) ...[
                  const SizedBox(height: AppSpacing.s),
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
              ],
            ),
          ),
          // What can be done with a running order comes before its details.
          if (!order.isTerminated) ...[
            const SizedBox(height: AppSpacing.s + 4),
            ElevatedButton.icon(
              onPressed: () =>
                  context.push('${AppRoutes.tracking}/${order.id}'),
              icon: const Icon(Icons.delivery_dining_outlined, size: 18),
              label: const Text('Suivre la commande'),
            ),
            const SizedBox(height: AppSpacing.s),
            OrderActions(order: order),
          ],
          const SizedBox(height: AppSpacing.m),
          if (order.items.isNotEmpty) ...[
            Text('Articles', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            AppCard(
              child: Column(
                children: [
                  for (final (index, i) in order.items.indexed)
                    Padding(
                      padding: EdgeInsets.only(top: index == 0 ? 0 : 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Le serveur range les plats par personne.
                          if (i.memberName case final name?
                              when index == 0 ||
                                  order.items[index - 1].memberName != name)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    'Pour $name',
                                    style: t.titleSmall,
                                  ),
                                ),
                              ),
                            ),
                          Row(
                            children: [
                              FoodImage(
                                asset: i.imageAsset,
                                width: 48,
                                height: 48,
                                radius: AppRadius.sm,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${i.quantity}× ${i.productName}',
                                      style: t.titleSmall?.copyWith(
                                        fontSize: 14,
                                      ),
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
                              const SizedBox(width: AppSpacing.s),
                              // Texte agrandi : le prix passe à la ligne au lieu de déborder.
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 110,
                                ),
                                child: Text(
                                  Formatters.price(i.lineTotal),
                                  textAlign: TextAlign.end,
                                  style: t.labelLarge?.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (i.reviewLabel case final label?)
                            Text(label, style: t.bodySmall),
                          if (i.reviewable ?? false)
                            TextButton(
                              onPressed: () => rateDish(context, order.id, i),
                              child: const Text('Noter ce plat'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
          ],
          Text('Facture', style: t.titleMedium),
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
                if (order.coveredAmount > 0)
                  SummaryRow(
                    label: 'Couvert par l’abonnement',
                    value: '- ${Formatters.price(order.coveredAmount)}',
                    valueColor: AppColors.success,
                  ),
                if (order.includedMeals case final meals?
                    when meals.returned > 0)
                  SummaryRow(
                    label: 'Abonnement',
                    value: meals.returned == 1
                        ? '1 repas rendu'
                        : '${meals.returned} repas rendus',
                  ),
                const Divider(height: 20),
                SummaryRow(
                  label: 'Total',
                  value: Formatters.price(order.total),
                  emphasize: true,
                ),
                const SizedBox(height: 6),
                SummaryRow(
                  label: 'Statut du paiement',
                  value: order.paymentStatusLabel,
                ),
                SummaryRow(label: 'Paiement', value: order.paymentLabel),
                if (order.automatic)
                  const SummaryRow(
                    label: 'Commande automatique',
                    value: 'Selon ton accord',
                  ),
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
                  value: order.slot ?? 'Dès que possible',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          OutlinedButton.icon(
            onPressed: () =>
                context.push('${AppRoutes.claim}?commande=${order.id}'),
            icon: const Icon(Icons.report_outlined, size: 18),
            label: const Text('Signaler un problème'),
          ),
          if ([for (final item in order.items) ?item.dish] case final dishes
              when dishes.isNotEmpty && canAddToWeek(context)) ...[
            const SizedBox(height: AppSpacing.s),
            OutlinedButton.icon(
              onPressed: () => addToWeek(context, dishes),
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: const Text('Ajouter à ma semaine'),
            ),
          ],
          if (order.deliveryStatus == DeliveryStatus.delivered) ...[
            const SizedBox(height: AppSpacing.s),
            OutlinedButton.icon(
              onPressed: () =>
                  context.push('${AppRoutes.reviews}?commande=${order.id}'),
              icon: const Icon(Icons.rate_review_outlined, size: 18),
              label: const Text('Laisser un avis'),
            ),
          ],
          const SizedBox(height: AppSpacing.m),
        ],
      ),
    );
  }
}

/// The moment after paying: the result the server confirmed, said once and
/// plainly. A simulated or sandbox payment is named as such.
class _PaidBanner extends StatelessWidget {
  const _PaidBanner({required this.order});
  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final sandbox = order.paymentEnvironment == PaymentEnvironment.test;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.m),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            // The check lands once; nothing loops.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: reduce ? 1 : 0.6, end: 1),
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              curve: AppMotion.enter,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 28,
                  color: AppColors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.simulatedPayment
                        ? 'Paiement simulé confirmé'
                        : sandbox
                        ? 'Paiement de test confirmé'
                        : 'Paiement confirmé',
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    order.simulatedPayment || sandbox
                        ? 'Aucun débit réel. Ta commande est enregistrée.'
                        : 'Ta commande est enregistrée.',
                    style: t.bodySmall?.copyWith(
                      color: AppColors.text,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
