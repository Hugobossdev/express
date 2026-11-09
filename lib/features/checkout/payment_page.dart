import 'server_payment_page.dart';
import '../../shared/widgets/accessible_actions.dart';
import '../orders/order_tracking_page.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key, this.orderId});
  final String? orderId;
  @override
  Widget build(BuildContext context) => AppEnvironment.useDemoData
      ? _DemoPaymentPage(orderId: orderId)
      : ServerPaymentPage(orderId: orderId);
}

enum DemoPaymentMethod { mobileMoney, card, cash }

extension DemoPaymentMethodX on DemoPaymentMethod {
  String get label => switch (this) {
    DemoPaymentMethod.mobileMoney =>
      AppEnvironment.useDemoData
          ? 'Mobile Money (simulation)'
          : 'Mobile Money via le prestataire configuré',
    DemoPaymentMethod.card =>
      AppEnvironment.useDemoData
          ? 'Carte bancaire (simulation)'
          : 'Carte bancaire via le prestataire configuré',
    DemoPaymentMethod.cash =>
      AppEnvironment.useDemoData
          ? 'Espèces à la livraison (simulation)'
          : 'Espèces à la livraison (désactivées)',
  };

  IconData get icon => switch (this) {
    DemoPaymentMethod.mobileMoney => Icons.phone_iphone_rounded,
    DemoPaymentMethod.card => Icons.credit_card_rounded,
    DemoPaymentMethod.cash => Icons.payments_outlined,
  };

  String get hint => switch (this) {
    DemoPaymentMethod.mobileMoney =>
      AppEnvironment.useDemoData
          ? 'Orange Money, MTN, Moov — aucun débit réel'
          : 'Redirection sécurisée vers la page de paiement du prestataire',
    DemoPaymentMethod.card =>
      AppEnvironment.useDemoData
          ? 'Visa / Mastercard — formulaire de démonstration'
          : 'La saisie de carte reste chez le prestataire de paiement',
    DemoPaymentMethod.cash =>
      AppEnvironment.useDemoData
          ? 'Prépare l\'appoint pour le livreur'
          : 'Non disponible avec le paiement en ligne',
  };
}

/// EX-23 — Paiement Mobile Money / carte via le prestataire configuré.
class _DemoPaymentPage extends StatefulWidget {
  const _DemoPaymentPage({this.orderId});
  final String? orderId;

  @override
  State<_DemoPaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<_DemoPaymentPage> {
  DemoPaymentMethod _method = DemoPaymentMethod.mobileMoney;
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController(text: '07 00 00 00 00');
  final _cardNumber = TextEditingController();
  final _cardExpiry = TextEditingController();
  final _cardCvv = TextEditingController();
  bool _processing = false;
  DemoOrder? _pendingOrder;
  bool _loadingOrder = false;
  String? _loadError;
  @override
  void initState() {
    super.initState();
    if (widget.orderId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadOrder();
      });
    }
  }

  Future<void> _loadOrder() async {
    setState(() {
      _loadingOrder = true;
      _loadError = null;
    });
    try {
      final order = await context.read<OrderRepository>().fetchOrder(
        widget.orderId!,
      );
      if (mounted) {
        setState(() {
          _pendingOrder = order;
          if (order == null) _loadError = 'Commande introuvable.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _loadError = 'Impossible de charger la commande. Réessaie.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOrder = false);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _cardNumber.dispose();
    _cardExpiry.dispose();
    _cardCvv.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_processing) return;
    if (!AppEnvironment.useDemoData && _method == DemoPaymentMethod.cash) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Le paiement en espèces n’est pas activé sur ce parcours.',
          ),
        ),
      );
      return;
    }
    if (AppEnvironment.useDemoData &&
        _method != DemoPaymentMethod.cash &&
        !_formKey.currentState!.validate()) {
      return;
    }
    final cart = context.read<CartController>();
    final session = context.read<SessionController>();
    final orders = context.read<OrderController>();
    final repository = context.read<OrderRepository>();
    final address = session.selectedAddress;
    final existingId = _pendingOrder?.id ?? widget.orderId;
    if (existingId == null && (address == null || !cart.readyToPay)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recalcule le devis avant de payer.')),
      );
      return;
    }

    setState(() => _processing = true);
    try {
      if (AppEnvironment.useDemoData) {
        await Future<void>.delayed(const Duration(milliseconds: 1200));
      }
      cart.setPaymentMethod(_method.label);
      final order =
          _pendingOrder ??
          (widget.orderId != null
              ? (await repository.fetchOrder(widget.orderId!))
              : await orders.create(
                  items: cart.items.map(OrderItem.fromCartItem).toList(),
                  address: address!,
                  subtotal: cart.quote.subtotal,
                  deliveryFee: cart.quote.deliveryFee,
                  serviceFee: cart.quote.serviceFee,
                  discount: cart.quote.discount,
                  paymentMethodLabel: _method.label,
                  quoteId: cart.quote.quoteId,
                  slot: cart.deliverySlot,
                  instructions: cart.orderInstructions,
                ));
      if (order == null) throw const ApiException('Commande introuvable.');
      _pendingOrder = order;
      if (!mounted) return;
      if (!AppEnvironment.useDemoData) {
        final launch = await orders.resumePayment(order.id);
        if (launch is! RedirectPayment) {
          throw const ApiException('Redirection indisponible.');
        }
        final uri = launch.url;
        if (!mounted) return;
        final opened = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!opened) {
          throw const ApiException(
            'Impossible d’ouvrir la page de paiement sécurisée.',
          );
        }
      }
      if (widget.orderId == null) {
        try {
          await cart.clear();
        } catch (_) {
          /* Keep the cart recoverable; payment/order already exists. */
        }
      }
      if (!mounted) return;
      context.go('${AppRoutes.orderConfirmed}/${order.id}');
    } catch (e) {
      debugPrint('Payment flow failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ouverture du paiement non confirmée : $e')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final t = Theme.of(context).textTheme;
    final total = _pendingOrder?.total ?? cart.quote.total;
    final existing = widget.orderId != null;

    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Paiement')),
        body: AbsorbPointer(
          absorbing: _processing,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                AppSpacing.s,
                AppSpacing.m,
                AppSpacing.l,
              ),
              children: [
                if (_loadingOrder) const LinearProgressIndicator(),
                if (_loadError != null) ...[
                  Text(_loadError!),
                  TextButton(
                    onPressed: _loadOrder,
                    child: const Text('Réessayer'),
                  ),
                ],
                AppNotice(
                  tone: AppEnvironment.useDemoData
                      ? AppNoticeTone.warning
                      : AppNoticeTone.info,
                  icon: Icons.shield_outlined,
                  title: AppEnvironment.useDemoData
                      ? 'Mode démonstration'
                      : 'Paiement sécurisé',
                  message: AppEnvironment.useDemoData
                      ? 'Aucun paiement réel n\'est traité. Ne saisis jamais de véritables coordonnées bancaires.'
                      : 'Tu seras redirigé vers le prestataire. La commande ne sera confirmée qu’après validation serveur.',
                ),
                if (_pendingOrder != null)
                  TextButton(
                    onPressed: () => context.go(
                      '${AppRoutes.orderDetail}/${_pendingOrder!.id}',
                    ),
                    child: const Text('Voir la commande en attente'),
                  ),
                const SizedBox(height: AppSpacing.l),
                Text('Moyen de paiement', style: t.titleMedium),
                const SizedBox(height: AppSpacing.s),
                ...DemoPaymentMethod.values.map((m) {
                  final selected = _method == m;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s),
                    child: AppCard(
                      color: selected ? AppColors.surfaceSoft : AppColors.white,
                      onTap:
                          !AppEnvironment.useDemoData &&
                              m == DemoPaymentMethod.cash
                          ? null
                          : () => setState(() => _method = m),
                      child: Row(
                        children: [
                          Icon(
                            m.icon,
                            color: selected
                                ? AppColors.primary
                                : AppColors.secondaryText,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.label,
                                  style: t.titleSmall?.copyWith(fontSize: 14.5),
                                ),
                                Text(
                                  m.hint,
                                  style: t.bodySmall?.copyWith(
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: selected
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: AppSpacing.m),
                if (AppEnvironment.useDemoData &&
                    _method == DemoPaymentMethod.mobileMoney)
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Numéro Mobile Money',
                      prefixText: '+225 ',
                    ),
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      return digits.length < 8 ? 'Numéro invalide' : null;
                    },
                  ),
                if (AppEnvironment.useDemoData &&
                    _method == DemoPaymentMethod.card) ...[
                  TextFormField(
                    controller: _cardNumber,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(16),
                    ],
                    decoration: InputDecoration(
                      labelText: AppEnvironment.useDemoData
                          ? 'Numéro de carte (démo)'
                          : 'Numéro de carte',
                      hintText: '4242 4242 4242 4242',
                    ),
                    validator: (v) => (v ?? '').length < 12
                        ? 'Numéro de carte incomplet'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.m),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cardExpiry,
                          keyboardType: TextInputType.datetime,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(5),
                          ],
                          decoration: const InputDecoration(labelText: 'MM/AA'),
                          validator: (v) =>
                              RegExp(r'^\d{2}/\d{2}$').hasMatch(v ?? '')
                              ? null
                              : 'Format MM/AA',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.m),
                      Expanded(
                        child: TextFormField(
                          controller: _cardCvv,
                          keyboardType: TextInputType.number,
                          obscureText: true,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(4),
                          ],
                          decoration: const InputDecoration(labelText: 'CVV'),
                          validator: (v) =>
                              (v ?? '').length < 3 ? 'CVV invalide' : null,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_method == DemoPaymentMethod.cash)
                  const AppNotice(
                    icon: Icons.payments_outlined,
                    message: 'Le livreur encaissera le montant exact à la remise de la commande.',
                  ),
                const SizedBox(height: AppSpacing.l),
                if (existing && _pendingOrder != null)
                  AppCard(
                    child: SummaryRow(
                      label: 'Montant de la commande',
                      value: Formatters.price(total),
                      emphasize: true,
                    ),
                  ),
                if (!existing)
                  AppCard(
                    child: Column(
                      children: [
                        SummaryRow(
                          label: 'Sous-total',
                          value: Formatters.price(cart.quote.subtotal),
                        ),
                        SummaryRow(
                          label: 'Livraison',
                          value: Formatters.price(cart.quote.deliveryFee),
                        ),
                        SummaryRow(
                          label: 'Emballage',
                          value: Formatters.price(cart.quote.serviceFee),
                        ),
                        if (cart.quote.discount > 0)
                          SummaryRow(
                            label: 'Remise',
                            value: '- ${Formatters.price(cart.quote.discount)}',
                            valueColor: AppColors.success,
                          ),
                        const Divider(height: 20),
                        SummaryRow(
                          label: AppEnvironment.useDemoData
                              ? 'À payer (simulé)'
                              : 'À payer',
                          value: Formatters.price(cart.quote.total),
                          emphasize: true,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.m),
                if (AppEnvironment.useDemoData)
                  const Center(
                    child: DemoDataBadge(
                      label: 'Paiement simulé — aucun débit',
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: StickyActionBar(
          child: ElevatedButton(
            onPressed:
                _processing ||
                    _loadingOrder ||
                    (existing && _pendingOrder == null)
                ? null
                : _pay,
            child: _processing
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    AppEnvironment.useDemoData
                        ? 'Payer ${Formatters.price(cart.quote.total)} (simulation)'
                        : 'Ouvrir le paiement sécurisé · ${Formatters.price(total)}',
                  ),
          ),
        ),
      ),
    );
  }
}

/// EX-25 — Confirmation de commande.
class OrderConfirmedPage extends StatelessWidget {
  const OrderConfirmedPage({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context) {
    if (!AppEnvironment.useDemoData) return OrderDetailPage(orderId: orderId);
    final t = Theme.of(context).textTheme;
    final order = context.watch<OrderController>().byId(orderId);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 50,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: AppSpacing.l),
              Text(
                !AppEnvironment.useDemoData &&
                        order?.paymentStatus == PaymentStatus.pending
                    ? 'Paiement en attente'
                    : 'Commande confirmée',
                style: t.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                !AppEnvironment.useDemoData &&
                        order?.paymentStatus == PaymentStatus.pending
                    ? 'La commande est enregistrée. Termine le paiement dans la page du prestataire ; la cuisine démarrera uniquement après confirmation serveur.'
                    : 'Ta commande $orderId est enregistrée. La cuisine commence la préparation.',
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
              ),
              if (order != null) ...[
                const SizedBox(height: AppSpacing.l),
                AppCard(
                  child: Column(
                    children: [
                      SummaryRow(label: 'Numéro', value: order.id),
                      SummaryRow(
                        label: 'Paiement',
                        value: order.paymentMethodLabel,
                      ),
                      if (order.slot != null)
                        SummaryRow(label: 'Créneau', value: order.slot!),
                      SummaryRow(label: 'Adresse', value: order.address.label),
                      const Divider(height: 20),
                      SummaryRow(
                        label: 'Total',
                        value: Formatters.price(order.total),
                        emphasize: true,
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () => context.go('${AppRoutes.tracking}/$orderId'),
                icon: const Icon(Icons.delivery_dining_outlined, size: 20),
                label: const Text('Suivre ma commande'),
              ),
              const SizedBox(height: AppSpacing.s + 4),
              OutlinedButton(
                onPressed: () => context.go(AppRoutes.home),
                child: const Text('Retour à l\'accueil'),
              ),
              const SizedBox(height: AppSpacing.m),
              if (AppEnvironment.useDemoData) const DemoDataBadge(),
            ],
          ),
        ),
      ),
    );
  }
}
