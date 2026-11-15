import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-34 — Fidélité et récompenses.
class RewardsPage extends StatelessWidget {
  const RewardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final engagement = context.watch<EngagementController>();
    if (engagement.loyaltyState == LoadState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.read<EngagementController>().loadLoyalty();
      });
    }
    final t = Theme.of(context).textTheme;
    final account = engagement.loyalty;
    final points = account?.points ?? 0;
    final rewards = account?.rewards ?? const [];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Fidélité')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          if (engagement.loyaltyState == LoadState.loading && account == null)
            const LinearProgressIndicator(),
          if (engagement.loyaltyError != null && account == null)
            AppStateMessage(
              icon: Icons.emoji_events_outlined,
              title: 'Fidélité indisponible',
              message: engagement.loyaltyError!,
              actionLabel: 'Réessayer',
              onAction: engagement.loadLoyalty,
            ),
          // White text needs the dark coral: the bright one stays a
          // decoration behind it.
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Container(
              color: AppColors.action,
              child: Stack(
                children: [
                  Positioned(
                    right: -36,
                    top: -44,
                    child: ExcludeSemantics(
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    right: AppSpacing.m,
                    top: AppSpacing.m,
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.emoji_events_outlined,
                        size: 30,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tes points Miadounou',
                          style: t.labelLarge?.copyWith(color: AppColors.white),
                        ),
                        const SizedBox(height: 4),
                        // Unknown until the server answers: no invented zero.
                        Text(
                          account == null ? '—' : '$points',
                          style: t.displaySmall?.copyWith(
                            color: AppColors.white,
                            fontSize: 44,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s + 4),
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xl),
                          child: Text(
                            'Les points sont calculés par le serveur sur les commandes éligibles.',
                            style: t.bodySmall?.copyWith(
                              color: AppColors.white,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Récompenses', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          if (rewards.isEmpty && engagement.loyaltyState == LoadState.ready)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s),
              child: Text(
                'Aucune récompense proposée pour le moment.',
                style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
              ),
            ),
          ...rewards.map((reward) {
            final unlocked = points >= reward.points;
            final progress = (points / reward.points).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: unlocked
                                ? AppColors.success.withValues(alpha: 0.12)
                                : AppColors.surfaceSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            unlocked
                                ? Icons.card_giftcard_rounded
                                : Icons.lock_outline,
                            size: 20,
                            color: unlocked
                                ? AppColors.success
                                : AppColors.action,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reward.label,
                                style: t.titleSmall?.copyWith(fontSize: 14),
                              ),
                              Text(
                                reward.available
                                    ? 'Disponible après validation du solde'
                                    : 'Non disponible pour le moment',
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s),
                        Text(
                          '${reward.points} pts',
                          style: t.labelLarge?.copyWith(
                            color: AppColors.action,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s + 2),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: AppColors.border,
                        color: unlocked ? AppColors.success : AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      unlocked
                          ? 'Seuil atteint'
                          : 'Encore ${reward.points - points} point${reward.points - points > 1 ? 's' : ''}',
                      style: t.labelSmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                    if (unlocked && reward.available) ...[
                      const SizedBox(height: AppSpacing.s),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () async {
                            try {
                              final coupon = await context
                                  .read<EngagementController>()
                                  .redeemReward(reward.code);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Coupon ${coupon.code} créé.'),
                                ),
                              );
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e is ApiException ? e.message : 'La récompense n’a pas pu être échangée. Réessaie.',
                                  ),
                                ),
                              );
                            }
                          },
                          child: const Text('Échanger'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.s),
          AppNotice(
            icon: Icons.info_outline,
            message: 'Les récompenses disponibles sont confirmées par Miadounou. Les récompenses non disponibles ne débitent aucun point.',
          ),
          const SizedBox(height: AppSpacing.m),
        ],
      ),
    );
  }
}

/// EX-18 — Coupons et offres.
class CouponsPage extends StatelessWidget {
  const CouponsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final engagement = context.watch<EngagementController>();
    if (engagement.loyaltyState == LoadState.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.read<EngagementController>().loadLoyalty();
      });
    }
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Coupons et offres')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          if (engagement.coupons.isEmpty &&
              engagement.loyaltyState == LoadState.ready)
            const AppStateMessage(
              icon: Icons.local_offer_outlined,
              title: 'Aucun coupon',
              message: 'Les coupons personnels obtenus apparaîtront ici.',
            ),
          ...engagement.coupons.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: AppCard(
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: const Icon(
                        Icons.local_offer_outlined,
                        color: AppColors.action,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.code, style: t.titleSmall),
                          Text(
                            c.unavailable
                                ? 'Coupon indisponible ou expiré'
                                : c.label,
                            style: t.bodySmall?.copyWith(
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: c.unavailable
                          ? null
                          : () async {
                              await context.read<CartController>().applyCoupon(
                                c.code,
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context
                                            .read<CartController>()
                                            .couponValidated
                                        ? 'Remise ${c.code} validée par le serveur'
                                        : 'Code ${c.code} saisi ; validation au devis',
                                  ),
                                ),
                              );
                              context.go(AppRoutes.cart);
                            },
                      child: const Text('Utiliser'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          AppNotice(
            icon: Icons.info_outline,
            message: 'Les coupons personnels sont validés par le serveur au moment du devis.',
          ),
          const SizedBox(height: AppSpacing.m),
        ],
      ),
    );
  }
}

/// Parrainage.
class ReferralPage extends StatelessWidget {
  const ReferralPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Parrainage')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.l,
        ),
        children: [
          AppCard(
            color: AppColors.surfaceSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invite un ami, gagnez tous les deux',
                  style: t.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Ton ami reçoit 1 000 FCFA sur sa première commande, et tu gagnes 250 points de fidélité.',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Text('Ton code de parrainage', style: t.titleSmall),
          const SizedBox(height: AppSpacing.s),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Parrainage non disponible',
                    style: t.titleLarge?.copyWith(
                      fontSize: 19,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copier le code',
                  icon: const Icon(Icons.copy_rounded, color: AppColors.action),
                  onPressed: null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          ElevatedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.share_outlined, size: 19),
            label: const Text('Partager mon code'),
          ),
          const SizedBox(height: AppSpacing.l),
          AppNotice(
            icon: Icons.info_outline,
            message: 'Le parrainage n’est pas encore disponible.',
          ),
        ],
      ),
    );
  }
}
