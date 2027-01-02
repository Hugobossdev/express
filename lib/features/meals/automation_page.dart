import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/meal_automation.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/shared/widgets/report_action.dart';
import 'package:miadounou/theme.dart';

/// L'accord du client pour une série, séparé de l'achat de l'abonnement.
/// Tout est écrit avant le bouton ; le serveur dit si c'est possible.
class AutomationPage extends StatefulWidget {
  const AutomationPage({super.key, required this.scheduleId});
  final String scheduleId;
  @override
  State<AutomationPage> createState() => _AutomationPageState();
}

class _AutomationPageState extends State<AutomationPage> {
  late final MealWeekController _week = context.read<MealWeekController>();
  MealAutomation? _read;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final next = await _week.repository.automation(widget.scheduleId);
      if (!mounted) return;
      setState(() {
        _read = next;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = userErrorMessage(error));
    }
  }

  /// Relu dans tous les cas : accepté, refusé ou sans réponse.
  Future<void> _send(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    await reportAction(
      context,
      action,
      done: done,
      check: 'Vérifie ton accord',
    );
    if (!mounted) return;
    await _load();
    _week.retry();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final read = _read;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.mealWeek),
        title: const Text('Commande automatique'),
      ),
      body: read == null
          ? _error == null
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.m),
                    child: CatalogSkeleton(itemCount: 2),
                  )
                : AppStateMessage(
                    icon: Icons.wifi_off,
                    title: 'Accord indisponible',
                    message: _error!,
                    actionLabel: 'Réessayer',
                    onAction: () {
                      setState(() => _error = null);
                      _load();
                    },
                  )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: _content(context, read),
            ),
      bottomNavigationBar: read == null || _error != null
          ? null
          : _actions(read),
    );
  }

  Widget? _actions(MealAutomation read) {
    final allow = read.enabled && read.reason == null && !read.on;
    if (!allow && !read.agreed) return null;
    return StickyActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (allow)
            ElevatedButton(
              onPressed: _busy
                  ? null
                  : () => _send(
                      () => _week.repository.allow(read),
                      'Commande automatique activée.',
                    ),
              child: const Text('Autoriser ces commandes'),
            ),
          if (read.agreed)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _send(
                      () => _week.repository.revoke(read.scheduleId),
                      'Accord retiré. Les commandes déjà passées restent.',
                    ),
              child: const Text('Retirer mon accord'),
            ),
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, MealAutomation read) {
    final t = Theme.of(context).textTheme;
    final grace = context.watch<SubscriptionController>().rules?.renewalDays;
    final first = read.firstAt;
    final notices = [
      if (_error != null)
        ('Accord non actualisé', _error!)
      else if (!read.enabled)
        (
          'Option fermée',
          'Les commandes automatiques ne sont pas ouvertes pour le moment. Commande ce repas depuis ta semaine.',
        ),
      if (read.state == 'TO_CONFIRM')
        (
          'À confirmer',
          'Ce repas a changé depuis ton accord. Rien ne part seul tant que tu ne l’as pas confirmé.',
        ),
      if (read.state == 'STOPPED')
        (
          'Accord arrêté',
          switch (read.stopped) {
            'CONDITIONS_CHANGED' => 'Les conditions de ta formule ont changé.',
            'SUBSCRIPTION_CANCELED' => 'Ton abonnement a été résilié.',
            'SUBSCRIPTION_ENDED' => 'Ton abonnement est terminé.',
            _ => 'Ton accord n’est plus valable.',
          },
        ),
      if (read.enabled && read.reason != null)
        (
          read.on ? 'La prochaine commande est bloquée' : 'Impossible ici',
          '${read.reason!} Tu peux toujours commander ce repas toi-même depuis ta semaine.',
        ),
    ];
    return [
      for (final (title, message) in notices)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: AppNotice(
            tone: AppNoticeTone.warning,
            title: title,
            message: message,
          ),
        ),
      if (_error != null)
        TextButton(onPressed: _load, child: const Text('Réessayer')),
      if (read.consentAt case final since? when read.on)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: Text(
            'Accord donné le ${Formatters.dateTime(since)}.',
            style: t.bodyMedium,
          ),
        ),
      AppCard(
        child: Column(
          children: [
            SummaryRow(
              label: 'Fréquence',
              value: [
                'Chaque ${Formatters.weekdays([read.dayOfWeek])} à ${read.time}',
                if (read.endsOn != null)
                  'jusqu’au ${Formatters.day(read.endsOn!)}',
              ].join(' '),
            ),
            if (read.address != null)
              SummaryRow(label: 'Adresse', value: read.address!),
            for (final dish in read.dishes)
              SummaryRow(
                label: '${dish.quantity} × ${dish.name}',
                value: dish.details,
              ),
            if (first != null) ...[
              SummaryRow(
                label: 'Première livraison',
                value: Formatters.dayOf(first),
              ),
              SummaryRow(
                label: 'Commandée',
                value:
                    '${read.hoursBefore} heures avant la plage, le ${Formatters.dayOf(first.subtract(Duration(hours: read.hoursBefore)))}',
              ),
            ],
            if (read.mealsPerOrder != null)
              SummaryRow(
                label: 'Repas employés à chaque fois',
                value: '${read.mealsPerOrder}',
              ),
            if (read.formula != null)
              SummaryRow(label: 'Formule', value: read.formula!),
            const Divider(height: 18),
            SummaryRow(
              label: 'Montant maximal',
              value:
                  '${Formatters.price(read.maxTotal)} en plus de ton abonnement',
              emphasize: true,
            ),
          ],
        ),
      ),
      const SectionHeader(title: 'Ce que tu acceptes'),
      for (final rule in [
        'Si un plat, un prix, un allergène ou la cuisine ne le permet pas, rien n’est commandé. Tu es prévenu et tu choisis.',
        'Chaque commande s’annule comme les autres, tant que la cuisine ne l’a pas acceptée. Ses repas te sont alors rendus.',
        'Modifier les plats, le jour, l’heure ou l’adresse de toutes les semaines suspend l’accord jusqu’à ta confirmation.',
        'L’accord s’arrête si ta formule change, si tu résilies${grace == null ? ' ou si tu ne renouvelles pas.' : ', ou $grace jours après la fin sans renouvellement.'}',
        'Tu peux le retirer à tout moment. Les commandes déjà passées restent.',
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s),
          child: Text('• $rule', style: t.bodyMedium),
        ),
      if (read.reason != null)
        TextButton(
          onPressed: () => context.push(AppRoutes.subscription),
          child: const Text('Voir mon abonnement'),
        ),
    ];
  }
}
