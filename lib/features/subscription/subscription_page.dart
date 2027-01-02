import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/subscription.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/confirm_dialog.dart';
import 'package:miadounou/shared/widgets/report_action.dart';
import 'package:miadounou/theme.dart';

import 'plan_page.dart';

String availableMeals(int meals) =>
    '$meals repas disponible${meals > 1 ? 's' : ''}';

/// Les repas payés d'avance : ce qu'il en reste, jusqu'à quand, et la suite.
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});
  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  @override
  void initState() {
    super.initState();
    final controller = context.read<SubscriptionController>();
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.refresh());
  }

  /// Demande confirmation, envoie, puis dit ce qu'il en est.
  Future<void> _ask(
    Future<void> Function() action, {
    required String title,
    required String message,
    required String confirmLabel,
    required String done,
    bool destructive = false,
  }) async {
    final confirmed = await confirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
    );
    if (!confirmed || !mounted) return;
    await reportAction(
      context,
      action,
      done: done,
      check: 'Vérifie ton abonnement',
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SubscriptionController>();
    final subscription = controller.subscription;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Mon abonnement'),
      ),
      body: !controller.ready
          ? controller.error == null
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.m),
                    child: CatalogSkeleton(itemCount: 3),
                  )
                : AppStateMessage(
                    icon: Icons.wifi_off,
                    title: 'Abonnement indisponible',
                    message: controller.error!,
                    actionLabel: 'Réessayer',
                    onAction: controller.refresh,
                  )
          : !controller.enabled && subscription == null
          ? const AppStateMessage(
              icon: Icons.event_busy_outlined,
              title: 'Abonnements fermés',
              message: 'Les abonnements ne sont pas ouverts pour le moment.',
            )
          : RefreshIndicator(
              onRefresh: controller.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.m),
                children: _content(context, controller, subscription),
              ),
            ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    SubscriptionController controller,
    Subscription? subscription,
  ) {
    const gap = SizedBox(height: AppSpacing.m);
    return [
      if (controller.loading || controller.busy)
        const LinearProgressIndicator(),
      if (controller.error != null) ...[
        AppNotice(
          tone: AppNoticeTone.warning,
          title: 'Abonnement non actualisé',
          message: controller.error!,
        ),
        TextButton(
          onPressed: controller.refresh,
          child: const Text('Réessayer'),
        ),
      ],
      if (subscription?.request case final request?) ...[
        _request(controller, request),
        gap,
      ],
      if (subscription != null) ..._status(context, controller, subscription),
      if (controller.canChoose) ..._plans(context, controller),
      if (subscription != null && subscription.uses.isNotEmpty) ...[
        gap,
        _title(context, 'Repas employés'),
        for (final use in subscription.uses)
          AppMenuTile(
            icon: Icons.restaurant_outlined,
            title:
                '${Formatters.dayOf(use.day)} · ${use.quantity} repas${use.returned ? ' · Restitué' : ''}',
            subtitle: '${Formatters.price(use.amount)} couverts',
            onTap: () =>
                context.push('${AppRoutes.orderDetail}/${use.orderId}'),
          ),
      ],
      if (subscription?.last case final last?
          when subscription!.live && controller.rules != null) ...[
        gap,
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: const Text('Conditions de ma formule'),
          children: [
            PlanTermsView(terms: last.terms, rules: controller.rules!),
          ],
        ),
      ],
    ];
  }

  Widget _title(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  Widget _request(
    SubscriptionController controller,
    SubscriptionPeriod request,
  ) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(context, 'Paiement à terminer'),
        Text(
          '${request.terms.name} · ${Formatters.price(request.price)}. À payer avant ${Formatters.time(request.paymentExpiresAt!)}. Aucun repas n’est crédité avant la confirmation du paiement.',
        ),
        const SizedBox(height: AppSpacing.m),
        ElevatedButton(
          onPressed: controller.busy
              ? null
              : () => context.push(AppRoutes.subscriptionPayment),
          child: const Text('Continuer le paiement'),
        ),
        TextButton(
          onPressed: controller.busy
              ? null
              : () => _ask(
                  () => controller.cancel(request),
                  title: 'Annuler cette demande ?',
                  message: 'Si tu viens de valider un paiement, attends sa confirmation avant d’annuler.',
                  confirmLabel: 'Annuler la demande',
                  done: 'Demande annulée.',
                ),
          child: const Text('Annuler la demande'),
        ),
      ],
    ),
  );

  List<Widget> _status(
    BuildContext context,
    SubscriptionController controller,
    Subscription subscription,
  ) {
    const gap = SizedBox(height: AppSpacing.m);
    final t = Theme.of(context).textTheme;
    final current = subscription.current;
    final next = subscription.next;
    final last = subscription.last;
    final day = Formatters.dayOf;
    return [
      if (subscription.paused && current != null) ...[
        AppNotice(
          icon: Icons.pause_circle_outline,
          title: 'En pause jusqu’au ${day(current.pauseEndsAt!)}',
          message: 'Aucun repas ne s’utilise pendant la pause. Les commandes déjà confirmées seront livrées.',
        ),
        gap,
      ],
      if (subscription.canceled && subscription.running) ...[
        const AppNotice(
          icon: Icons.info_outline,
          title: 'Abonnement résilié',
          message: 'Tes repas restent utilisables jusqu’à la fin, sans report.',
        ),
        gap,
      ],
      if (subscription.ended && last != null) ...[
        AppNotice(
          tone: AppNoticeTone.warning,
          icon: Icons.hourglass_bottom,
          title: 'Ta période est terminée',
          message: subscription.renewalCarried > 0
              ? '${subscription.renewalCarried} repas sont inutilisables pour le moment. Renouvelle au plus tard le ${day(last.lastDay!.add(Duration(days: controller.rules!.renewalDays)))} pour les garder.'
              : 'Renouvelle ou choisis une autre formule.',
        ),
        gap,
      ],
      if (current != null) ...[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(current.terms.name, style: t.titleMedium),
              Text(
                'Du ${day(current.startsAt!)} au ${day(current.lastDay!)}',
                style: t.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.s),
              SummaryRow(
                label: 'Disponibles',
                value: '${subscription.available}',
                emphasize: true,
              ),
              if (subscription.carried > 0)
                SummaryRow(
                  label: 'dont reportés',
                  value: '${subscription.carried}',
                ),
              SummaryRow(label: 'Réservés', value: '${subscription.reserved}'),
              SummaryRow(label: 'Consommés', value: '${subscription.consumed}'),
              if (subscription.returned > 0)
                SummaryRow(
                  label: 'Restitués',
                  value: '${subscription.returned}',
                ),
              if (next != null)
                Text(
                  'Période suivante déjà payée : du ${day(next.startsAt!)} au ${day(next.lastDay!)}.',
                  style: t.bodySmall,
                )
              else if (!subscription.renewable &&
                  !subscription.canceled &&
                  subscription.request == null &&
                  subscription.renewalReason != null)
                Text(subscription.renewalReason!, style: t.bodySmall),
            ],
          ),
        ),
        gap,
      ],
      for (final row in subscription.grace) ...[
        AppNotice(
          icon: Icons.undo,
          message:
              '${row.meals} repas rendus, utilisables jusqu’au ${day(row.until)}.',
        ),
        gap,
      ],
      if (subscription.pausable)
        OutlinedButton(
          onPressed: controller.busy
              ? null
              : () => _ask(
                  controller.pause,
                  title: 'Mettre en pause ?',
                  message:
                      'Une seule pause par période, ${controller.rules!.pauseDays} jours au plus. La fin est décalée d’autant et aucun repas ne s’utilise pendant ce temps. Les commandes déjà confirmées seront livrées.',
                  confirmLabel: 'Mettre en pause',
                  done: 'Abonnement en pause.',
                ),
          child: const Text('Mettre en pause'),
        ),
      if (subscription.paused)
        OutlinedButton(
          onPressed: controller.busy
              ? null
              : () => _ask(
                  controller.resume,
                  title: 'Reprendre maintenant ?',
                  message:
                      'Tu n’auras plus de pause avant la période suivante.',
                  confirmLabel: 'Reprendre',
                  done: 'Abonnement repris.',
                ),
          child: const Text('Reprendre'),
        ),
      if (subscription.running && !subscription.canceled && last != null)
        TextButton(
          onPressed: controller.busy
              ? null
              : () => _ask(
                  () => controller.cancel(last),
                  title: 'Résilier l’abonnement ?',
                  message:
                      'Tes repas restent utilisables jusqu’au ${day(last.lastDay!)}, puis ceux qui restent sont perdus. Tes commandes automatiques s’arrêtent. Il n’y a pas de remboursement automatique.',
                  confirmLabel: 'Résilier',
                  done: 'Abonnement résilié.',
                  destructive: true,
                ),
          child: const Text('Résilier'),
        ),
    ];
  }

  List<Widget> _plans(BuildContext context, SubscriptionController controller) {
    final renewing = controller.renewing;
    final mine = renewing ? controller.subscription!.last?.planId : null;
    return [
      const SizedBox(height: AppSpacing.m),
      if (controller.plans.isEmpty)
        AppStateMessage(
          icon: Icons.restaurant_menu,
          title: 'Aucune formule pour le moment',
          message: renewing
              ? 'Ta formule n’est plus proposée et aucune autre n’est publiée.'
              : 'Les formules de repas apparaîtront ici dès leur publication.',
        )
      else ...[
        _title(context, renewing ? 'Renouveler' : 'Choisir une formule'),
        for (final plan in controller.plans)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s),
            child: AppMenuTile(
              icon: Icons.card_membership_outlined,
              title: plan.terms.name,
              subtitle: [
                if (plan.id == mine) 'Ta formule actuelle',
                '${plan.terms.meals} repas en ${plan.terms.days} jours',
                Formatters.price(plan.terms.price),
              ].join(' · '),
              onTap: () => context.push(AppRoutes.plan(plan.id)),
            ),
          ),
      ],
    ];
  }
}
