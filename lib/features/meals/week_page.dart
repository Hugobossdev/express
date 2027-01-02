import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/meal_week.dart';
import 'package:miadounou/core/repositories/meals_repository.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/subscription/subscription_page.dart'
    show availableMeals;
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/confirm_dialog.dart';
import 'package:miadounou/shared/widgets/report_action.dart';
import 'package:miadounou/theme.dart';

import 'copy_week_sheet.dart';

/// Les repas prévus d'une semaine. Rien n'y est commandé sans un geste ou un accord écrit.
class WeekPage extends StatefulWidget {
  const WeekPage({super.key});
  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> {
  @override
  void initState() {
    super.initState();
    final controller = context.read<MealWeekController>();
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.retry());
  }

  /// La semaine est relue dans tous les cas.
  Future<void> _send(Future<void> Function() action, String done) =>
      reportAction(context, action, done: done, check: 'Vérifie ta semaine');

  Future<void> _remove(PlannedMeal meal) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Supprimer ce repas ?',
      message: meal.recurring
          ? '« ${meal.name} » disparaîtra de toutes les semaines. Les commandes déjà passées restent.'
          : '« ${meal.name} » sera retiré de ta semaine.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final controller = context.read<MealWeekController>();
    await _send(() => controller.remove(meal), 'Repas supprimé.');
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MealWeekController>();
    final week = controller.week;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Ma semaine'),
      ),
      body: week == null
          ? controller.error == null
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.m),
                    child: CatalogSkeleton(itemCount: 3),
                  )
                : AppStateMessage(
                    icon: Icons.wifi_off,
                    title: 'Semaine indisponible',
                    message: controller.error!,
                    actionLabel: 'Réessayer',
                    onAction: controller.retry,
                  )
          : !week.enabled
          ? const AppStateMessage(
              icon: Icons.event_busy_outlined,
              title: 'Planning fermé',
              message: 'Le planning de repas n’est pas ouvert pour le moment.',
            )
          : RefreshIndicator(
              onRefresh: controller.retry,
              child: _body(context, controller, week),
            ),
      bottomNavigationBar: week?.enabled == true
          ? StickyActionBar(
              child: ElevatedButton.icon(
                onPressed: controller.busy
                    ? null
                    : () => context.push(AppRoutes.mealEdit),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Ajouter un repas'),
              ),
            )
          : null,
    );
  }

  Widget _body(
    BuildContext context,
    MealWeekController controller,
    MealWeek week,
  ) {
    final t = Theme.of(context).textTheme;
    final days = {for (final meal in week.meals) meal.date}.toList()..sort();
    final current = Formatters.mondayOf(week.today) == week.monday;
    final subscription = context.watch<SubscriptionController>().subscription;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Semaine précédente',
              icon: const Icon(Icons.chevron_left),
              onPressed: week.previous == null
                  ? null
                  : () => controller.show(week.previous),
            ),
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  Formatters.week(week.monday),
                  textAlign: TextAlign.center,
                  style: t.titleMedium,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Semaine suivante',
              icon: const Icon(Icons.chevron_right),
              onPressed: week.next == null
                  ? null
                  : () => controller.show(week.next),
            ),
          ],
        ),
        if (!current)
          Center(
            child: TextButton(
              onPressed: controller.show,
              child: const Text('Revenir à cette semaine'),
            ),
          ),
        if (subscription?.current case final period?)
          TextButton(
            onPressed: () => context.push(AppRoutes.subscription),
            child: Text(
              subscription!.paused
                  ? 'Abonnement en pause'
                  : 'Abonnement : ${availableMeals(subscription.available)} · fin le ${Formatters.dayOf(period.lastDay!)}',
              textAlign: TextAlign.center,
            ),
          ),
        if (controller.loading || controller.busy)
          const LinearProgressIndicator(),
        if (controller.error != null) ...[
          const SizedBox(height: AppSpacing.s),
          AppNotice(
            tone: AppNoticeTone.warning,
            title: 'Semaine non actualisée',
            message: controller.error!,
          ),
          TextButton(
            onPressed: controller.retry,
            child: const Text('Réessayer'),
          ),
        ],
        if (days.isEmpty)
          const AppStateMessage(
            icon: Icons.calendar_month_outlined,
            title: 'Aucun repas cette semaine',
            message:
                'Prévois un repas une fois, ou chaque semaine le même jour.',
          ),
        for (final day in days) ...[
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    Formatters.dayLabel(day, today: week.today),
                    style: t.titleSmall,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copier ${Formatters.day(day)}',
                icon: const Icon(Icons.copy_outlined, size: 20),
                onPressed: () => CopyWeekSheet.show(context, day: day),
              ),
            ],
          ),
          for (final meal in week.meals)
            if (meal.date == day)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s),
                child: _card(context, controller, meal, week.automationEnabled),
              ),
        ],
        if (days.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              children: [
                SummaryRow(
                  label: 'Estimation de la semaine',
                  value: Formatters.price(week.estimate.total),
                  emphasize: true,
                ),
                if (week.estimate.covered > 0)
                  SummaryRow(
                    label: 'Couvert par l’abonnement',
                    value: '- ${Formatters.price(week.estimate.covered)}',
                    valueColor: AppColors.success,
                  ),
                Text(
                  'Le prix définitif est confirmé au moment de commander.',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: controller.busy
                ? null
                : () => CopyWeekSheet.show(context),
            icon: const Icon(Icons.copy_all_outlined),
            label: const Text('Copier cette semaine'),
          ),
        ],
      ],
    );
  }

  Widget _card(
    BuildContext context,
    MealWeekController controller,
    PlannedMeal meal,
    bool automation,
  ) {
    final t = Theme.of(context).textTheme;
    final quiet = t.bodySmall?.copyWith(color: AppColors.secondaryText);
    final estimate = meal.estimate;
    final actions = _actions(context, controller, meal, automation);
    final alone = _automation(meal);
    final card = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [meal.slotLabel, ?meal.addressLabel].join(' · '),
                  style: t.bodyMedium,
                ),
                Text(meal.name, style: t.titleSmall),
                for (final dish in meal.items)
                  Text(
                    [
                      '${dish.quantity} × ${dish.name}',
                      if (dish.details.isNotEmpty) dish.details,
                    ].join(' · '),
                    style: t.bodyMedium,
                  ),
                const SizedBox(height: 4),
                Text(
                  meal.state.label,
                  style: t.labelLarge?.copyWith(
                    color: switch (meal.state) {
                      MealState.toConfirm => AppColors.warning,
                      MealState.planned ||
                      MealState.ordered => AppColors.success,
                      _ => AppColors.secondaryText,
                    },
                  ),
                ),
                if (meal.reason != null) Text(meal.reason!, style: t.bodySmall),
                if (estimate != null)
                  Text(
                    [
                      'Estimation : ${Formatters.price(estimate.total)}',
                      if (estimate.covered > 0)
                        '${Formatters.price(estimate.covered)} couverts par l’abonnement',
                    ].join(', dont '),
                    style: quiet,
                  ),
                if (meal.orderable && (estimate?.covered ?? 0) > 0)
                  Text(
                    '${Formatters.price(estimate!.total - estimate.covered)} à payer',
                    style: t.bodyMedium,
                  ),
                if (alone != null) Text(alone, style: t.bodySmall),
                if (meal.recurring)
                  Text(
                    [
                      meal.endsOn == null
                          ? 'Chaque semaine'
                          : 'Chaque semaine jusqu’au ${Formatters.day(meal.endsOn!)}',
                      if (meal.changed) 'modifié cette semaine',
                    ].join(' · '),
                    style: quiet,
                  ),
              ],
            ),
          ),
        ),
        if (actions.isNotEmpty)
          PopupMenuButton<VoidCallback>(
            enabled: !controller.busy,
            tooltip: 'Actions pour ${meal.name}',
            icon: const Icon(Icons.more_vert, color: AppColors.secondaryText),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              for (final (label, action) in actions)
                PopupMenuItem(value: action, child: Text(label)),
            ],
          ),
      ],
    );
    return AppCard(
      child: !meal.orderable
          ? card
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                card,
                const SizedBox(height: AppSpacing.s),
                OutlinedButton(
                  onPressed: controller.busy
                      ? null
                      : () async {
                          await context.push(
                            AppRoutes.mealOrder(meal.scheduleId, meal.monday),
                          );
                          // Revenu sans commander : le repas a pu changer ailleurs.
                          controller.retry();
                        },
                  child: Semantics(
                    label: 'Commander ${meal.name}',
                    excludeSemantics: true,
                    child: const Text('Commander'),
                  ),
                ),
              ],
            ),
    );
  }

  /// Ce que l'accord de la série fait de cette semaine.
  static String? _automation(PlannedMeal meal) => switch (meal.automation) {
    'TO_CONFIRM' => 'Commande automatique à confirmer',
    'STOPPED' => 'Commande automatique arrêtée',
    'ON' when meal.automatic => 'Commande automatique la veille',
    'ON'
        when meal.state == MealState.planned ||
            meal.state == MealState.toConfirm =>
      'À commander toi-même cette semaine',
    _ => null,
  };

  List<(String, VoidCallback)> _actions(
    BuildContext context,
    MealWeekController controller,
    PlannedMeal meal,
    bool automation,
  ) => [
    if (meal.orderId case final id?)
      ('Voir la commande', () => context.push('${AppRoutes.orderDetail}/$id')),
    if (!meal.deleted) ...[
      if (meal.open || meal.recurring)
        (
          'Modifier',
          () => context.push(AppRoutes.mealIn(meal.scheduleId, meal.monday)),
        ),
      if (meal.state == MealState.skipped)
        (
          'Rétablir cette semaine',
          () => _send(
            () => controller.setWeek(meal, skipped: false),
            'Repas rétabli.',
          ),
        )
      else if (meal.open && meal.recurring)
        (
          'Sauter cette semaine',
          () => _send(
            () => controller.setWeek(meal, skipped: true),
            'Repas sauté cette semaine.',
          ),
        ),
      if (meal.state == MealState.suspended)
        (
          'Reprendre',
          () => _send(
            () => controller.update(meal, const MealChanges(), enabled: true),
            'Repas repris.',
          ),
        )
      else if (meal.recurring)
        (
          'Suspendre',
          () => _send(
            () => controller.update(meal, const MealChanges(), enabled: false),
            'Repas suspendu. Rien ne sera prévu avant la reprise.',
          ),
        ),
      if (meal.recurring &&
          (automation || const ['ON', 'TO_CONFIRM'].contains(meal.automation)))
        (
          'Commande automatique',
          () => context.push(AppRoutes.mealAutomation(meal.scheduleId)),
        ),
      ('Supprimer', () => _remove(meal)),
    ],
  ];
}
