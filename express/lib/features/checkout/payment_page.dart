import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/orders/checkout_recovery_panel.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

enum DemoPaymentMethod { mobileMoney, card, cash }

extension DemoPaymentMethodX on DemoPaymentMethod {
  String get label => switch (this) {
    DemoPaymentMethod.mobileMoney =>
      AppEnvironment.useDemoData
          ? 'Mobile Money (simulation)'
          : 'Mobile Money via CinetPay',
    DemoPaymentMethod.card =>
      AppEnvironment.useDemoData
          ? 'Carte bancaire (simulation)'
          : 'Carte bancaire via CinetPay',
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
          : 'Redirection sécurisée vers la page de paiement CinetPay',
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
class PaymentPage extends StatefulWidget {
  const PaymentPage({super.key});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  DemoPaymentMethod _method = DemoPaymentMethod.mobileMoney;
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController(text: '07 00 00 00 00');
  final _cardNumber = TextEditingController();
  final _cardExpiry = TextEditingController();
  final _cardCvv = TextEditingController();
  bool _processing = false;
  DemoOrder? _pendingOrder;
  int _recoveryRevision = 0;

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
    final address = session.selectedAddress;
    if (address == null) return;
    if (_pendingOrder == null && !cart.readyForCheckout) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Attends la sauvegarde ou recharge ton panier avant de payer.',
          ),
        ),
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
          await orders.create(
            items: cart.items.map(OrderItem.fromCartItem).toList(),
            address: address,
            subtotal: cart.quote.subtotal,
            deliveryFee: cart.quote.deliveryFee,
            serviceFee: cart.quote.serviceFee,
            discount: cart.quote.discount,
            paymentMethodLabel: _method.label,
            quoteId: cart.quote.quoteId,
            slot: cart.deliverySlot,
          );
      _pendingOrder = order;
      if (!AppEnvironment.useDemoData) {
        final uri = Uri.tryParse(order.paymentUrl ?? '');
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          throw const ApiException(
            'Le serveur n’a pas fourni de lien de paiement sécurisé.',
          );
        }
        final opened = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!opened)
          throw const ApiException(
            'Impossible d’ouvrir la page de paiement sécurisée.',
          );
      }
      await cart.clear();
      await orders.acknowledgeCheckout(order.id);
      if (!mounted) return;
      context.go('${AppRoutes.orderConfirmed}/${order.id}');
    } catch (e) {
      debugPrint('Payment flow failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Impossible de terminer cette étape : $e. Consulte tes commandes pour vérifier leur état avant de recommencer.',
          ),
        ),
      );
    } finally {
      if (mounted)
        setState(() {
          _processing = false;
          _recoveryRevision++;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final t = Theme.of(context).textTheme;

    return Scaffold(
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
              CheckoutRecoveryPanel(
                revision: _recoveryRevision,
                onResolved: cart.refreshQuote,
              ),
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
                    : 'Tu seras redirigé vers CinetPay. La commande ne sera confirmée qu’après validation serveur.',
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
                        inputFormatters: [LengthLimitingTextInputFormatter(5)],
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
                  child: DemoDataBadge(label: 'Paiement simulé — aucun débit'),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: ElevatedButton(
          onPressed: _processing ? null : _pay,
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
                      : 'Ouvrir le paiement sécurisé · ${Formatters.price(cart.quote.total)}',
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
                    ? 'La commande est enregistrée. Termine le paiement dans la page CinetPay ; la cuisine démarrera uniquement après confirmation serveur.'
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
