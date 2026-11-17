import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/theme.dart';

/// EX-35 — Compte : profil, préférences, fidélité, assistance.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final orders = context.watch<OrderController>();
    final favorites = context.watch<CatalogController>().favorites.length;
    final loyalty = context.watch<EngagementController>().loyalty;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mon compte'),
        actions: [
          IconButton(
            tooltip: 'Réglages',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: EntranceGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            AppSpacing.s,
            AppSpacing.m,
            AppSpacing.xl,
          ),
          children: [
            EntranceItem(index: 0, child: _ProfileHeader(session: session)),
            const SizedBox(height: AppSpacing.s + 4),
            EntranceItem(
              index: 1,
              child: Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: Icons.receipt_long_outlined,
                      value: '${orders.orders.length}',
                      label: 'Commandes',
                      onTap: () => context.go(AppRoutes.orders),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s + 4),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.favorite_border,
                      value: '$favorites',
                      label: 'Favoris',
                      onTap: () => context.push(AppRoutes.favorites),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s + 4),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.emoji_events_outlined,
                      value: '${loyalty?.points ?? 0}',
                      label: 'Points',
                      onTap: () => context.push(AppRoutes.rewards),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.l),
            _Section(
              title: 'Commandes et préférences',
              children: [
                AppMenuTile(
                  icon: Icons.home_work_outlined,
                  title: 'Mes adresses',
                  subtitle: switch (session.addresses.length) {
                    0 => 'Aucune adresse enregistrée',
                    1 => '1 adresse enregistrée',
                    final count => '$count adresses enregistrées',
                  },
                  onTap: () => context.push(AppRoutes.addresses),
                ),
                AppMenuTile(
                  icon: Icons.favorite_border,
                  title: 'Favoris',
                  onTap: () => context.push(AppRoutes.favorites),
                ),
                AppMenuTile(
                  icon: Icons.replay_outlined,
                  title: 'Recommander un plat',
                  onTap: () => context.push(AppRoutes.reorder),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            _Section(
              title: 'Avantages',
              children: [
                AppMenuTile(
                  icon: Icons.emoji_events_outlined,
                  title: 'Fidélité et récompenses',
                  subtitle: switch (loyalty?.points ?? 0) {
                    final points && < 2 => '$points point cumulé',
                    final points => '$points points cumulés',
                  },
                  onTap: () => context.push(AppRoutes.rewards),
                ),
                AppMenuTile(
                  icon: Icons.local_offer_outlined,
                  title: 'Coupons et offres',
                  onTap: () => context.push(AppRoutes.coupons),
                ),
                AppMenuTile(
                  icon: Icons.card_membership_outlined,
                  title: 'Abonnements repas',
                  onTap: () => context.push(AppRoutes.subscriptions),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            _Section(
              title: 'Organiser mes repas',
              children: [
                AppMenuTile(
                  icon: Icons.event_available_outlined,
                  title: 'Rappels repas',
                  subtitle: 'Noter tes prochains repas',
                  onTap: () => context.push(AppRoutes.scheduled),
                ),
                AppMenuTile(
                  icon: Icons.savings_outlined,
                  title: 'Idées selon mon budget',
                  subtitle: 'Les plats qui rentrent dans ton budget',
                  onTap: () => context.push(AppRoutes.aiAssistant),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            _Section(
              title: 'Assistance',
              children: [
                AppMenuTile(
                  icon: Icons.support_agent_outlined,
                  title: 'Centre d\'aide',
                  onTap: () => context.push(AppRoutes.helpCenter),
                ),
                AppMenuTile(
                  icon: Icons.report_outlined,
                  title: 'Réclamations',
                  onTap: () => context.push(AppRoutes.claim),
                ),
                AppMenuTile(
                  icon: Icons.rate_review_outlined,
                  title: 'Mes avis',
                  onTap: () => context.push(AppRoutes.reviews),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            _Section(
              title: 'Application',
              children: [
                AppMenuTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Notifications',
                  onTap: () => context.push(AppRoutes.notifications),
                ),
                AppMenuTile(
                  icon: Icons.lock_outline,
                  title: 'Confidentialité et sécurité',
                  onTap: () => context.push(AppRoutes.privacy),
                ),
                AppMenuTile(
                  icon: Icons.settings_outlined,
                  title: 'Paramètres et à propos',
                  subtitle: 'Historique, engagements, licences',
                  onTap: () => context.push(AppRoutes.settings),
                ),
              ],
            ),
            if (session.isAuthenticated) ...[
              const SizedBox(height: AppSpacing.l),
              OutlinedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Se déconnecter ?'),
                      content: const Text(
                        'Tu devras saisir un nouveau code pour te reconnecter. '
                        'Tes commandes restent associées à ton compte.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          child: const Text('Annuler'),
                        ),
                        TextButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                          child: const Text(
                            'Se déconnecter',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true || !context.mounted) return;
                  try {
                    await context.read<SessionController>().signOut();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Session terminée.')),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          e is ApiException
                              ? e.message
                              : 'La déconnexion a échoué. Réessaie.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(
                  Icons.logout_rounded,
                  size: 18,
                  color: AppColors.danger,
                ),
                label: const Text(
                  'Se déconnecter',
                  style: TextStyle(color: AppColors.danger),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.l),
          ],
        ),
      ),
    );
  }
}

/// Who is signed in, or the invitation to sign in.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.session});
  final SessionController session;

  /// First letters of the first and last words of the name, if any.
  static String? _initials(String? name) {
    final parts = (name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final user = session.user;
    final signedIn = session.isAuthenticated;
    final initials = signedIn ? _initials(user?.fullName) : null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceSoft,
                  shape: BoxShape.circle,
                ),
                child: initials == null
                    ? Icon(
                        signedIn ? Icons.person_rounded : Icons.person_outline,
                        size: 28,
                        color: AppColors.action,
                      )
                    : ExcludeSemantics(
                        child: Text(
                          initials,
                          style: t.titleLarge?.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.action,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName ?? 'Invité',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleLarge?.copyWith(fontSize: 20),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      signedIn
                          ? (user?.phone ?? '')
                          : 'Connecte-toi pour retrouver tes commandes',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              if (signedIn)
                IconButton(
                  tooltip: 'Modifier le profil',
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.action,
                  ),
                  onPressed: () => context.push(AppRoutes.profile),
                ),
            ],
          ),
          if (!signedIn) ...[
            const SizedBox(height: AppSpacing.m),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.login),
              icon: const Icon(Icons.phone_iphone, size: 19),
              label: const Text('Se connecter'),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.action),
          const SizedBox(height: AppSpacing.s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: t.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          // On a narrow phone the label shrinks a little instead of being cut.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: AppSpacing.s),
        child: Text(
          title,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: AppColors.secondaryText,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1)
                const Divider(height: 1, indent: 64, endIndent: 14),
            ],
          ],
        ),
      ),
    ],
  );
}
