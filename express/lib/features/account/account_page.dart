import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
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
    final t = Theme.of(context).textTheme;
    final user = session.user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mon compte'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.xl,
        ),
        children: [
          AppCard(
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    session.isAuthenticated
                        ? Icons.person_rounded
                        : Icons.person_outline,
                    size: 28,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.fullName ?? 'Invité', style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        session.isAuthenticated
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
                if (session.isAuthenticated)
                  IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: AppColors.primary,
                    ),
                    onPressed: () => context.push(AppRoutes.profile),
                  ),
              ],
            ),
          ),
          if (!session.isAuthenticated) ...[
            const SizedBox(height: AppSpacing.m),
            ElevatedButton.icon(
              onPressed: () => context.push(AppRoutes.login),
              icon: const Icon(Icons.phone_iphone, size: 19),
              label: const Text('Se connecter'),
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          Row(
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
          const SizedBox(height: AppSpacing.l),
          _Section(
            title: 'Commandes et préférences',
            children: [
              AppMenuTile(
                icon: Icons.home_work_outlined,
                title: 'Mes adresses',
                subtitle:
                    '${session.addresses.length} adresse(s) enregistrée(s)',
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
              AppMenuTile(
                icon: Icons.eco_outlined,
                title: 'Préférences alimentaires',
                onTap: () => context.push(AppRoutes.dietPrefs),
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
                subtitle: '${loyalty?.points ?? 0} points cumulés',
                onTap: () => context.push(AppRoutes.rewards),
              ),
              AppMenuTile(
                icon: Icons.local_offer_outlined,
                title: 'Coupons et offres',
                onTap: () => context.push(AppRoutes.coupons),
              ),
              AppMenuTile(
                icon: Icons.card_giftcard_outlined,
                title: 'Parrainage',
                badge: 'Nouveau',
                onTap: () => context.push(AppRoutes.referral),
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
                icon: Icons.groups_outlined,
                title: 'Commande de groupe',
                subtitle: 'Partager un panier avec ton équipe',
                onTap: () => context.push(AppRoutes.groupOrder),
              ),
              AppMenuTile(
                icon: Icons.event_available_outlined,
                title: 'Repas programmés',
                subtitle: 'Préparer les prochains créneaux',
                onTap: () => context.push(AppRoutes.scheduled),
              ),
              AppMenuTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Assistant culinaire',
                subtitle: 'Des plats dans ton budget',
                onTap: () => context.push(AppRoutes.aiAssistant),
              ),
              AppMenuTile(
                icon: Icons.mic_none_outlined,
                title: 'Commande par texte',
                onTap: () => context.push(AppRoutes.voiceOrder),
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
                icon: Icons.translate_rounded,
                title: 'Langue',
                subtitle: session.languageCode == 'fr' ? 'Français' : 'English',
                onTap: () =>
                    context.push('${AppRoutes.language}?mode=preferences'),
              ),
            ],
          ),
          if (session.isAuthenticated) ...[
            const SizedBox(height: AppSpacing.l),
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await context.read<SessionController>().signOut();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Session terminée.')),
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(e.toString())));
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
          const Center(child: DemoDataBadge()),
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
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        children: [
          Icon(icon, size: 21, color: AppColors.primary),
          const SizedBox(height: 6),
          Text(
            value,
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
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
