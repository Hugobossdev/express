import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/subscription.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Tout ce qu'une formule couvre ou non, avant l'accord du client.
class PlanPage extends StatefulWidget {
  const PlanPage({super.key, required this.planId});
  final String planId;
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  String? _error;
  bool _unsure = false;

  Future<void> _accept(MealPlan plan) async {
    final controller = context.read<SubscriptionController>();
    setState(() => _error = null);
    try {
      await controller.choose(plan);
      if (mounted) context.pushReplacement(AppRoutes.subscriptionPayment);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _unsure = unconfirmed(error);
        _error = _unsure
            ? 'La réponse n’est pas arrivée. Vérifie la demande : elle ne sera pas créée deux fois.'
            : userErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SubscriptionController>();
    final plan = controller.plan(widget.planId);
    final subscription = controller.subscription;
    final pending = subscription?.request != null;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.subscription),
        title: const Text('Formule'),
      ),
      body: plan != null
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: [
                if (_error != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      tone: AppNoticeTone.danger,
                      icon: Icons.error_outline,
                      message: _error!,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                ],
                if (controller.renewing) ...[
                  _renewal(subscription!),
                  const SizedBox(height: AppSpacing.m),
                ],
                PlanTermsView(terms: plan.terms, rules: controller.rules!),
              ],
            )
          : controller.ready
          ? const AppStateMessage(
              icon: Icons.event_busy_outlined,
              title: 'Formule retirée',
              message: 'Cette formule n’est plus proposée.',
            )
          : controller.error == null
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.m),
              child: CatalogSkeleton(itemCount: 3),
            )
          : AppStateMessage(
              icon: Icons.wifi_off,
              title: 'Formule indisponible',
              message: controller.error!,
              actionLabel: 'Réessayer',
              onAction: controller.refresh,
            ),
      bottomNavigationBar: plan == null
          ? null
          : StickyActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!pending && !controller.canChoose)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s),
                      child: Text(
                        subscription?.renewalReason ?? 'Les abonnements ne sont pas ouverts pour le moment.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ElevatedButton(
                    onPressed: controller.busy
                        ? null
                        : pending
                        ? () => context.pushReplacement(
                            AppRoutes.subscriptionPayment,
                          )
                        : controller.canChoose
                        ? () => _accept(plan)
                        : null,
                    child: Text(
                      pending
                          ? 'Continuer le paiement'
                          : _unsure
                          ? 'Vérifier la demande'
                          : 'Accepter et payer ${Formatters.price(plan.terms.price)}',
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _renewal(Subscription subscription) {
    final carried = subscription.renewalCarried;
    final current = subscription.current;
    return AppNotice(
      icon: Icons.autorenew,
      title: 'Renouvellement',
      message: [
        carried > 0
            ? '$carried repas reportés dans la nouvelle période, avec le plafond et les conditions de cette formule. Ils sont utilisés en premier et ne se reportent pas une seconde fois.'
            : 'Aucun repas à reporter.',
        current != null && subscription.available > 0
            ? 'Elle commence après le ${Formatters.dayOf(current.lastDay!)}.'
            : 'Elle commence dès le paiement confirmé.',
      ].join(' '),
    );
  }
}

/// Les conditions, avec les mots et les chiffres du serveur.
class PlanTermsView extends StatelessWidget {
  const PlanTermsView({super.key, required this.terms, required this.rules});
  final PlanTerms terms;
  final SubscriptionRules rules;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final price = Formatters.price;
    final delivery = terms.deliveryIncluded;
    Widget rule(String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.m),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: t.titleSmall),
            const SizedBox(height: 2),
            Text(text, style: t.bodyMedium),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(terms.name, style: t.titleLarge),
              if (terms.description.isNotEmpty)
                Text(terms.description, style: t.bodyMedium),
              const SizedBox(height: AppSpacing.s),
              SummaryRow(
                label: 'Prix',
                value: price(terms.price),
                emphasize: true,
              ),
              SummaryRow(label: 'Durée', value: '${terms.days} jours'),
              SummaryRow(label: 'Repas inclus', value: '${terms.meals} repas'),
              SummaryRow(label: 'Plafond par repas', value: price(terms.cap)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        rule(
          'Ce qu’un repas couvre',
          'Un plat de ces catégories : ${terms.categories.join(', ')}. Son prix est couvert jusqu’à ${price(terms.cap)}. '
              'Un plat à ${price(terms.cap + 500)} avec ${price(300)} d’options : tu paies ${price(800)}. '
              'Un plat moins cher que le plafond ne laisse pas de reliquat.',
        ),
        rule(
          'Ce qui reste à payer',
          'Boissons, gâteaux sur commande, options payantes et commandes de groupe ne sont pas couverts. Un coupon ne se cumule pas avec un repas inclus.',
        ),
        rule(
          delivery ? 'Livraison comprise' : 'Livraison',
          delivery
              ? 'Offerte dès qu’un repas inclus est employé.'
              : 'Livraison à payer à chaque commande.',
        ),
        rule(
          'Jours et zones',
          'Livraison ${Formatters.weekdays(terms.deliveryDays)}. ${terms.zones.isEmpty ? 'Toutes les zones desservies' : 'Zones : ${terms.zones.join(', ')}'}.',
        ),
        rule(
          'Début et fin',
          'La période commence au paiement confirmé et finit le ${terms.days}e jour suivant. Elle ne se renouvelle jamais seule.',
        ),
        rule(
          'Repas non utilisés',
          'Ils sont reportés une seule fois si tu renouvelles, de ${rules.renewalDays} jours avant à ${rules.renewalDays} jours après la fin. Sinon ils sont perdus. Un repas rendu après la fin reste utilisable ${rules.returnedMealDays} jours.',
        ),
        rule(
          'Pause',
          'Une pause par période, ${rules.pauseDays} jours au plus. La fin est décalée d’autant.',
        ),
        rule(
          'Résiliation',
          'À tout moment. Tes repas restent utilisables jusqu’à la fin. Il n’y a pas de remboursement automatique.',
        ),
      ],
    );
  }
}
