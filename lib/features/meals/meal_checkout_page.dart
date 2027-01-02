import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/meal_week.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/meal_checkout.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/features/checkout/order_creation_notice.dart';
import 'package:miadounou/features/checkout/quote_summary.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Commander un repas prévu, sans passer par le panier.
class MealCheckoutPage extends StatefulWidget {
  const MealCheckoutPage({
    super.key,
    required this.scheduleId,
    required this.monday,
  });
  final String scheduleId, monday;
  @override
  State<MealCheckoutPage> createState() => _MealCheckoutPageState();
}

class _MealCheckoutPageState extends State<MealCheckoutPage> {
  /// Créé une fois : l'écran de paiement s'en sert encore quand la semaine est relue.
  MealCheckout? _checkout;

  @override
  void initState() {
    super.initState();
    final week = context.read<MealWeekController>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (week.week?.monday != widget.monday) week.show(widget.monday);
    });
  }

  @override
  void dispose() {
    _checkout?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<OrderController>().creationAttempt != null) {
      return _shell(
        const SingleChildScrollView(child: OrderCreationNotice()),
        title: 'Reprendre ma commande',
      );
    }
    final controller = context.watch<MealWeekController>();
    final week = controller.week;
    final PlannedMeal? meal = week?.monday == widget.monday
        ? week!.meals
              .where((meal) => meal.scheduleId == widget.scheduleId)
              .firstOrNull
        : null;
    if (_checkout == null && meal?.orderable != true) {
      return _shell(
        controller.error != null
            ? AppStateMessage(
                icon: Icons.wifi_off,
                title: 'Repas indisponible',
                message: controller.error!,
                actionLabel: 'Réessayer',
                onAction: () => controller.show(widget.monday),
              )
            : controller.loading || week?.monday != widget.monday
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.m),
                child: CatalogSkeleton(itemCount: 2),
              )
            : AppStateMessage(
                icon: Icons.event_busy_outlined,
                title: 'Ce repas ne se commande pas',
                message: meal?.reason ?? 'Il est déjà commandé, supprimé, ou sa plage n’est pas encore ouverte.',
                actionLabel: 'Ma semaine',
                onAction: () => context.go(AppRoutes.mealWeek),
              ),
      );
    }
    final checkout = _checkout ??= MealCheckout(
      meal!,
      controller.repository,
      context.read<PricingRepository>(),
    );
    return ChangeNotifierProvider<CartController>.value(
      value: checkout,
      child: Builder(builder: (context) => _page(context, checkout.meal)),
    );
  }

  Widget _shell(
    Widget body, {
    String title = 'Commander ce repas',
    Widget? action,
  }) => AccessibleActions(
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.mealWeek),
        title: Text(title),
      ),
      body: body,
      bottomNavigationBar: action == null
          ? null
          : StickyActionBar(child: action),
    ),
  );

  Widget _page(BuildContext context, PlannedMeal meal) {
    final cart = context.watch<CartController>();
    return _shell(
      ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meal.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(cart.deliverySlot),
                Text('Livré à : ${meal.addressLabel}'),
              ],
            ),
          ),
          QuoteNotices(cart: cart),
          const SizedBox(height: AppSpacing.m),
          const IncludedMealsCard(),
          QuoteSummary(cart: cart),
          const SizedBox(height: AppSpacing.m),
          const CouponField(),
          const SizedBox(height: AppSpacing.m),
          const CartInstructionsField(),
        ],
      ),
      action: ElevatedButton(
        onPressed: cart.readyToPay ? () => _pay(cart) : null,
        child: Text(
          cart.quoteLoading
              ? 'Calcul du devis…'
              : cart.readyToPay && cart.quote.total == 0
              ? 'Continuer'
              : 'Choisir le paiement',
        ),
      ),
    );
  }

  void _pay(CartController cart) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider<CartController>.value(
        value: cart,
        child: const ServerPaymentPage(),
      ),
    ),
  );
}
