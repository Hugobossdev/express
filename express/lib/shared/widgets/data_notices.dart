import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/data_provenance.dart';
import '../../core/state/catalog_controller.dart';
import 'app_state_views.dart';

class ProvenanceNotice extends StatelessWidget {
  const ProvenanceNotice({
    super.key,
    required this.provenance,
    this.compact = false,
  });
  final DataProvenance provenance;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Text(
        [
          if (provenance.isTest) 'Stock TEST · essais locaux',
          if (provenance.priceStatus != 'CONFIRMED')
            provenance.priceStatus == 'PROPOSED'
                ? 'Prix proposé'
                : 'Prix à vérifier',
          if (!provenance.allergensVerified) 'Allergènes à confirmer',
        ].join('\n'),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: const Color(0xFF8A3C10)),
      );
    }
    if (provenance.notices.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: AppNotice(
        tone: AppNoticeTone.warning,
        title: 'Informations à vérifier',
        message: provenance.notices.join('\n'),
      ),
    );
  }
}

class CatalogFreshnessNotice extends StatelessWidget {
  const CatalogFreshnessNotice({super.key});
  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    if (!catalog.contextVerified) {
      return const AppNotice(
        tone: AppNoticeTone.warning,
        title: 'Zone à revérifier',
        message: 'La livraison doit être actualisée depuis l’accueil. Les ajouts sont suspendus.',
      );
    }
    if (catalog.refreshing) return const LinearProgressIndicator();
    if (!catalog.stale) return const SizedBox.shrink();
    final time = catalog.lastSuccessfulRead!.toLocal();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          AppNotice(
            tone: AppNoticeTone.warning,
            title: 'Catalogue à actualiser',
            message:
                'Dernière lecture réussie à ${TimeOfDay.fromDateTime(time).format(context)}. Les ajouts sont suspendus.',
          ),
          TextButton(onPressed: catalog.load, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}
