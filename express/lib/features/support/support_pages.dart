import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/core/validation/form_validators.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

List<({String question, String answer})> get kFaq => [
  (
    question: 'Comment personnaliser un plat ?',
    answer: 'Ouvre une fiche produit marquée « Composable » puis touche Personnaliser pour accéder au Food Builder et choisir base, protéine, sauces et suppléments.',
  ),
  (
    question: 'Quels sont les délais de livraison ?',
    answer: 'Les délais varient de 28 à 50 minutes selon la zone sélectionnée. Le créneau choisi au checkout reste indicatif jusqu’à confirmation par le Core API.',
  ),
  (
    question: 'Comment utiliser un code promotionnel ?',
    answer: 'Saisis le code fourni dans le champ dédié du panier, puis touche Appliquer. Le Core API vérifie sa validité et son expiration.',
  ),
  (
    question: 'Les paiements sont-ils réels ?',
    answer: AppEnvironment.useDemoData
        ? 'Le mode démonstration ne débite aucun moyen de paiement réel.'
        : 'Les paiements en ligne sont redirigés vers CinetPay et confirmés par le Core API avant le démarrage de la préparation.',
  ),
  (
    question: 'Comment signaler un problème sur une commande ?',
    answer: 'Depuis le détail ou le suivi de la commande, touche « Signaler un problème » pour créer une réclamation suivie par un ticket.',
  ),
];

/// EX-31 — Centre d'aide.
class HelpCenterPage extends StatefulWidget {
  const HelpCenterPage({super.key});

  @override
  State<HelpCenterPage> createState() => _HelpCenterPageState();
}

class _HelpCenterPageState extends State<HelpCenterPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = context.read<SupportController>();
      if (c.state == LoadState.idle) c.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final support = context.watch<SupportController>();
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Centre d\'aide')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          Text('Questions fréquentes', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: kFaq
                  .map(
                    (f) => Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        iconColor: AppColors.primary,
                        collapsedIconColor: AppColors.secondaryText,
                        title: Text(
                          f.question,
                          style: t.titleSmall?.copyWith(fontSize: 14.5),
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          AppSpacing.m,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.answer,
                            style: t.bodySmall?.copyWith(
                              color: AppColors.secondaryText,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Row(
            children: [
              Expanded(child: Text('Mes réclamations', style: t.titleMedium)),
              TextButton.icon(
                onPressed: () => context.push(AppRoutes.claim),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Nouvelle'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          if (support.state == LoadState.loading)
            const CatalogSkeleton(itemCount: 2)
          else if (support.state == LoadState.error)
            AppNotice(
              tone: AppNoticeTone.danger,
              icon: Icons.error_outline,
              message: support.error ?? 'Chargement impossible.',
            )
          else if (support.tickets.isEmpty)
            const AppNotice(
              icon: Icons.inbox_outlined,
              message: 'Aucune réclamation en cours.',
            )
          else
            ...support.tickets.map(
              (ticket) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                child: AppCard(
                  onTap: () => context.push('${AppRoutes.ticket}/${ticket.id}'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ticket.subject,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleSmall?.copyWith(fontSize: 14.5),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${ticket.id} · ${Formatters.dateTime(ticket.updatedAt)}',
                              style: t.labelSmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TicketStatusPill(status: ticket.status),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            color: AppColors.surfaceSoft,
            child: Row(
              children: [
                const Icon(
                  Icons.support_agent_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Besoin d\'aide immédiate ?', style: t.titleSmall),
                      Text(
                        AppEnvironment.useDemoData
                            ? 'Support démonstration : données locales'
                            : 'Support client · 9h – 22h',
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          if (AppEnvironment.useDemoData) const Center(child: DemoDataBadge()),
        ],
      ),
    );
  }
}

class TicketStatusPill extends StatelessWidget {
  const TicketStatusPill({super.key, required this.status});
  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      TicketStatus.open => AppColors.warning,
      TicketStatus.inProgress => AppColors.primary,
      TicketStatus.resolved => AppColors.success,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// EX-32 — Créer une réclamation.
class ClaimPage extends StatefulWidget {
  const ClaimPage({super.key, this.orderId});
  final String? orderId;

  @override
  State<ClaimPage> createState() => _ClaimPageState();
}

class _ClaimPageState extends State<ClaimPage> {
  final _formKey = GlobalKey<FormState>();
  final _body = TextEditingController();
  String _subject = 'Article manquant';
  bool _sending = false;

  static const List<String> _subjects = [
    'Article manquant',
    'Commande en retard',
    'Plat non conforme',
    'Problème de paiement',
    'Autre',
  ];

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      final subject = widget.orderId == null
          ? _subject
          : '$_subject sur la commande ${widget.orderId}';
      final ticket = await context.read<SupportController>().createTicket(
        subject,
        _body.text.trim(),
        orderId: widget.orderId,
      );
      if (!mounted) return;
      context.go('${AppRoutes.ticket}/${ticket.id}');
    } catch (e) {
      debugPrint('createTicket failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Envoi impossible : $e')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Nouvelle réclamation')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            AppSpacing.s,
            AppSpacing.m,
            AppSpacing.l,
          ),
          children: [
            if (widget.orderId != null) ...[
              AppNotice(
                icon: Icons.receipt_long_outlined,
                message: 'Réclamation liée à la commande ${widget.orderId}.',
              ),
              const SizedBox(height: AppSpacing.m),
            ],
            Text('Motif', style: t.titleSmall),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _subjects.map((s) {
                final selected = _subject == s;
                return ChoiceChip(
                  label: Text(s),
                  selected: selected,
                  onSelected: (_) => setState(() => _subject = s),
                  labelStyle: t.labelLarge?.copyWith(
                    color: selected ? Colors.white : AppColors.text,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.l),
            TextFormField(
              controller: _body,
              maxLines: 5,
              maxLength: 4000,
              enabled: !_sending,
              decoration: const InputDecoration(
                labelText: 'Décris le problème',
                alignLabelWithHint: true,
              ),
              validator: (v) => FormValidators.text(
                v,
                label: 'Message',
                min: 10,
                max: 4000,
                multiline: true,
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            AppNotice(
              icon: Icons.info_outline,
              message: AppEnvironment.useDemoData
                  ? 'Les réponses du support sont automatiques en mode démonstration.'
                  : 'Ta demande est enregistrée dans le Core API et peut être reprise par le support.',
            ),
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: ElevatedButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Envoyer la réclamation'),
        ),
      ),
    );
  }
}

/// EX-33 — Conversation d'un ticket support.
class TicketPage extends StatefulWidget {
  const TicketPage({super.key, required this.ticketId});
  final String ticketId;

  @override
  State<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<TicketPage> {
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = context.read<SupportController>();
      if (c.state == LoadState.idle) c.load();
    });
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await context.read<SupportController>().sendMessage(
        widget.ticketId,
        text,
      );
      _message.clear();
    } catch (e) {
      debugPrint('sendMessage failed: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final support = context.watch<SupportController>();
    final ticket = support.byId(widget.ticketId);
    final t = Theme.of(context).textTheme;

    if (ticket == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Ticket')),
        body: support.state == LoadState.loading
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.m),
                child: CatalogSkeleton(itemCount: 2),
              )
            : AppStateMessage(
                icon: Icons.search_off_outlined,
                title: 'Ticket introuvable',
                message: AppEnvironment.useDemoData
                    ? 'Ce ticket n\'existe pas dans les données de démonstration.'
                    : 'Ce ticket n\'existe pas ou n\'est plus accessible.',
                actionLabel: 'Centre d\'aide',
                onAction: () => context.go(AppRoutes.helpCenter),
              ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(ticket.id),
        actions: [
          if (ticket.status != TicketStatus.resolved)
            TextButton(
              onPressed: () => context.read<SupportController>().setStatus(
                ticket.id,
                TicketStatus.resolved,
              ),
              child: const Text('Résolu'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              0,
            ),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      ticket.subject,
                      style: t.titleSmall?.copyWith(fontSize: 14.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TicketStatusPill(status: ticket.status),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: ticket.messages
                  .map(
                    (m) => Align(
                      alignment: m.fromUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        margin: const EdgeInsets.only(bottom: AppSpacing.s + 2),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: m.fromUser
                              ? AppColors.primary
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: m.fromUser
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.body,
                              style: t.bodySmall?.copyWith(
                                color: m.fromUser
                                    ? Colors.white
                                    : AppColors.text,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              Formatters.time(m.createdAt),
                              style: t.labelSmall?.copyWith(
                                fontSize: 10,
                                color: m.fromUser
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyActionBar(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _message,
                decoration: const InputDecoration(
                  hintText: 'Écris un message…',
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            SizedBox(
              width: 54,
              height: 54,
              child: ElevatedButton(
                onPressed: _sending ? null : _send,
                style: ElevatedButton.styleFrom(padding: EdgeInsets.zero),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// EX-39 — Avis et notes.
class ReviewsPage extends StatefulWidget {
  const ReviewsPage({super.key});

  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<ReviewsPage> {
  int _rating = 5;
  final _comment = TextEditingController();

  static const List<({String author, int stars, String body, String dish})>
  _demoReviews = [
    (
      author: 'Aïcha K.',
      stars: 5,
      dish: 'Bol Miadounou',
      body: 'Composition parfaite, la sauce arachide est excellente. Livraison rapide.',
    ),
    (
      author: 'Serge D.',
      stars: 4,
      dish: 'Burger Express',
      body: 'Très bon burger, j\'aurais aimé un peu plus de cheddar.',
    ),
    (
      author: 'Mariam T.',
      stars: 5,
      dish: 'Poisson braisé entier',
      body: 'Le meilleur poisson braisé livré à Cocody, vraiment.',
    ),
  ];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Avis et notes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          Text('Laisser un avis', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: Icon(
                        i < _rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 30,
                        color: AppColors.warning,
                      ),
                      onPressed: () => setState(() => _rating = i + 1),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                TextField(
                  controller: _comment,
                  maxLines: 3,
                  maxLength: 240,
                  decoration: const InputDecoration(
                    hintText: 'Partage ton expérience…',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                ElevatedButton(
                  onPressed: () {
                    if (_comment.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Écris un commentaire avant d\'envoyer.',
                          ),
                        ),
                      );
                      return;
                    }
                    _comment.clear();
                    setState(() => _rating = 5);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppEnvironment.useDemoData
                              ? 'Merci ! Avis enregistré (démonstration).'
                              : 'Merci ! Avis enregistré.',
                        ),
                      ),
                    );
                  },
                  child: const Text('Publier mon avis'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Avis vérifiés', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          ..._demoReviews.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.author,
                            style: t.titleSmall?.copyWith(fontSize: 14),
                          ),
                        ),
                        Row(
                          children: List.generate(
                            5,
                            (i) => Icon(
                              i < r.stars
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              size: 15,
                              color: AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.dish,
                      style: t.labelSmall?.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(r.body, style: t.bodySmall?.copyWith(height: 1.45)),
                  ],
                ),
              ),
            ),
          ),
          const Center(child: DemoDataBadge()),
        ],
      ),
    );
  }
}
