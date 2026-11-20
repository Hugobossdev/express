import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/features/account/privacy_tools.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/notifications/notification_models.dart';
import 'package:miadounou/core/notifications/notification_router.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import '../../core/state/recent_searches.dart';

/// EX-37 — Notifications.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<EngagementController>().loadNotifications();
        context.read<SessionController>().loadNotificationPreferences();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final engagement = context.watch<EngagementController>();
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Notifications'),
        actions: [
          if (engagement.unreadNotificationCount > 0)
            TextButton(
              onPressed: engagement.markAllNotificationsRead,
              child: const Text('Tout lire'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          Text('Préférences', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    value: session.notifPush,
                    activeThumbColor: AppColors.primary,
                    title: Text(
                      'Notifications push',
                      style: t.titleSmall?.copyWith(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Suivi de commande et offres',
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                    onChanged: session.pushBusy
                        ? null
                        : (v) => _togglePush(context, v),
                  ),
                  // Only channels the backend really operates are shown.
                  if (session.smsChannelAvailable) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      value: session.notifSms,
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        'SMS',
                        style: t.titleSmall?.copyWith(fontSize: 14),
                      ),
                      onChanged: (v) => context
                          .read<SessionController>()
                          .setNotificationPrefs(sms: v),
                    ),
                  ],
                  if (session.emailChannelAvailable) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const ValueKey('email-notifications-toggle'),
                      value: session.notificationPreferences['email'] ?? true,
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        'E-mail',
                        style: t.titleSmall?.copyWith(fontSize: 14),
                      ),
                      subtitle: Text(
                        'Confirmation, livraison, annulation et remboursement',
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      onChanged:
                          session.preferencesLoading ||
                              !session.preferencesReady
                          ? null
                          : (v) =>
                                session.saveNotificationPreference('email', v),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          if (session.isAuthenticated) ...[
            Text('Préférences du compte', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            AppCard(
              padding: EdgeInsets.zero,
              child: Material(
                type: MaterialType.transparency,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Offres et promotions'),
                      subtitle: const Text(
                        'J’accepte de recevoir les offres Miadounou dans l’application et par notification push. Je peux retirer mon accord ici à tout moment.',
                      ),
                      value:
                          session.notificationPreferences['promotions'] ??
                          false,
                      onChanged:
                          session.preferencesLoading ||
                              !session.preferencesReady
                          ? null
                          : (value) => session.saveNotificationPreference(
                              'promotions',
                              value,
                            ),
                    ),
                    SwitchListTile(
                      title: const Text('Actualités fidélité'),
                      value: session.notificationPreferences['loyalty'] ?? true,
                      onChanged:
                          session.preferencesLoading ||
                              !session.preferencesReady
                          ? null
                          : (value) => session.saveNotificationPreference(
                              'loyalty',
                              value,
                            ),
                    ),
                    if (session.preferencesLoading)
                      const LinearProgressIndicator(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            const Text(
              'Ces choix sont enregistrés sur ton compte. Les notifications nécessaires aux commandes et paiements restent actives.',
            ),
            if (session.preferencesError != null)
              ElevatedButtonTheme(
                data: ElevatedButtonThemeData(
                  style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                    foregroundColor: const WidgetStatePropertyAll(
                      AppColors.text,
                    ),
                  ),
                ),
                child: AppStateMessage(
                  icon: Icons.sync_problem,
                  title: 'Préférences indisponibles',
                  message: session.preferencesError!,
                  actionLabel: 'Réessayer',
                  onAction: session.loadNotificationPreferences,
                ),
              ),
            const SizedBox(height: AppSpacing.l),
          ],
          Text('Récentes', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          if (engagement.notificationsState == LoadState.loading)
            const Center(child: CircularProgressIndicator())
          else if (engagement.notificationsError != null)
            AppStateMessage(
              icon: Icons.notifications_off_outlined,
              title: 'Notifications indisponibles',
              message: engagement.notificationsError!,
              actionLabel: 'Réessayer',
              onAction: engagement.loadNotifications,
            )
          else if (engagement.notifications.isEmpty)
            const AppStateMessage(
              icon: Icons.notifications_none_outlined,
              title: 'Aucune notification',
              message: 'Les événements importants apparaîtront ici.',
            )
          else
            ...engagement.notifications.map(
              (n) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                child: InkWell(
                  onTap: () async {
                    if (!n.isRead) await engagement.markNotificationRead(n.id);
                    if (!context.mounted) return;
                    NotificationRouter(AppRouter.router).open(
                      ParsedNotification(
                        title: n.title,
                        body: n.body,
                        event: n.type,
                        action: '${n.data['action'] ?? 'OPEN_ORDER'}',
                        data: n.data.map(
                          (key, value) => MapEntry(key, '$value'),
                        ),
                        orderId: _uuid(n.data['orderId']),
                        notificationId: n.id,
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: AppCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Icon(
                            _iconFor(n.type),
                            size: 19,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n.title,
                                style: t.titleSmall?.copyWith(
                                  fontSize: 14,
                                  fontWeight: n.isRead
                                      ? FontWeight.w600
                                      : FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                n.body,
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                Formatters.dateTime(n.createdAt),
                                style: t.labelSmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _togglePush(BuildContext context, bool enabled) async {
    final session = context.read<SessionController>();
    final messenger = ScaffoldMessenger.of(context);
    if (!enabled) {
      await session.disablePushNotifications();
    } else {
      await session.enablePushNotifications();
    }
    if (!mounted || session.pushError == null) return;
    messenger.showSnackBar(SnackBar(content: Text(session.pushError!)));
  }

  IconData _iconFor(String type) => switch (type) {
    'SUPPORT_REPLY' => Icons.support_agent_outlined,
    'ORDER_UPDATED' => Icons.delivery_dining_outlined,
    _ => Icons.notifications_none_outlined,
  };

  String? _uuid(dynamic value) {
    final text = '$value';
    return RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
        ).hasMatch(text)
        ? text
        : null;
  }
}

/// EX-38 — Confidentialité et sécurité.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Confidentialité'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          AppNotice(
            icon: Icons.shield_outlined,
            title: 'Tes données',
            message: 'Ton profil, tes adresses et tes commandes sont transmis à Miadounou pour assurer le service. Le réglage de partage ci-dessus ne s’applique qu’à cet appareil, pour cette session.',
          ),
          const SizedBox(height: AppSpacing.m),
          const PrivacyTools(),
          const SizedBox(height: AppSpacing.l),
        ],
      ),
    );
  }
}

/// EX-36 — Préférences alimentaires.
class DietPreferencesPage extends StatelessWidget {
  const DietPreferencesPage({super.key});

  static const List<String> _diets = [
    'Végétarien',
    'Végétalien',
    'Sans gluten',
    'Sans lactose',
    'Halal',
    'Faible en sel',
  ];
  static const List<String> _allergens = [
    'Arachides',
    'Gluten',
    'Lait',
    'Œuf',
    'Poisson',
    'Soja',
    'Moutarde',
  ];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Préférences alimentaires'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          Text('Régimes', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _diets.map((d) {
              final selected = session.dietPreferences.contains(d);
              return FilterChip(
                label: Text(d),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) =>
                    context.read<SessionController>().toggleDietPreference(d),
                labelStyle: t.labelLarge?.copyWith(
                  color: selected ? Colors.white : AppColors.text,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Allergènes à éviter', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _allergens.map((a) {
              final key = 'allergie:$a';
              final selected = session.dietPreferences.contains(key);
              return FilterChip(
                label: Text(a),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) =>
                    context.read<SessionController>().toggleDietPreference(key),
                labelStyle: t.labelLarge?.copyWith(
                  color: selected ? Colors.white : AppColors.text,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.l),
          const AppNotice(
            tone: AppNoticeTone.warning,
            icon: Icons.warning_amber_rounded,
            message: 'Ces préférences restent sur cet appareil pour cette session. Elles ne filtrent pas le catalogue et ne sont pas transmises à la cuisine. La cuisine est partagée : la présence de traces ne peut pas être exclue.',
          ),
        ],
      ),
    );
  }
}

/// Profil utilisateur éditable.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<SessionController>().user;
    _name = TextEditingController(text: user?.fullName ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    _email = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<SessionController>().updateProfile(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Nom du profil mis à jour.')));
      context.canPop() ? context.pop() : context.go(AppRoutes.account);
    } catch (e) {
      debugPrint('Profile update failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le profil n’a pas été enregistré. Réessaie.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (!session.isAuthenticated) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.account),
          title: const Text('Profil'),
        ),
        body: AppStateMessage(
          icon: Icons.person_outline,
          title: 'Connexion requise',
          message: 'Connecte-toi pour consulter et modifier ton profil.',
          actionLabel: 'Se connecter',
          onAction: () => context.push(AppRoutes.login),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Mon profil'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nom complet'),
              validator: (v) =>
                  (v == null || v.trim().length < 2) ? 'Nom trop court' : null,
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              readOnly: true,
              decoration: const InputDecoration(labelText: 'Téléphone'),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty) return null;
                return digits.length < 8 ? 'Numéro invalide' : null;
              },
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'E-mail (optionnel)',
                helperText: 'Utilise le même identifiant à chaque connexion.',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
                    ? null
                    : 'E-mail invalide';
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Enregistrer'),
        ),
      ),
    );
  }
}

/// Paramètres de l'application, incluant les bascules de simulation.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  /// What the customer can rely on. Each line is enforced by the Core API
  /// (AGENTS.md §4); none is a marketing promise.
  static const _commitments = <(IconData, String, String)>[
    (
      Icons.verified_outlined,
      'Prix confirmés par Miadounou',
      'Le total affiché est recalculé par Miadounou avant le paiement : '
          'tu paies le montant confirmé.',
    ),
    (
      Icons.lock_clock_outlined,
      'Paiement confirmé avant préparation',
      'Une commande payée en ligne n’est préparée qu’après la confirmation '
          'du paiement par l’opérateur.',
    ),
    (
      Icons.warning_amber_rounded,
      'Allergènes',
      'Les allergènes indiqués sont ceux vérifiés par la cuisine. La cuisine '
          'est partagée : la présence de traces ne peut pas être exclue.',
    ),
    (
      Icons.location_on_outlined,
      'Position du livreur',
      'Visible seulement pendant ta livraison, et seulement si le livreur '
          'a accepté de partager sa position.',
    ),
    (
      Icons.pin_outlined,
      'Code de remise',
      'Ta commande n’est déclarée livrée qu’avec le code que tu donnes au '
          'livreur, une fois la commande en main.',
    ),
  ];

  Future<void> _clearSearchHistory() async {
    await RecentSearches.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Historique de recherche effacé.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Paramètres'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.xl,
        ),
        children: [
          Text('Préférences', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppMenuTile(
            icon: Icons.notifications_active_outlined,
            title: 'Notifications',
            onTap: () => context.push(AppRoutes.notifications),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Données sur cet appareil', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppMenuTile(
            icon: Icons.history,
            title: 'Effacer l’historique de recherche',
            subtitle: 'Il est aussi effacé à la déconnexion',
            onTap: _clearSearchHistory,
          ),
          AppMenuTile(
            icon: Icons.lock_outline,
            title: 'Confidentialité et données',
            onTap: () => context.push(AppRoutes.privacy),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Nos engagements', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                for (final (i, c) in _commitments.indexed) ...[
                  if (i > 0) const Divider(indent: 56),
                  ListTile(
                    leading: Icon(c.$1, color: AppColors.action),
                    title: Text(c.$2, style: t.titleSmall),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        c.$3,
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('À propos', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MIADOUNOU EXPRESS', style: t.titleSmall),
                const SizedBox(height: 2),
                Text(
                  'Plats cuisinés et gâteaux sur mesure, livrés. Certaines fonctions sont encore en préparation.',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          AppMenuTile(
            icon: Icons.support_agent_outlined,
            title: 'Centre d’aide',
            onTap: () => context.push(AppRoutes.helpCenter),
          ),
          AppMenuTile(
            icon: Icons.description_outlined,
            title: 'Licences des logiciels utilisés',
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Miadounou Express',
            ),
          ),
        ],
      ),
    );
  }
}
