import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/order_models.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// EX-04 Zone de livraison
class ZonePage extends StatefulWidget {
  const ZonePage({super.key});

  @override
  State<ZonePage> createState() => _ZonePageState();
}

class _ZonePageState extends State<ZonePage> {
  DeliveryZone? _zone;

  /// The session zone when it can be ordered from, else the first that can.
  DeliveryZone? _initialZone(SessionController session) =>
      session.zone.orderable &&
          session.allZones.any((z) => z.id == session.zone.id)
      ? session.zone
      : session.allZones.where((z) => z.orderable).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    final zone = _zone;
    if (zone == null || !session.allZones.any((z) => z.id == zone.id)) {
      _zone = _initialZone(session);
    }
    final noneOrderable =
        session.allZones.isNotEmpty &&
        !session.allZones.any((z) => z.orderable);
    return Scaffold(
      appBar: AppBar(title: const Text('Zone de livraison')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.l,
                  AppSpacing.s,
                  AppSpacing.l,
                  AppSpacing.l,
                ),
                children: [
                  Text('Où veux-tu être livré ?', style: t.headlineSmall),
                  const SizedBox(height: AppSpacing.s),
                  Text(
                    'Les frais et délais dépendent de ta zone.',
                    style: t.bodyMedium?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  if (session.zonesLoading) const LinearProgressIndicator(),
                  if (session.zonesError != null) ...[
                    const Text('Impossible de charger les zones de livraison.'),
                    TextButton(
                      onPressed: session.loadZones,
                      child: const Text('Réessayer'),
                    ),
                  ],
                  if (!session.zonesLoading &&
                      session.zonesError == null &&
                      session.allZones.isEmpty)
                    const Text('Aucune zone disponible pour le moment.'),
                  if (!session.zonesLoading && noneOrderable)
                    const Text(
                      "Aucune zone n'est encore desservie. Reviens bientôt.",
                    ),
                  ...session.allZones.map((z) {
                    final selected = z.id == _zone?.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                      child: AppCard(
                        onTap: z.orderable
                            ? () => setState(() => _zone = z)
                            : null,
                        color: selected
                            ? AppColors.surfaceSoft
                            : AppColors.white,
                        child: Row(
                          children: [
                            Icon(
                              !z.orderable
                                  ? Icons.schedule
                                  : selected
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              color: selected
                                  ? AppColors.primaryDeep
                                  : AppColors.secondaryText,
                            ),
                            const SizedBox(width: AppSpacing.m),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${z.name} · ${z.city}',
                                    style: t.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    z.orderable
                                        ? 'Livraison ${Formatters.price(z.deliveryFee)} · ~${z.etaMinutes} min'
                                        : 'Bientôt disponible',
                                    style: t.bodySmall?.copyWith(
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            StickyActionBar(
              child: ElevatedButton(
                onPressed:
                    session.zonesLoading ||
                        session.zonesError != null ||
                        session.allZones.isEmpty ||
                        _zone == null
                    ? null
                    : () {
                        final chosen = _zone!;
                        context.read<SessionController>().setZone(chosen);
                        context.read<CartController>().setZone(chosen);
                        context.go(AppRoutes.home);
                      },
                child: const Text('Valider ma zone'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
