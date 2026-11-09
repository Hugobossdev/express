import 'package:flutter/services.dart';

import '../orders/order_tracking_page.dart';

import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/engagement_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// P2/P3 feature surfaces. They use the EngagementRepository boundary, which
/// resolves to Core API in real mode and to explicit mock data in demo mode.

class GroupOrderPage extends StatefulWidget {
  const GroupOrderPage({super.key});

  @override
  State<GroupOrderPage> createState() => _GroupOrderPageState();
}

class _GroupOrderPageState extends State<GroupOrderPage> {
  final _nameController = TextEditingController();
  final _joinCodeController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _joinCodeController.dispose();
    super.dispose();
  }

  Future<void> _createGroup() async {
    if (_busy) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Donne un nom à la commande.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final group = await context.read<EngagementController>().createGroup(
        name,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Session « ${group.name} » créée. Code prêt à partager.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Création impossible : $error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinGroup() async {
    if (_busy) return;
    final code = _joinCodeController.text.trim();
    if (code.isEmpty) return;
    setState(() => _busy = true);
    try {
      await context.read<EngagementController>().joinGroup(code);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Session rejointe.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de rejoindre la session : $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context
        .watch<CatalogController>()
        .recommended
        .take(3)
        .toList();
    final engagement = context.watch<EngagementController>();
    final activeGroup = engagement.activeGroup;
    return _FeatureScaffold(
      title: 'Commande de groupe',
      icon: Icons.groups_outlined,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _IntroCard(
            icon: Icons.link_rounded,
            title: 'Une session pour se retrouver',
            body: 'Crée une session et partage son code. Les ajouts restent dans ton panier personnel : le panier partagé et le paiement groupé ne sont pas disponibles.',
          ),
          if (activeGroup != null && !activeGroup.sharedCheckoutAvailable) ...[
            const SizedBox(height: AppSpacing.m),
            const _InfoBanner(
              text: 'Cette session réunit les participants. Chaque personne commande et paie séparément.',
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          Text(
            '1. Nom de la commande',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(hintText: 'Déjeuner de l’équipe'),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(
            '2. Rejoindre une session existante',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _joinCodeController,
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _joinGroup(),
                  decoration: const InputDecoration(
                    hintText: 'Code d’invitation',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              IconButton.filled(
                onPressed: _busy ? null : _joinGroup,
                icon: const Icon(Icons.login),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          _CodeCard(code: activeGroup?.code ?? '—'),
          if (activeGroup != null && activeGroup.participants.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s),
            Text(
              'Participants connectés',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              children: activeGroup.participants
                  .map((participant) => Chip(label: Text(participant.name)))
                  .toList(),
            ),
          ],
          const SizedBox(height: AppSpacing.l),
          Text(
            'Suggestions pour ton panier',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          ...products.map(
            (product) => _ProductActionTile(
              product: product,
              actionLabel: 'Ajouter',
              onAction: () => _addProduct(context, product),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          ElevatedButton.icon(
            onPressed: _busy ? null : _createGroup,
            icon: const Icon(Icons.rocket_launch_outlined),
            label: Text(_busy ? 'Connexion…' : 'Créer la commande de groupe'),
          ),
        ],
      ),
    );
  }
}

class ScheduledMealsPage extends StatefulWidget {
  const ScheduledMealsPage({super.key});

  @override
  State<ScheduledMealsPage> createState() => _ScheduledMealsPageState();
}

class _ScheduledMealsPageState extends State<ScheduledMealsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<EngagementController>().loadSchedules(),
    );
  }

  void _addPlan() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _PlanEditor(
        onSave: (plan) async {
          try {
            await context.read<EngagementController>().createSchedule(
              name: plan.name,
              dayOfWeek: plan.dayOfWeek,
              time: plan.time,
            );
            if (context.mounted) Navigator.pop(context);
          } catch (error) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Création impossible : $error')),
              );
            }
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final engagement = context.watch<EngagementController>();
    return _FeatureScaffold(
      title: 'Repas programmés',
      icon: Icons.event_available_outlined,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _IntroCard(
            icon: Icons.calendar_month_outlined,
            title: 'Ton rythme, ton menu',
            body: 'Prépare tes prochaines commandes et garde la main sur chaque créneau.',
          ),
          const SizedBox(height: AppSpacing.m),
          _LoadFeedback(name: 'schedules', retry: engagement.loadSchedules),
          if (engagement.schedules.isEmpty &&
              engagement.loading['schedules'] != true &&
              engagement.loadErrors['schedules'] == null)
            const _InfoBanner(
              text: 'Aucun créneau enregistré. Programme ton prochain repas.',
            ),
          ...engagement.schedules.map(
            (schedule) => Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.s),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.surfaceSoft,
                  child: Icon(Icons.restaurant_outlined, color: AppColors.ink),
                ),
                title: Text(
                  schedule.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text('${schedule.dayLabel} · ${schedule.time}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch.adaptive(
                      value: schedule.enabled,
                      onChanged: engagement.actionBusy(schedule.id)
                          ? null
                          : (value) => _featureAction(
                              context,
                              () => engagement.toggleSchedule(schedule, value),
                            ),
                    ),
                    IconButton(
                      tooltip: 'Supprimer ce repas programmé',
                      onPressed: engagement.actionBusy(schedule.id)
                          ? null
                          : () async {
                              final confirmed = await _confirmDestructive(
                                context,
                                title: 'Supprimer « ${schedule.name} » ?',
                                message: 'Ce repère disparaîtra de tes repas programmés.',
                                action: 'Supprimer',
                              );
                              if (!confirmed || !context.mounted) return;
                              await _featureAction(
                                context,
                                () => engagement.deleteSchedule(schedule.id),
                              );
                            },
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _addPlan,
            icon: const Icon(Icons.add),
            label: const Text('Programmer un repas'),
          ),
          const SizedBox(height: AppSpacing.m),
          const _InfoBanner(
            text: 'Ce créneau est un repère personnel. Aucune commande ni livraison n’est déclenchée automatiquement.',
          ),
        ],
      ),
    );
  }
}

class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key});

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  int _budget = 5000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() =>
      context.read<EngagementController>()
      // The current Core API recommendation contract filters by budget; mood
      // remains a presentation preference until it has a shared tag contract.
      .loadRecommendations(budget: _budget);

  @override
  Widget build(BuildContext context) {
    final engagement = context.watch<EngagementController>();
    final recommendations = engagement.recommendations;
    return _FeatureScaffold(
      title: 'Assistant culinaire',
      icon: Icons.auto_awesome_outlined,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _IntroCard(
            icon: Icons.auto_awesome,
            title: 'Compose ton envie',
            body: 'Choisis un budget par plat pour retrouver les produits correspondants du catalogue.',
          ),
          const SizedBox(height: AppSpacing.l),
          Text(
            'Budget maximum · ${Formatters.price(_budget)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Slider(
            value: _budget.toDouble(),
            min: 2500,
            max: 10000,
            divisions: 15,
            label: Formatters.price(_budget),
            onChanged: (value) => setState(() => _budget = value.round()),
            onChangeEnd: (_) => _refresh(),
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            'Pour toi, je choisirais',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.s),
          _LoadFeedback(name: 'recommendations', retry: _refresh),
          if (recommendations.isEmpty &&
              engagement.loading['recommendations'] != true &&
              engagement.loadErrors['recommendations'] == null)
            const _InfoBanner(
              text: 'Aucune recommandation reçue pour ce budget. Ajuste le curseur puis réessaie.',
            ),
          ...recommendations.map(
            (product) => _ProductActionTile(
              product: product,
              actionLabel: 'Ajouter',
              onAction: () => _addProduct(context, product),
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          TextButton.icon(
            onPressed: () => context.push(AppRoutes.explore),
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Voir toute la carte'),
          ),
        ],
      ),
    );
  }
}

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  String? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<EngagementController>().loadSubscriptions(),
    );
  }

  Future<void> _activate() async {
    if (_selected == null) return;
    try {
      final subscription = await context
          .read<EngagementController>()
          .createSubscription(_selected!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              subscription.status == 'PENDING_PAYMENT'
                  ? 'Demande enregistrée. Le paiement récurrent doit encore être configuré.'
                  : 'Abonnement ${subscription.plan} créé.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Activation impossible : $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final engagement = context.watch<EngagementController>();
    return _FeatureScaffold(
      title: 'Abonnements repas',
      icon: Icons.card_membership_outlined,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _IntroCard(
            icon: Icons.autorenew_outlined,
            title: 'Mange mieux, sans y penser',
            body: 'Enregistre une demande de formule. Le paiement récurrent et la livraison automatique ne sont pas encore disponibles.',
          ),
          const SizedBox(height: AppSpacing.m),
          _LoadFeedback(
            name: 'subscriptions',
            retry: engagement.loadSubscriptions,
          ),
          if (engagement.loading['subscriptions'] != true &&
              engagement.loadErrors['subscriptions'] == null &&
              engagement.subscriptionPlans.isEmpty)
            const Text('Aucune formule disponible pour le moment.'),
          ...engagement.subscriptionPlans.map(
            (plan) => Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.s),
              child: ListTile(
                onTap: () => setState(() => _selected = plan.code),
                leading: Icon(
                  _selected == plan.code
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: _selected == plan.code
                      ? AppColors.primary
                      : AppColors.secondaryText,
                ),
                title: Text(
                  plan.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${plan.mealsPerWeek} repas / semaine · ${plan.billingPeriod}',
                ),
                isThreeLine: true,
                trailing: Text(
                  Formatters.price(plan.price),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.action,
                  ),
                ),
              ),
            ),
          ),
          ...engagement.subscriptions.map(
            (subscription) => ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text('Abonnement ${subscription.plan}'),
              subtitle: Text(
                'Statut : ${{'PENDING_PAYMENT': 'En attente de paiement', 'ACTIVE': 'Actif', 'PAUSED': 'En pause', 'CANCELLED': 'Annulé', 'CANCELED': 'Annulé'}[subscription.status] ?? 'À vérifier'}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (subscription.status == 'ACTIVE')
                    IconButton(
                      tooltip: 'Mettre en pause',
                      onPressed: engagement.actionBusy(subscription.id)
                          ? null
                          : () => _featureAction(
                              context,
                              () =>
                                  engagement.pauseSubscription(subscription.id),
                            ),
                      icon: const Icon(Icons.pause_circle_outline),
                    ),
                  // Same states the backend accepts for a cancellation.
                  if (const [
                    'PENDING_PAYMENT',
                    'ACTIVE',
                    'PAUSED',
                  ].contains(subscription.status))
                    IconButton(
                      tooltip: 'Annuler l’abonnement',
                      onPressed: engagement.actionBusy(subscription.id)
                          ? null
                          : () async {
                              final confirmed = await _confirmDestructive(
                                context,
                                title:
                                    'Annuler l’abonnement ${subscription.plan} ?',
                                message: 'L’abonnement sera arrêté. Tu pourras en demander un nouveau plus tard.',
                                action: 'Annuler l’abonnement',
                                keep: 'Conserver',
                              );
                              if (!confirmed || !context.mounted) return;
                              await _featureAction(
                                context,
                                () => engagement.cancelSubscription(
                                  subscription.id,
                                ),
                              );
                            },
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: AppColors.danger,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          ElevatedButton(
            onPressed: _selected == null ? null : _activate,
            child: const Text('Demander cette formule'),
          ),
          const SizedBox(height: AppSpacing.m),
          const _InfoBanner(
            text: 'Une demande ne déclenche ni paiement ni livraison automatique.',
          ),
        ],
      ),
    );
  }
}

class VoiceOrderPage extends StatefulWidget {
  const VoiceOrderPage({super.key});

  @override
  State<VoiceOrderPage> createState() => _VoiceOrderPageState();
}

class _VoiceOrderPageState extends State<VoiceOrderPage> {
  final _textController = TextEditingController();
  AssistantInterpretation? _interpretation;
  bool _interpreting = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _interpret() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _interpreting) return;
    setState(() {
      _interpreting = true;
      _interpretation = null;
    });
    try {
      final result = await context.read<EngagementController>().interpretOrder(
        text,
      );
      if (!mounted) return;
      setState(() => _interpretation = result);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Interprétation impossible : $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _interpreting = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FeatureScaffold(
    title: 'Commande par texte',
    icon: Icons.mic_none_outlined,
    child: ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        _IntroCard(
          icon: Icons.record_voice_over_outlined,
          title: 'Écris ce qui te ferait plaisir',
          body: AppEnvironment.useDemoData
              ? 'Écris une phrase comme « un burger » puis valide pour tester le catalogue local.'
              : 'Saisis une phrase pour retrouver les produits et les quantités. Confirme chaque article avant de l’ajouter.',
        ),
        const SizedBox(height: AppSpacing.l),
        TextField(
          controller: _textController,
          onSubmitted: (_) => _interpret(),
          decoration: const InputDecoration(
            labelText: 'Ta commande',
            hintText: 'Ex. un burger et des frites',
            prefixIcon: Icon(Icons.chat_bubble_outline),
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        const Text(
          'La saisie vocale n’est pas disponible. Utilise le champ texte.',
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: _interpreting ? null : _interpret,
          icon: const Icon(Icons.search),
          label: Text(_interpreting ? 'Recherche…' : 'Interpréter'),
        ),
        if (_interpretation != null &&
            (_interpretation!.unmatched.isNotEmpty ||
                _interpretation!.ambiguous.isNotEmpty)) ...[
          const SizedBox(height: AppSpacing.m),
          _InfoBanner(
            text: [
              if (_interpretation!.unmatched.isNotEmpty)
                'Non reconnu : ${_interpretation!.unmatched.join(', ')}',
              if (_interpretation!.ambiguous.isNotEmpty)
                'Choix à confirmer : ${_interpretation!.ambiguous.map((item) => item.candidateNames.join(' / ')).join(', ')}',
            ].join('\n'),
          ),
        ],
        if (_interpretation != null && _interpretation!.items.isEmpty)
          const Text('Aucun produit identifié. Précise les noms des plats.'),
        for (final item in _interpretation?.items ?? <AssistantOrderItem>[])
          Builder(
            builder: (context) {
              final product = context
                  .watch<CatalogController>()
                  .products
                  .where((p) => p.id == item.productId)
                  .firstOrNull;
              if (product == null) {
                return const Text(
                  'Produit non disponible dans le catalogue chargé.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Quantité demandée : ${item.quantity}'),
                  _ProductActionTile(
                    product: product,
                    actionLabel: item.requiresConfiguration
                        ? 'Configurer'
                        : 'Ajouter ${item.quantity}',
                    onAction: () =>
                        _addProduct(context, product, quantity: item.quantity),
                  ),
                ],
              );
            },
          ),
        const SizedBox(height: AppSpacing.l),
        TextButton(
          onPressed: () => context.go(AppRoutes.cart),
          child: const Text('Voir le panier'),
        ),
      ],
    ),
  );
}

class PaymentResultPage extends StatelessWidget {
  const PaymentResultPage({super.key, this.orderId, this.success = true});
  final String? orderId;
  final bool success;

  @override
  Widget build(BuildContext context) => orderId != null
      ? OrderDetailPage(orderId: orderId!)
      : Scaffold(
          appBar: AppBar(title: const Text('Vérification du paiement')),
          body: Center(
            child: FilledButton(
              onPressed: () => context.go(AppRoutes.orders),
              child: const Text('Consulter mes commandes'),
            ),
          ),
        );
}

class _FeatureScaffold extends StatelessWidget {
  const _FeatureScaffold({
    required this.title,
    required this.icon,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: Text(title),
      leading: const AppBackButton(fallback: AppRoutes.account),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Icon(icon, color: AppColors.ink),
        ),
      ],
    ),
    body: SafeArea(child: child),
  );
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => AppCard(
    color: AppColors.surfaceSoft,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.ink, size: 28),
        const SizedBox(width: AppSpacing.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                body,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.secondaryText),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.m),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.md),
      border: const Border.fromBorderSide(BorderSide(color: AppColors.border)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: AppColors.ink, size: 20),
        const SizedBox(width: AppSpacing.s),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      children: [
        const Icon(Icons.qr_code_2_rounded, color: AppColors.ink, size: 34),
        const SizedBox(width: AppSpacing.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Code d’invitation',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              Text(
                code,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(letterSpacing: 1.2),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: code == '—'
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Code d’invitation copié.')),
                    );
                  }
                },
          icon: const Icon(Icons.copy_outlined),
        ),
      ],
    ),
  );
}

class _ProductActionTile extends StatelessWidget {
  const _ProductActionTile({
    required this.product,
    required this.actionLabel,
    required this.onAction,
  });
  final Product product;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: AppSpacing.s),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: 4,
      ),
      title: Text(
        product.name,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        '${Formatters.price(product.basePrice)} · ${product.prepMinutes} min',
      ),
      trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
    ),
  );
}

class _PlanEditor extends StatefulWidget {
  const _PlanEditor({required this.onSave});
  final Future<void> Function(_MealPlan) onSave;

  @override
  State<_PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<_PlanEditor> {
  static const _days = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];
  final _name = TextEditingController();
  bool _saving = false;
  String _day = 'Lundi';
  String _time = '12h30';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.m,
        right: AppSpacing.m,
        top: AppSpacing.m,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.m,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nouveau repas', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nom'),
          ),
          const SizedBox(height: AppSpacing.s),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _day,
                  items: _days
                      .map(
                        (day) => DropdownMenuItem(value: day, child: Text(day)),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _day = value ?? _day),
                  decoration: const InputDecoration(labelText: 'Jour'),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _time,
                  items: ['12h30', '13h00', '19h30', '20h00']
                      .map(
                        (time) =>
                            DropdownMenuItem(value: time, child: Text(time)),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _time = value ?? _time),
                  decoration: const InputDecoration(labelText: 'Heure'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () async {
                    final name = _name.text.trim();
                    if (name.isEmpty) return;
                    setState(() => _saving = true);
                    try {
                      await widget.onSave(
                        _MealPlan(name, _days.indexOf(_day) + 1, _time),
                      );
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: const Text('Ajouter le créneau'),
          ),
        ],
      ),
    );
  }
}

class _MealPlan {
  const _MealPlan(this.name, this.dayOfWeek, this.time);
  final String name;
  final int dayOfWeek;
  final String time;
}

Future<void> _addProduct(
  BuildContext context,
  Product product, {
  int quantity = 1,
}) async {
  if (product.configurable) {
    context.push('${AppRoutes.builder}/${product.id}?quantity=$quantity');
    return;
  }
  try {
    await context.read<CartController>().addItem(
      CartItem.fromBuilder(
        id: 'quick-${product.id}-${DateTime.now().microsecondsSinceEpoch}',
        product: product,
        variant: null,
        modifiers: const [],
        quantity: quantity,
      ),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${product.name} ajouté au panier.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ajout non confirmé : $e')));
    }
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Asks before an action that cannot be undone. True when confirmed.
Future<bool> _confirmDestructive(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String keep = 'Annuler',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(keep),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed == true;
}

Future<void> _featureAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Modification non confirmée : $e')),
      );
    }
  }
}

class _LoadFeedback extends StatelessWidget {
  const _LoadFeedback({required this.name, required this.retry});
  final String name;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<EngagementController>();
    if (c.loading[name] == true) return const LinearProgressIndicator();
    if (c.loadErrors[name] != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.loadErrors[name]!),
          TextButton(onPressed: retry, child: const Text('Réessayer')),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}
