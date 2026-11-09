import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/order_models.dart';
import '../../core/repositories/http_api_client.dart';
import '../../core/repositories/repositories.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/order_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/accessible_actions.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// One server-backed payment surface for checkout, history and accepted Cake quotes.
class ServerPaymentPage extends StatefulWidget {
  const ServerPaymentPage({super.key, this.orderId});
  final String? orderId;
  @override
  State<ServerPaymentPage> createState() => _ServerPaymentPageState();
}

class _ServerPaymentPageState extends State<ServerPaymentPage>
    with WidgetsBindingObserver {
  late OrderRepository _repository;
  PaymentOptions? _options;
  DemoOrder? _order;
  bool _busy = false, _loading = true;
  // EXPRESS: customer choice between online payment and cash on delivery.
  bool _cashSelected = false;
  String? _error, _cartError, _outcome;

  bool get _uncertain =>
      _repository.creationAttempt != null &&
      _repository.creationAttempt!.order == null;
  bool get _simulation => _order != null
      ? _order!.simulatedPayment
      : _options?.mode == PaymentMode.simulation;
  bool get _payDunya => _order != null
      ? _order!.paymentMethodLabel.startsWith('PayDunya')
      : _options?.provider == 'paydunya';
  bool get _sandbox =>
      (_order?.paymentEnvironment ?? _options?.environment) ==
      PaymentEnvironment.test;
  bool get _terminal =>
      _order != null &&
      (![
            PaymentStatus.pending,
            PaymentStatus.processing,
          ].contains(_order!.paymentStatus) ||
          _order!.isTerminated);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository = context.read<OrderRepository>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void didUpdateWidget(covariant ServerPaymentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId && _order?.id != widget.orderId) {
      _order = null;
      _outcome = null;
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        !_loading &&
        _order != null &&
        _payDunya &&
        !_terminal) {
      _load(verify: true);
    }
  }

  Future<void> _load({bool verify = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (_order == null) _options = null;
    });
    try {
      final id = widget.orderId ?? _repository.creationAttempt?.order?.id;
      if (id != null) {
        var order = await _repository.fetchOrder(id);
        if (order == null) throw const ApiException('Commande introuvable.');
        if (verify &&
            order.paymentMethodLabel.startsWith('PayDunya') &&
            [
              PaymentStatus.pending,
              PaymentStatus.processing,
            ].contains(order.paymentStatus) &&
            !order.isTerminated) {
          await _repository.refreshPayment(id);
          order = await _repository.fetchOrder(id);
          if (order == null) throw const ApiException('Commande introuvable.');
        }
        if (!mounted) return;
        _order = order;
        await _consumeCart(order);
        if (mounted && widget.orderId == null) {
          context.go(
            '${AppRoutes.payment}?commande=${Uri.encodeQueryComponent(order.id)}',
          );
        }
      } else if (!_uncertain) {
        final options = await _repository.fetchPaymentOptions();
        if (!mounted) return;
        _options = options;
      }
    } catch (e) {
      if (mounted) {
        _error = e is ApiException
            ? e.message
            : 'Chargement impossible. Réessaie.';
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _consumeCart(DemoOrder order) async {
    final attempt = _repository.creationAttempt;
    if (attempt?.order?.id != order.id) return;
    final cart = context.read<CartController>();
    try {
      await cart.consumeCreatedOrder(order.id, attempt!.items);
      _repository.acknowledgeCartConsumption(order.id);
      if (mounted) _cartError = null;
    } catch (_) {
      if (mounted) {
        _cartError =
            'La commande existe. La mise à jour du panier reste à vérifier.';
      }
    }
  }

  Future<void> _create() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      DemoOrder order;
      if (_repository.creationAttempt != null) {
        order = await _repository.retryOrderCreation();
      } else {
        final cart = context.read<CartController>();
        final address = context.read<SessionController>().selectedAddress;
        if (_options == null || address == null || !cart.readyToPay) {
          throw const ApiException(
            'Recalcule le devis dans le panier avant de créer la commande.',
          );
        }
        order = await context.read<OrderController>().create(
          items: cart.items.map(OrderItem.fromCartItem).toList(),
          address: address,
          subtotal: cart.quote.subtotal,
          deliveryFee: cart.quote.deliveryFee,
          serviceFee: cart.quote.serviceFee,
          discount: cart.quote.discount,
          paymentMethodLabel: _cashSelected || !_options!.online
              ? kCashOnDelivery
              : _options!.provider,
          quoteId: cart.quote.quoteId,
          instructions: cart.orderInstructions,
          slot: cart.deliverySlot,
        );
      }
      if (!mounted) return;
      _order = order;
      await _consumeCart(order);
      // Cash on delivery: no online payment step, the order is already confirmed.
      if (mounted && order.paymentMethodLabel == kCashOnDeliveryLabel) {
        context.go('${AppRoutes.tracking}/${Uri.encodeComponent(order.id)}');
        return;
      }
      // Use a canonical location, including after an imperative push from checkout.
      if (mounted) {
        context.go(
          '${AppRoutes.payment}?commande=${Uri.encodeQueryComponent(order.id)}',
        );
      }
    } catch (e) {
      if (mounted && !_uncertain && _quoteRejected(e)) {
        // The server refused an expired quote: price again, then let the
        // customer check the new total and confirm a second time.
        final cart = context.read<CartController>();
        await cart.refreshQuote();
        _error = cart.readyToPay
            ? 'Le devis avait expiré. Les montants ont été recalculés : vérifie le total puis confirme à nouveau.'
            : (cart.quoteError ?? CartController.quoteExpiredMessage);
      } else if (mounted) {
        _error = _uncertain
            ? 'La réponse de création n’a pas été reçue. Vérifie cette tentative avant de commander à nouveau, même si le devis a expiré.'
            : e is ApiException
            ? e.message
            : 'Création non confirmée. Réessaie.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static bool _quoteRejected(Object error) =>
      error is ApiException &&
      error.statusCode == 409 &&
      error.message.contains('Quote used or expired');

  Future<void> _pay({String? outcome}) async {
    final order = _order;
    if (_busy || order == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final launch = await _repository.resumePayment(order.id);
      if (!mounted) return;
      switch (launch) {
        case SimulationPayment():
          if (outcome == null ||
              launch.amount != order.total ||
              launch.currency != 'XOF') {
            throw const ApiException(
              'Le montant du paiement a changé. Actualise la commande.',
            );
          }
          // Keep the selected outcome after an uncertain response, including navigation.
          _outcome = outcome;
          await _repository.simulatePayment(launch.id, outcome);
          break;
        case RedirectPayment():
          _order = order.copyWith(paymentEnvironment: launch.environment);
          if (outcome != null) {
            throw const ApiException(
              'Le mode de paiement a changé. Actualise la commande.',
            );
          }
          if (!await launchUrl(
            launch.url,
            mode: LaunchMode.externalApplication,
          )) {
            throw const ApiException(
              'Impossible d’ouvrir la page sécurisée. Reprends ce paiement.',
            );
          }
          break;
      }
      if (!mounted) return;
      final refreshed = await _repository.fetchOrder(order.id);
      if (!mounted) return;
      if (refreshed == null) throw const ApiException('Commande introuvable.');
      setState(() => _order = refreshed);
      // The payment result is already known from [refreshed]; syncing the
      // orders list is best effort and must not hide a successful payment.
      try {
        await context.read<OrderController>().refreshOrder(order.id);
      } catch (_) {}
      if (mounted && _terminal) {
        context.go('${AppRoutes.orderConfirmed}/${order.id}');
      }
    } catch (e) {
      if (mounted) {
        _error = e is ApiException
            ? e.message
            : 'Résultat non confirmé. Vérifie la commande avant de réessayer.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final total = _order?.total ?? cart.quote.total;
    final disabled = _busy || _loading;
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Paiement')),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: [
                if (_loading || _busy) const LinearProgressIndicator(),
                if (!_loading)
                  AppNotice(
                    foregroundColor: _simulation || _sandbox
                        ? const Color(0xFF855200)
                        : AccessibleActions.action,
                    tone: _simulation || _sandbox
                        ? AppNoticeTone.warning
                        : AppNoticeTone.info,
                    icon: _simulation || _sandbox
                        ? Icons.science_outlined
                        : Icons.shield_outlined,
                    title: _simulation
                        ? 'Paiement simulé — aucun débit'
                        : _sandbox
                        ? 'PayDunya — mode test'
                        : _uncertain
                        ? 'Création à vérifier'
                        : _payDunya
                        ? 'Paiement sécurisé avec PayDunya'
                        : 'Paiement sécurisé',
                    message: _simulation
                        ? 'Aucun moyen de paiement ne sera débité. Un succès transmet la commande à la cuisine ; un échec l’annule.'
                        : _sandbox
                        ? (_terminal
                              ? 'Ce paiement utilise le sandbox PayDunya : aucun débit réel.'
                              : 'Aucun débit réel. Effectue le paiement sur le sandbox, puis reviens ici pour vérifier le résultat.')
                        : _uncertain
                        ? 'La tentative est conservée pendant cette session. La vérification reprend exactement la même demande.'
                        : _options == null && _order == null
                        ? 'Le mode de paiement doit être chargé avant de créer la commande.'
                        : 'Le paiement s’ouvre chez le prestataire. Seule la confirmation serveur valide la commande.',
                  ),
                const SizedBox(height: AppSpacing.l),
                if (_error != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFB42318)),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  if (!_uncertain)
                    TextButton(
                      onPressed: disabled ? null : () => _load(verify: true),
                      child: const Text('Actualiser'),
                    ),
                ],
                if (_cartError != null) ...[
                  Text(_cartError!),
                  TextButton(
                    onPressed: disabled ? null : _load,
                    child: const Text('Vérifier le panier'),
                  ),
                ],
                if (!_uncertain && (!_loading || _order != null))
                  AppCard(
                    child: SummaryRow(
                      label: _order == null
                          ? 'Total du devis'
                          : 'Montant de la commande',
                      value: Formatters.price(total),
                      emphasize: true,
                    ),
                  ),
                if (_order != null) ...[
                  if (_payDunya && !_terminal)
                    OutlinedButton.icon(
                      onPressed: disabled ? null : () => _load(verify: true),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Vérifier le paiement'),
                    ),
                  const SizedBox(height: AppSpacing.m),
                  TextButton(
                    onPressed: disabled
                        ? null
                        : () => context.go(
                            '${AppRoutes.orderDetail}/${_order!.id}',
                          ),
                    child: const Text('Voir la commande'),
                  ),
                ],
                if (_order == null &&
                    !_uncertain &&
                    _options?.cashOnDelivery == true) ...[
                  const SizedBox(height: AppSpacing.m),
                  Text(
                    'Mode de paiement',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  RadioGroup<bool>(
                    groupValue: _cashSelected || _options?.online != true,
                    onChanged: (value) {
                      if (!disabled && value != null) {
                        setState(() => _cashSelected = value);
                      }
                    },
                    child: Column(
                      children: [
                        if (_options?.online == true)
                          const RadioListTile<bool>(
                            key: ValueKey('pay-online'),
                            value: false,
                            title: Text('Payer en ligne'),
                            subtitle: Text('Mobile Money ou carte'),
                          ),
                        const RadioListTile<bool>(
                          key: ValueKey('pay-cash'),
                          value: true,
                          title: Text('Payer à la livraison'),
                          subtitle: Text(
                            'En espèces, montant exact remis au livreur. Une seule commande de ce type à la fois.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_order == null) ...[
                  const SizedBox(height: AppSpacing.m),
                  TextButton(
                    onPressed: disabled
                        ? null
                        : () => context.go(AppRoutes.cart),
                    child: const Text('Retour au panier'),
                  ),
                ],
                if (_terminal) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(switch (_order!.paymentStatus) {
                      PaymentStatus.paid =>
                        _sandbox
                            ? 'Paiement de test confirmé — aucun débit réel.'
                            : 'Paiement confirmé.',
                      PaymentStatus.failed => 'Le paiement a échoué.',
                      PaymentStatus.cancelled => 'Le paiement est annulé.',
                      PaymentStatus.refunded => 'Le paiement a été remboursé.',
                      PaymentStatus.partiallyRefunded =>
                        'Le paiement a été partiellement remboursé.',
                      _ => 'Consulte le statut de la commande.',
                    }),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  const Text(
                    'Ce paiement ne peut plus être modifié. Consulte le statut de la commande.',
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: StickyActionBar(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_order == null)
                    ElevatedButton(
                      onPressed:
                          disabled ||
                              (!_uncertain &&
                                  (_options == null || !cart.readyToPay))
                          ? null
                          : _create,
                      child: Text(
                        _uncertain
                            ? 'Vérifier la création'
                            : 'Créer la commande et continuer',
                      ),
                    )
                  else if (_simulation && !_terminal) ...[
                    ElevatedButton(
                      onPressed: disabled || _outcome == 'FAILED'
                          ? null
                          : () => _pay(outcome: 'SUCCEEDED'),
                      child: const Text('Simuler un succès'),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    OutlinedButton(
                      onPressed: disabled || _outcome == 'SUCCEEDED'
                          ? null
                          : () => _pay(outcome: 'FAILED'),
                      child: const Text('Simuler un échec'),
                    ),
                  ] else if (!_terminal)
                    ElevatedButton(
                      onPressed: disabled ? null : () => _pay(),
                      child: Text(
                        '${_payDunya ? 'Ouvrir PayDunya' : 'Ouvrir le paiement'} · ${Formatters.price(total)}',
                      ),
                    )
                  else
                    ElevatedButton(
                      onPressed: disabled
                          ? null
                          : () => context.go(
                              '${AppRoutes.orderDetail}/${_order!.id}',
                            ),
                      child: const Text('Voir le résultat'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
