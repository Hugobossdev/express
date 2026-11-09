import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/features/account/privacy_tools.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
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
                      style: t.titleSmall?.copyWith(fontSize: 14.5),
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
                  if (AppEnvironment.useDemoData ||
                      session.smsChannelAvailable) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      value: session.notifSms,
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        'SMS',
                        style: t.titleSmall?.copyWith(fontSize: 14.5),
                      ),
                      onChanged: (v) => context
                          .read<SessionController>()
                          .setNotificationPrefs(sms: v),
                    ),
                  ],
                  if (AppEnvironment.useDemoData) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      value: session.notifEmail,
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        'E-mail',
                        style: t.titleSmall?.copyWith(fontSize: 14.5),
                      ),
                      onChanged: (v) => context
                          .read<SessionController>()
                          .setNotificationPrefs(email: v),
                    ),
                  ] else if (session.emailChannelAvailable) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const ValueKey('email-notifications-toggle'),
                      value: session.notificationPreferences['email'] ?? true,
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        'E-mail',
                        style: t.titleSmall?.copyWith(fontSize: 14.5),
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
                            color: AppColors.primary,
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
          if (AppEnvironment.useDemoData) const Center(child: DemoDataBadge()),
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
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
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
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              value: session.shareUsageData,
              activeThumbColor: AppColors.primary,
              title: Text(
                'Partager mes données d\'usage',
                style: t.titleSmall?.copyWith(fontSize: 14.5),
              ),
              subtitle: Text(
                'Aide à améliorer les recommandations.',
                style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
              ),
              onChanged: (v) =>
                  context.read<SessionController>().setShareUsageData(v),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppNotice(
            icon: Icons.shield_outlined,
            title: AppEnvironment.useDemoData ? 'Démonstration' : 'Tes données',
            message: AppEnvironment.useDemoData
                ? 'Les données de ce parcours sont simulées.'
                : 'Ton profil, tes adresses et tes commandes sont transmis au Core API pour assurer le service. La préférence de partage ci-dessus est locale à cette session.',
          ),
          const SizedBox(height: AppSpacing.m),
          const PrivacyTools(),
          const SizedBox(height: AppSpacing.l),
          if (AppEnvironment.useDemoData) const Center(child: DemoDataBadge()),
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
          const SizedBox(height: AppSpacing.m),
          const Center(child: DemoDataBadge()),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppEnvironment.useDemoData
                ? 'Profil mis à jour (démonstration).'
                : 'Nom du profil mis à jour.',
          ),
        ),
      );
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
              readOnly: !AppEnvironment.useDemoData,
              decoration: const InputDecoration(labelText: 'Téléphone'),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty && !AppEnvironment.useDemoData) return null;
                return digits.length < 8 ? 'Numéro invalide' : null;
              },
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              readOnly: !AppEnvironment.useDemoData,
              decoration: InputDecoration(
                labelText: 'E-mail (optionnel)',
                helperText: AppEnvironment.useDemoData
                    ? null
                    : 'Utilise le même identifiant à chaque connexion.',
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
          AppSpacing.l,
        ),
        children: [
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
                  'Catalogue backend connecté · autres modules en intégration',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Center(
            child: DemoDataBadge(
              label: AppEnvironment.useDemoData
                  ? 'Mode démonstration'
                  : 'Catalogue API actif',
            ),
          ),
        ],
      ),
    );
  }
}
