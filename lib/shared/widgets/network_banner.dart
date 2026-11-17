import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/network_status.dart';
import '../../core/state/catalog_controller.dart';
import '../../core/state/session_controller.dart';
import '../../theme.dart';

/// Shows a persistent strip at the top of every screen while the Core API
/// cannot be reached, so stale prices, statuses or positions are never
/// mistaken for fresh ones. It disappears on the next successful response.
class NetworkBannerHost extends StatelessWidget {
  const NetworkBannerHost({super.key, required this.child, this.status});
  final Widget child;

  /// Injected in tests; defaults to the app-wide instance.
  final NetworkStatus? status;

  @override
  Widget build(BuildContext context) {
    final network = status ?? NetworkStatus.instance;
    return ListenableBuilder(
      listenable: network,
      builder: (context, _) {
        if (!network.unreachable) return child;
        return Column(
          children: [
            const _OfflineStrip(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OfflineStrip extends StatefulWidget {
  const _OfflineStrip();

  @override
  State<_OfflineStrip> createState() => _OfflineStripState();
}

class _OfflineStripState extends State<_OfflineStrip> {
  bool _retrying = false;

  Future<void> _retry() async {
    final catalog = context.read<CatalogController?>();
    final session = context.read<SessionController?>();
    if (catalog == null) return;
    setState(() => _retrying = true);
    try {
      // Light public reads: their outcome updates NetworkStatus. Zones too,
      // since without one the catalogue load sends no request at all.
      await Future.wait([catalog.load(), ?session?.loadZones()]);
    } catch (_) {
      // The strip stays visible; nothing else to report.
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.ink,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.s,
              AppSpacing.s,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.s + 4),
                Expanded(
                  child: Text(
                    'Hors connexion · les informations affichées peuvent ne plus être à jour.',
                    key: const ValueKey('offline-banner'),
                    style: t.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _retrying ? null : _retry,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white70,
                    minimumSize: const Size(48, 44),
                  ),
                  child: Text(_retrying ? 'Test…' : 'Réessayer'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
