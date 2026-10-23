import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/order_models.dart';
import '../../core/config/app_environment.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// EX-04 Zone de livraison
class ZonePage extends StatefulWidget {
  const ZonePage({super.key});

  @override
  State<ZonePage> createState() => _ZonePageState();
}

class _ZonePageState extends State<ZonePage> {
  String? _zoneId;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionController>();
      if (!session.zonesLoading) session.loadZones();
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    final selectedZones = session.allZones.where(
      (z) => z.id == (_zoneId ?? session.zone.id),
    );
    final DeliveryZone? zone = selectedZones.isEmpty
        ? null
        : selectedZones.first;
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
                  if (session.zonesLoading)
                    const Center(child: CircularProgressIndicator()),
                  if (!session.zonesLoading && session.allZones.isEmpty)
                    AppStateMessage(
                      icon: Icons.location_off_outlined,
                      title: session.zonesError == null
                          ? 'Aucune zone disponible'
                          : 'Zones indisponibles',
                      message: session.zonesError ?? 'Aucune zone de livraison n’est actuellement proposée.',
                      actionLabel: 'Réessayer',
                      onAction: session.loadZones,
                    ),
                  ...session.allZones.map((z) {
                    final selected = z.id == zone?.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                      child: AppCard(
                        onTap: () => setState(() => _zoneId = z.id),
                        color: selected
                            ? AppColors.surfaceSoft
                            : AppColors.white,
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              color: selected
                                  ? AppColors.primary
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
                                    z.served
                                        ? 'Livraison ${Formatters.price(z.deliveryFee)} · ~${z.etaMinutes} min'
                                        : 'Zone non desservie pour le moment',
                                    style: t.bodySmall?.copyWith(
                                      color: z.served
                                          ? AppColors.secondaryText
                                          : AppColors.danger,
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
                  const SizedBox(height: AppSpacing.s),
                  if (AppEnvironment.useDemoData) const DemoDataBadge(),
                ],
              ),
            ),
            StickyActionBar(
              child: ElevatedButton(
                onPressed: zone == null || session.zonesLoading
                    ? null
                    : () {
                        context.read<SessionController>().setZone(zone);
                        context.read<CartController>().setZone(zone);
                        if (!zone.served) {
                          context.go(
                            '${AppRoutes.zoneUnavailable}?zone=${Uri.encodeComponent(zone.name)}',
                          );
                        } else {
                          context.go(AppRoutes.home);
                        }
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
