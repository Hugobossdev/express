import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// P2/P3 feature surfaces. They use the EngagementRepository boundary, which
/// resolves to Core API in real mode and to explicit mock data in demo mode.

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
      title: 'Idées selon mon budget',
      icon: Icons.savings_outlined,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _IntroCard(
            icon: Icons.savings_outlined,
            title: 'Mange bien sans dépasser',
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
            'Suggestions pour ton budget',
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
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${Formatters.price(product.basePrice)} · ${product.prepMinutes} min',
      ),
      trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
    ),
  );
}

Future<void> _addProduct(BuildContext context, Product product) =>
    QuickAddSheet.show(context, product);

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
