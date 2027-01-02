import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/features/account/privacy_tools.dart';
import 'package:miadounou/features/account/user_avatar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/notifications/notification_models.dart';
import 'package:miadounou/core/notifications/notification_router.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import '../../core/state/recent_searches.dart';
import '../../core/validation/form_validators.dart';
import '../../core/validation/user_error_message.dart';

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
                  SwitchListTile.adaptive(
                    // iOS switches take the brand tint, not system green.
                    activeTrackColor: AppColors.primaryDeep,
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
                  if (session.emailChannelAvailable) ...[
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      activeTrackColor: AppColors.primaryDeep,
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
                    SwitchListTile.adaptive(
                      activeTrackColor: AppColors.primaryDeep,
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
                    SwitchListTile.adaptive(
                      activeTrackColor: AppColors.primaryDeep,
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
                    if (context.watch<MealWeekController?>()?.enabled == true)
                      SwitchListTile.adaptive(
                        activeTrackColor: AppColors.primaryDeep,
                        title: const Text('Planning de repas'),
                        subtitle: const Text(
                          'Un rappel la veille, s’il reste des repas à confirmer.',
                        ),
                        value:
                            session.notificationPreferences['mealPlanning'] ??
                            true,
                        onChanged:
                            session.preferencesLoading ||
                                !session.preferencesReady
                            ? null
                            : (value) => session.saveNotificationPreference(
                                'mealPlanning',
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
                            size: 18,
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
                                      : FontWeight.w600,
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
            message: 'Ton profil, tes adresses et tes commandes sont transmis à Miadounou pour assurer le service.',
          ),
          const SizedBox(height: AppSpacing.m),
          if (context.watch<SessionController>().isAuthenticated) ...[
            AppMenuTile(
              icon: Icons.devices_outlined,
              title: 'Appareils connectés',
              subtitle: 'Voir et déconnecter tes appareils',
              onTap: () => context.push(AppRoutes.sessions),
            ),
            const SizedBox(height: AppSpacing.m),
          ],
          const PrivacyTools(),
          const SizedBox(height: AppSpacing.l),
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
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: context.read<SessionController>().user?.fullName ?? '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.account);

  bool _photoBusy = false;

  /// Picks a photo and saves it as the profile picture ([remove]: deletes it).
  Future<void> _changePhoto({bool remove = false}) async {
    if (_photoBusy) return;
    final session = context.read<SessionController>();
    final messenger = ScaffoldMessenger.of(context);
    List<int>? bytes;
    if (!remove) {
      try {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          imageQuality: 85,
        );
        if (file == null || !mounted) return;
        bytes = await file.readAsBytes();
      } catch (_) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Impossible d’ouvrir tes photos.')),
        );
        return;
      }
    }
    setState(() => _photoBusy = true);
    try {
      await session.setAvatar(bytes);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            remove ? 'Photo retirée.' : 'Photo de profil mise à jour.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'La photo n’a pas été enregistrée. ${userErrorMessage(e)}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final session = context.read<SessionController>();
    final name = _name.text.trim();
    if (name == session.user?.fullName.trim()) return _leave();
    setState(() => _saving = true);
    try {
      await session.updateProfile(fullName: name);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nom du profil mis à jour.')),
      );
      _leave();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Le profil n’a pas été enregistré. ${userErrorMessage(e)}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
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
    final user = session.user;
    // Sign-in identifiers: each change is confirmed by a code sent to the new one.
    final phone = user?.phone ?? '';
    final email = user?.email ?? '';
    final contacts = [
      (Icons.phone_outlined, 'Téléphone', phone, false),
      (Icons.mail_outline, 'E-mail', email, true),
    ];
    final initial = (user?.fullName.trim() ?? '').characters.firstOrNull;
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
            Center(
              child: UserAvatar(
                size: 88,
                fallback: initial == null
                    ? const Icon(
                        Icons.person,
                        size: 40,
                        color: AppColors.action,
                      )
                    : Text(
                        initial.toUpperCase(),
                        style: t.headlineMedium?.copyWith(
                          color: AppColors.action,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.s,
              children: [
                TextButton.icon(
                  key: const ValueKey('avatar-change'),
                  onPressed: _photoBusy ? null : _changePhoto,
                  icon: _photoBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_camera_outlined),
                  label: Text(
                    user?.avatarFileId == null
                        ? 'Ajouter une photo'
                        : 'Changer la photo',
                  ),
                ),
                if (user?.avatarFileId != null)
                  TextButton(
                    key: const ValueKey('avatar-remove'),
                    onPressed: _photoBusy
                        ? null
                        : () => _changePhoto(remove: true),
                    child: const Text('Retirer'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              key: const ValueKey('profile-name'),
              controller: _name,
              enabled: !_saving,
              maxLength: 100,
              autofillHints: const [AutofillHints.name],
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _save(),
              decoration: const InputDecoration(labelText: 'Nom complet'),
              validator: (v) =>
                  FormValidators.text(v, label: 'Nom', min: 2, max: 100),
            ),
            const SizedBox(height: AppSpacing.m),
            Text('Identifiants de connexion', style: t.titleSmall),
            const SizedBox(height: AppSpacing.s),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, (icon, label, value, isEmail))
                      in contacts.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: Icon(icon, color: AppColors.secondaryText),
                      title: Text(
                        value.isEmpty ? label : '$label vérifié',
                        style: t.bodySmall,
                      ),
                      subtitle: Text(
                        value.isEmpty ? 'Non renseigné' : value,
                        style: t.bodyLarge,
                      ),
                      trailing: TextButton(
                        key: ValueKey('contact-${isEmail ? 'email' : 'phone'}'),
                        onPressed: () => context.push(
                          '${AppRoutes.contactChange}?canal=${isEmail ? 'email' : 'sms'}',
                        ),
                        child: Text(value.isEmpty ? 'Ajouter' : 'Modifier'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              'Ils servent à te connecter. Un changement est confirmé par un code envoyé à la nouvelle coordonnée.',
              style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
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
      Icons.warning_amber,
      'Allergènes',
      'Les allergènes déclarés par la cuisine sont indiqués sur chaque plat.',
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
          AppCard(
            padding: EdgeInsets.zero,
            child: AppMenuTile(
              icon: Icons.notifications_active_outlined,
              title: 'Notifications',
              onTap: () => context.push(AppRoutes.notifications),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Données sur cet appareil', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                AppMenuTile(
                  icon: Icons.history,
                  title: 'Effacer l’historique de recherche',
                  subtitle: 'Il est aussi effacé à la déconnexion',
                  onTap: _clearSearchHistory,
                ),
                const Divider(height: 1, indent: 64, endIndent: 14),
                AppMenuTile(
                  icon: Icons.lock_outline,
                  title: 'Confidentialité et données',
                  onTap: () => context.push(AppRoutes.privacy),
                ),
              ],
            ),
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
                    leading: Icon(c.$1, color: AppColors.primaryDeep),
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
