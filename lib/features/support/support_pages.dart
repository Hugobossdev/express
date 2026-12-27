import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/core/validation/form_validators.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import '../../core/validation/user_error_message.dart';

List<({String question, String answer})> get kFaq => [
  (
    question: 'Comment personnaliser un plat ?',
    answer: 'Ouvre une fiche produit marquée « Composable » puis touche Personnaliser pour composer ton plat : base, protéine, sauces et suppléments.',
  ),
  (
    question: 'Quels sont les délais de livraison ?',
    answer: 'Le délai dépend du plat, de la zone et du créneau choisis. Il est confirmé au calcul du devis, puis le suivi de commande montre l’avancement réel.',
  ),
  (
    question: 'Comment utiliser un code promotionnel ?',
    answer: 'Saisis le code fourni dans le champ dédié du panier, puis touche Appliquer. Nous vérifions sa validité et sa date d’expiration.',
  ),
  (
    question: 'Les paiements sont-ils réels ?',
    answer: 'Le mode est indiqué avant le paiement. Un paiement simulé ne débite rien. En mode réel, tu paies sur la page sécurisée du service de paiement, et la commande est validée dès qu’il confirme.',
  ),
  (
    question: 'Comment signaler un problème sur une commande ?',
    answer: 'Depuis le détail ou le suivi de la commande, touche « Signaler un problème » pour ouvrir une réclamation. L’équipe te répond dans le ticket.',
  ),
];

/// EX-31 — Centre d'aide.
class HelpCenterPage extends StatefulWidget {
  const HelpCenterPage({super.key, this.launch});

  /// Opens a contact link; tests replace it.
  final Future<bool> Function(Uri)? launch;

  @override
  State<HelpCenterPage> createState() => _HelpCenterPageState();
}

class _HelpCenterPageState extends State<HelpCenterPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = context.read<SupportController>();
      // Public contact details: loaded for signed-out customers too.
      if (c.contact == null) c.loadContact();
      if (!context.read<SessionController>().isAuthenticated) return;
      if (c.state == LoadState.idle) c.load();
    });
  }

  Future<void> _open(Uri uri) async {
    final launch =
        widget.launch ??
        (Uri u) => launchUrl(u, mode: LaunchMode.externalApplication);
    var opened = false;
    try {
      opened = await launch(uri);
    } catch (e) {
      debugPrint('HelpCenterPage._open failed: $e');
    }
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impossible d’ouvrir l’application.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final support = context.watch<SupportController>();
    final authenticated = context.watch<SessionController>().isAuthenticated;
    final t = Theme.of(context).textTheme;
    final phone = support.contact?.phone;
    final email = support.contact?.email;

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
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: kFaq
                    .map(
                      (f) => Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          iconColor: AppColors.primaryDeep,
                          collapsedIconColor: AppColors.secondaryText,
                          title: Text(
                            f.question,
                            style: t.titleSmall?.copyWith(fontSize: 14),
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
          ),
          const SizedBox(height: AppSpacing.l),
          Row(
            children: [
              Expanded(child: Text('Mes réclamations', style: t.titleMedium)),
              TextButton.icon(
                onPressed: () => context.push(AppRoutes.claim),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nouvelle'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          if (!authenticated)
            TextButton.icon(
              onPressed: () {
                context.read<SessionController>().returnLocation =
                    AppRoutes.helpCenter;
                context.push(AppRoutes.login);
              },
              icon: const Icon(Icons.login),
              label: const Text('Se connecter pour voir mes réclamations'),
            )
          else if (support.state == LoadState.loading)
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
                              style: t.titleSmall?.copyWith(fontSize: 14),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ticket n° ${Formatters.shortId(ticket.id)} · ${Formatters.dateTime(ticket.updatedAt)}',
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
                const Icon(Icons.support_agent_outlined, color: AppColors.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Besoin d\'aide immédiate ?', style: t.titleSmall),
                      Text(
                        'Support client · 9 h à 22 h',
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      if (phone != null || email != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (phone != null) ...[
                              OutlinedButton(
                                key: const Key('help-call'),
                                onPressed: () =>
                                    _open(Uri(scheme: 'tel', path: phone)),
                                child: const Text('Appeler'),
                              ),
                              OutlinedButton(
                                key: const Key('help-whatsapp'),
                                onPressed: () => _open(
                                  Uri.https(
                                    'wa.me',
                                    '/${phone.replaceAll(RegExp(r'\D'), '')}',
                                  ),
                                ),
                                child: const Text('WhatsApp'),
                              ),
                            ],
                            if (email != null)
                              OutlinedButton(
                                key: const Key('help-email'),
                                onPressed: () =>
                                    _open(Uri(scheme: 'mailto', path: email)),
                                child: const Text('E-mail'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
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
      TicketStatus.inProgress => AppColors.action,
      TicketStatus.resolved => AppColors.success,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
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
          : '$_subject sur la commande n° ${Formatters.shortId(widget.orderId!)}';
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Envoi impossible : ${userErrorMessage(e)}')),
      );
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
                message:
                    'Réclamation liée à la commande n° ${Formatters.shortId(widget.orderId!)}.',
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
              message: 'Après l’envoi, l’équipe support suit ta demande (9 h à 22 h).',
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
      if (!mounted || (!context.read<SessionController>().isAuthenticated)) {
        return;
      }
      final c = context.read<SupportController>();
      () async {
        if (c.state == LoadState.idle) await c.load();
        if (!mounted || c.byId(widget.ticketId) == null) return;
        try {
          await c.loadTicket(widget.ticketId);
        } catch (e) {
          debugPrint('loadTicket failed: $e');
        }
      }();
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
                message: 'Ce ticket n\'existe pas ou n\'est plus accessible.',
                actionLabel: 'Centre d\'aide',
                onAction: () => context.go(AppRoutes.helpCenter),
              ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Ticket n° ${Formatters.shortId(ticket.id)}'),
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
                      style: t.titleSmall?.copyWith(fontSize: 14),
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
                        margin: const EdgeInsets.only(bottom: AppSpacing.s),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: m.fromUser
                              ? AppColors.action
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: m.fromUser
                                ? AppColors.action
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
                                fontSize: 12,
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
                          semanticsLabel: 'Envoi en cours',
                        ),
                      )
                    : const Icon(
                        Icons.send,
                        size: 20,
                        semanticLabel: 'Envoyer le message',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
