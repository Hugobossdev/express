import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

/// Uses Core catalog identities and the existing validated modifier builder.
class RealCakeCatalogPage extends StatefulWidget {
  const RealCakeCatalogPage({super.key});
  @override
  State<RealCakeCatalogPage> createState() => _RealCakeCatalogPageState();
}

class _RealCakeCatalogPageState extends State<RealCakeCatalogPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final catalog = context.read<CatalogController>();
      if (catalog.state == LoadState.idle) catalog.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final cakes = catalog.products.where((p) => p.cakePolicy != null).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cake Builder'),
        actions: [
          TextButton(
            onPressed: () => context.push(AppRoutes.cakeQuotes),
            child: const Text('Mes devis'),
          ),
        ],
      ),
      body: switch (catalog.state) {
        LoadState.idle ||
        LoadState.loading => const Center(child: CircularProgressIndicator()),
        LoadState.error => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Impossible de charger les gâteaux.'),
              TextButton(
                onPressed: catalog.load,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        LoadState.ready => ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            const Text(
              'Compose un gâteau du catalogue. Le prix final et la date sont '
              'vérifiés avant le paiement. Pour une création avec image ou devis '
              'manuel, demande une proposition depuis Mes devis.',
            ),
            const SizedBox(height: AppSpacing.m),
            if (cakes.isEmpty)
              const Text('Aucun gâteau configurable proposé actuellement.'),
            for (final cake in cakes)
              Card(
                child: ListTile(
                  title: Text(cake.name),
                  subtitle: Text(
                    'À partir de ${Formatters.price(cake.basePrice)} · '
                    '${cake.cakePolicy!.minimumLeadHours} h minimum hors livraison',
                  ),
                  trailing: Text(
                    cake.available && cake.modifierGroups.isNotEmpty
                        ? 'Composer'
                        : 'Indisponible',
                  ),
                  onTap: cake.available && cake.modifierGroups.isNotEmpty
                      ? () => context.push(
                          '${AppRoutes.builder}/${Uri.encodeComponent(cake.id)}',
                        )
                      : null,
                ),
              ),
          ],
        ),
      },
    );
  }
}
