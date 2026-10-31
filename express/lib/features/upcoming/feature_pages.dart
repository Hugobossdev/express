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
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Donne un nom à la commande.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final group = await context.read<EngagementController>().createGroup(name);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Session « ${group.name} » créée. Code prêt à partager.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Création impossible : $error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinGroup() async {
    final code = _joinCodeController.text.trim();
    if (code.isEmpty) return;
    setState(() => _busy = true);
    try {
      await context.read<EngagementController>().joinGroup(code);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Session rejointe.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Impossible de rejoindre la session : $error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<CatalogController>().recommended.take(3).toList();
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
            title: 'Un panier partagé, simplement',
            body:
                'Crée une session, invite tes proches et centralise tous les choix avant de payer.',
          ),
          if (activeGroup != null && !activeGroup.sharedCheckoutAvailable) ...[
            const SizedBox(height: AppSpacing.m),
            const _InfoBanner(
                text:
                    'La session est partagée côté serveur. Le paiement groupé n’est pas encore activé : le responsable finalise le checkout.'),
          ],
          const SizedBox(height: AppSpacing.m),
          Text('1. Nom de la commande',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          TextField(
              controller: _nameController,
              decoration:
                  const InputDecoration(hintText: 'Déjeuner de l’équipe')),
          const SizedBox(height: AppSpacing.l),
          Text('2. Rejoindre une session existante',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Row(children: [
            Expanded(child: TextField(controller: _joinCodeController,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _joinGroup(),
                decoration: const InputDecoration(hintText: 'Code d’invitation'))),
            const SizedBox(width: AppSpacing.s),
            IconButton.filled(
                onPressed: _busy ? null : _joinGroup, icon: const Icon(Icons.login)),
          ]),
          const SizedBox(height: AppSpacing.l),
          _CodeCard(code: activeGroup?.code ?? '—'),
          if (activeGroup != null && activeGroup.participants.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s),
            Text('Participants connectés',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(spacing: 8, children: activeGroup.participants
                .map((participant) => Chip(label: Text(participant.name)))
                .toList()),
          ],
          const SizedBox(height: AppSpacing.l),
          Text('Suggestions à ajouter',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          ...products.map((product) => _ProductActionTile(
              product: product,
              actionLabel: 'Ajouter',
              onAction: () => _addProduct(context, product))),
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
        (_) => context.read<EngagementController>().loadSchedules());
  }

  void _addPlan() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          _PlanEditor(onSave: (plan) async {
            try {
              await context.read<EngagementController>().createSchedule(
                  name: plan.name, dayOfWeek: plan.dayOfWeek, time: plan.time);
              if (context.mounted) Navigator.pop(context);
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Création impossible : $error')));
              }
            }
          }),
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
                body:
                    'Prépare tes prochaines commandes et garde la main sur chaque créneau.'),
            const SizedBox(height: AppSpacing.m),
            if (engagement.schedules.isEmpty)
              const _InfoBanner(
                  text: 'Aucun créneau enregistré. Programme ton prochain repas.'),
            ...engagement.schedules.map((schedule) => Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s),
                  child: SwitchListTile.adaptive(
                    value: schedule.enabled,
                    onChanged: (value) => engagement.toggleSchedule(schedule, value),
                    title: Text(schedule.name,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${schedule.dayLabel} · ${schedule.time}'),
                    secondary: const CircleAvatar(
                        backgroundColor: AppColors.surfaceSoft,
                        child: Icon(Icons.restaurant_outlined,
                            color: AppColors.primary)),
                  ),
                )),
            OutlinedButton.icon(
                onPressed: _addPlan,
                icon: const Icon(Icons.add),
                label: const Text('Programmer un repas')),
            const SizedBox(height: AppSpacing.m),
            const _InfoBanner(
                text:
                    'Le créneau est enregistré par le Core API. La commande automatique reste désactivée tant que le paiement récurrent n’est pas configuré.'),
          ],
        ));
  }
}

class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key});

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  String _mood = 'Réconfortant';
  int _budget = 5000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() => context
      .read<EngagementController>()
      // The current Core API recommendation contract filters by budget; mood
      // remains a presentation preference until it has a shared tag contract.
      .loadRecommendations(budget: _budget);

  @override
  Widget build(BuildContext context) {
    final recommendations = context.watch<EngagementController>().recommendations;
    return _FeatureScaffold(
      title: 'Assistant culinaire',
      icon: Icons.auto_awesome_outlined,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _IntroCard(
              icon: Icons.auto_awesome,
              title: 'Compose ton envie',
              body:
                  'Réponds à deux questions et obtiens une sélection adaptée à ton moment.'),
          const SizedBox(height: AppSpacing.l),
          Text('Quelle envie aujourd’hui ?',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['Réconfortant', 'Frais', 'Épicé', 'À partager']
                  .map((mood) => ChoiceChip(
                      label: Text(mood),
                      selected: mood == _mood,
                      onSelected: (_) {
                        setState(() => _mood = mood);
                        _refresh();
                      }))
                  .toList()),
          const SizedBox(height: AppSpacing.l),
          Text('Budget maximum · ${Formatters.price(_budget)}',
              style: Theme.of(context).textTheme.titleMedium),
          Slider(
              value: _budget.toDouble(),
              min: 2500,
              max: 10000,
              divisions: 15,
              label: Formatters.price(_budget),
              onChanged: (value) => setState(() => _budget = value.round()),
              onChangeEnd: (_) => _refresh()),
          const SizedBox(height: AppSpacing.s),
          Text('Pour toi, je choisirais',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.s),
          if (recommendations.isEmpty)
            const _InfoBanner(
                text:
                    'Aucune recommandation reçue pour ce budget. Ajuste le curseur puis réessaie.'),
          ...recommendations.map((product) => _ProductActionTile(
              product: product,
              actionLabel: 'Ajouter',
              onAction: () => _addProduct(context, product))),
          const SizedBox(height: AppSpacing.s),
          TextButton.icon(
              onPressed: () => context.push(AppRoutes.explore),
              icon: const Icon(Icons.explore_outlined),
              label: const Text('Voir toute la carte')),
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
        (_) => context.read<EngagementController>().loadSubscriptions());
  }

  Future<void> _activate() async {
    if (_selected == null) return;
    try {
      final subscription = await context
          .read<EngagementController>()
          .createSubscription(_selected!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(subscription.status == 'PENDING_PAYMENT'
                ? 'Demande enregistrée. Le paiement récurrent doit encore être configuré.'
                : 'Abonnement ${subscription.plan} créé.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Activation impossible : $error')));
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
                body:
                    'Choisis une formule flexible. Le Core API conserve le statut de ta demande et de ton abonnement.'),
            const SizedBox(height: AppSpacing.m),
            ...engagement.subscriptionPlans.map((plan) => Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s),
                  child: ListTile(
                    onTap: () => setState(() => _selected = plan.code),
                    leading: Icon(
                        _selected == plan.code
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: _selected == plan.code
                            ? AppColors.primary
                            : AppColors.secondaryText),
                    title: Text(plan.name,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${plan.mealsPerWeek} repas / semaine · ${plan.billingPeriod}'),
                    isThreeLine: true,
                    trailing: Text(Formatters.price(plan.price),
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary)),
                  ),
                )),
            ...engagement.subscriptions.map((subscription) => ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text('Abonnement ${subscription.plan}'),
                  subtitle: Text('Statut : ${subscription.status}'),
                  trailing: subscription.status == 'ACTIVE'
                      ? IconButton(
                          tooltip: 'Mettre en pause',
                          onPressed: () => engagement.pauseSubscription(subscription.id),
                          icon: const Icon(Icons.pause_circle_outline))
                      : null,
                )),
            const SizedBox(height: AppSpacing.s),
            ElevatedButton(
                onPressed: _selected == null ? null : _activate,
                child: const Text('Demander cette formule')),
            const SizedBox(height: AppSpacing.m),
            const _InfoBanner(
                text:
                    'Le catalogue et le statut sont gérés par le Core API. Le paiement récurrent n’est pas encore disponible pour cette offre.'),
          ],
        ));
  }
}

class VoiceOrderPage extends StatefulWidget {
  const VoiceOrderPage({super.key});

  @override
  State<VoiceOrderPage> createState() => _VoiceOrderPageState();
}

class _VoiceOrderPageState extends State<VoiceOrderPage> {
  final _textController = TextEditingController();
  Product? _match;
  AssistantInterpretation? _interpretation;
  bool _listening = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _interpret() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    setState(() => _listening = false);
    try {
      final result = await context.read<EngagementController>().interpretOrder(text);
      if (!mounted) return;
      final products = context.read<CatalogController>().products;
      final productId = result.items.firstOrNull?.productId;
      if (mounted) {
        setState(() {
          _interpretation = result;
          _match = productId == null
              ? null
              : products.where((product) => product.id == productId).firstOrNull;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Interprétation impossible : $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => _FeatureScaffold(
        title: 'Commande vocale',
        icon: Icons.mic_none_outlined,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            _IntroCard(
                icon: Icons.record_voice_over_outlined,
                title: 'Dis-moi ce qui te ferait plaisir',
                body:
                    AppEnvironment.useDemoData
                        ? 'Écris une phrase comme « un burger » puis valide pour tester le catalogue local.'
                        : 'Saisis une phrase : le Core API identifie les produits et les options à confirmer.'),
            const SizedBox(height: AppSpacing.l),
            TextField(
                controller: _textController,
                onSubmitted: (_) => _interpret(),
                decoration: const InputDecoration(
                    labelText: 'Ta commande',
                    hintText: 'Ex. un burger et des frites',
                    prefixIcon: Icon(Icons.chat_bubble_outline))),
            const SizedBox(height: AppSpacing.m),
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => setState(() => _listening = !_listening),
                      icon: Icon(_listening
                          ? Icons.stop_circle_outlined
                          : Icons.mic_none_outlined),
                      label: Text(_listening ? 'Arrêter l’écoute' : 'Parler'))),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                  child: ElevatedButton.icon(
                      onPressed: _interpret,
                      icon: const Icon(Icons.search),
                      label: const Text('Interpréter'))),
            ]),
            if (_listening) ...[
              const SizedBox(height: AppSpacing.m),
              const _InfoBanner(
                  text:
                      'La transcription audio n’est pas encore activée. Saisis ta phrase puis lance l’interprétation.')
            ],
            if (_interpretation != null &&
                (_interpretation!.unmatched.isNotEmpty ||
                    _interpretation!.ambiguous.isNotEmpty)) ...[
              const SizedBox(height: AppSpacing.m),
              _InfoBanner(text: [
                if (_interpretation!.unmatched.isNotEmpty)
                  'Non reconnu : ${_interpretation!.unmatched.join(', ')}',
                if (_interpretation!.ambiguous.isNotEmpty)
                  'Choix à confirmer : ${_interpretation!.ambiguous.map((item) => item.candidateNames.join(' / ')).join(', ')}',
              ].join('\n')),
            ],
            if (_match != null) ...[
              const SizedBox(height: AppSpacing.l),
              Text('J’ai trouvé ceci',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s),
              _ProductActionTile(
                  product: _match!,
                  actionLabel: _interpretation?.items.firstOrNull?.requiresConfiguration == true
                      ? 'Configurer'
                      : 'Ajouter au panier',
                  onAction: () => _interpretation?.items.firstOrNull?.requiresConfiguration == true
                      ? context.push('${AppRoutes.builder}/${_match!.id}')
                      : _addProduct(context, _match!)),
            ],
            const SizedBox(height: AppSpacing.l),
            TextButton(
                onPressed: () => context.go(AppRoutes.cart),
                child: const Text('Voir le panier')),
          ],
        ),
      );
}

class PaymentResultPage extends StatelessWidget {
  const PaymentResultPage({super.key, this.orderId, this.success = true});
  final String? orderId;
  final bool success;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                        radius: 38,
                        backgroundColor: success
                            ? AppColors.surfaceSoft
                            : const Color(0xFFFFE6E6),
                        child: Icon(
                            success ? Icons.check_rounded : Icons.close_rounded,
                            size: 42,
                            color: success
                                ? AppColors.success
                                : AppColors.danger)),
                    const SizedBox(height: AppSpacing.l),
                    Text(success ? 'Paiement confirmé' : 'Paiement refusé',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.s),
                    Text(
                        success
                            ? 'Ta commande est bien enregistrée. Tu peux suivre sa préparation depuis l’onglet Commandes.'
                            : 'Aucun montant n’a été débité. Réessaie avec un autre moyen de paiement.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: AppColors.secondaryText)),
                    const SizedBox(height: AppSpacing.l),
                    if (success && orderId != null)
                      ElevatedButton(
                          onPressed: () =>
                              context.go('${AppRoutes.tracking}/$orderId'),
                          child: const Text('Suivre la commande')),
                    const SizedBox(height: AppSpacing.s),
                    OutlinedButton(
                        onPressed: () => context.go(AppRoutes.home),
                        child: const Text('Retour à l’accueil')),
                  ]),
            ),
          ),
        ),
      );
}

class _FeatureScaffold extends StatelessWidget {
  const _FeatureScaffold(
      {required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
            title: Text(title), leading: const AppBackButton(fallback: AppRoutes.account), actions: [Padding(padding: const EdgeInsets.only(right: 16), child: Icon(icon, color: AppColors.primary))]),
        body: SafeArea(child: child),
      );
}

class _IntroCard extends StatelessWidget {
  const _IntroCard(
      {required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => AppCard(
        color: AppColors.surfaceSoft,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: AppColors.primary, size: 28),
          const SizedBox(width: AppSpacing.m),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(body,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.secondaryText))
              ])),
        ]),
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
          border:
              const Border.fromBorderSide(BorderSide(color: AppColors.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.info_outline, color: AppColors.primary, size: 20),
        const SizedBox(width: AppSpacing.s),
        Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall))
      ]));
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => AppCard(
          child: Row(children: [
        const Icon(Icons.qr_code_2_rounded, color: AppColors.primary, size: 34),
        const SizedBox(width: AppSpacing.m),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Code d’invitation',
              style: Theme.of(context).textTheme.labelMedium),
          Text(code,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(letterSpacing: 1.2))
        ])),
        IconButton(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Code d’invitation copié.'))),
            icon: const Icon(Icons.copy_outlined))
      ]));
}

class _ProductActionTile extends StatelessWidget {
  const _ProductActionTile(
      {required this.product,
      required this.actionLabel,
      required this.onAction});
  final Product product;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.s),
      child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: AppSpacing.m, vertical: 4),
          title: Text(product.name,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
              '${Formatters.price(product.basePrice)} · ${product.prepMinutes} min'),
          trailing: TextButton(onPressed: onAction, child: Text(actionLabel))));
}

class _PlanEditor extends StatefulWidget {
  const _PlanEditor({required this.onSave});
  final ValueChanged<_MealPlan> onSave;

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
              decoration: const InputDecoration(labelText: 'Nom')),
          const SizedBox(height: AppSpacing.s),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _day,
                  items: _days
                      .map((day) =>
                          DropdownMenuItem(value: day, child: Text(day)))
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
                      .map((time) =>
                          DropdownMenuItem(value: time, child: Text(time)))
                      .toList(),
                  onChanged: (value) => setState(() => _time = value ?? _time),
                  decoration: const InputDecoration(labelText: 'Heure'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          ElevatedButton(
            onPressed: () {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              widget.onSave(_MealPlan(name, _days.indexOf(_day) + 1, _time));
              Navigator.pop(context);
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

void _addProduct(BuildContext context, Product product) {
  if (product.configurable) {
    context.push('${AppRoutes.builder}/${product.id}');
    return;
  }
  context.read<CartController>().addItem(CartItem.fromBuilder(
      id: 'quick-${product.id}-${DateTime.now().microsecondsSinceEpoch}',
      product: product,
      variant: null,
      modifiers: const [],
      quantity: 1));
  ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${product.name} ajouté au panier.')));
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
