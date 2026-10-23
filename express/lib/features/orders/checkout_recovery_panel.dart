import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/repositories/checkout_recovery.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

class CheckoutRecoveryPanel extends StatefulWidget {
  const CheckoutRecoveryPanel({super.key, this.revision = 0, this.onResolved});
  final int revision;
  final Future<void> Function()? onResolved;

  @override
  State<CheckoutRecoveryPanel> createState() => _CheckoutRecoveryPanelState();
}

class _CheckoutRecoveryPanelState extends State<CheckoutRecoveryPanel> {
  String? _owner;
  int _generation = 0;
  bool _initialized = false;
  bool _loading = false;
  bool _busy = false;
  bool _confirming = false;
  PendingCheckout? _pending;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.watch<SessionController>();
    final owner = session.isAuthenticated ? session.user?.id : null;
    if (!_initialized || owner != _owner) {
      _initialized = true;
      _owner = owner;
      _generation++;
      _pending = null;
      _error = null;
      _busy = false;
      _confirming = false;
      _loading =
          owner != null &&
          context.read<OrderController>().supportsCheckoutRecovery;
      if (_loading) Future.microtask(_load);
    }
  }

  @override
  void didUpdateWidget(CheckoutRecoveryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) Future.microtask(_load);
  }

  bool _current(int generation) =>
      mounted && generation == _generation && _owner != null;

  String _message(Object error) {
    if (error is ApiException && error.statusCode == 401) {
      return 'Reconnecte-toi pour vérifier cette commande.';
    }
    if (error is ApiException && error.statusCode == 409) {
      return 'La tentative doit être vérifiée. Utilise « Vérifier et clôturer » ou consulte tes commandes.';
    }
    return 'Impossible de terminer la vérification. Réessaie ou consulte tes commandes avant de recommencer.';
  }

  Future<void> _load() async {
    if (!mounted ||
        _owner == null ||
        !context.read<OrderController>().supportsCheckoutRecovery)
      return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pending = await context.read<OrderController>().pendingCheckout();
      if (_current(generation)) setState(() => _pending = pending);
    } catch (error) {
      if (_current(generation)) setState(() => _error = _message(error));
    } finally {
      if (_current(generation)) setState(() => _loading = false);
    }
  }

  Future<void> _act({required bool resolve}) async {
    if (_busy || _loading) return;
    final generation = _generation;
    final controller = context.read<OrderController>();
    setState(() {
      _busy = true;
      _confirming = resolve;
      _error = null;
    });
    try {
      if (resolve) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Vérifier la tentative interrompue ?'),
            content: const Text(
              'Si une commande existe, elle sera affichée. Sinon, la tentative sera clôturée pour permettre de recommencer. Aucun paiement n’est annulé par cette action.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Conserver'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Vérifier et clôturer'),
              ),
            ],
          ),
        );
        if (!_current(generation) || confirmed != true) return;
        setState(() => _confirming = false);
      }
      final order = resolve
          ? await controller.resolveCheckout()
          : await controller.recoverCheckout();
      if (!mounted || !_current(generation)) return;
      if (order != null) {
        if (!resolve) await controller.acknowledgeCheckout(order.id);
        if (!mounted || !_current(generation)) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Commande retrouvée. Vérifie ton panier avant une nouvelle commande.',
            ),
          ),
        );
        context.go('${AppRoutes.orderDetail}/${order.id}');
      } else {
        await widget.onResolved?.call();
        if (!mounted || !_current(generation)) return;
        setState(() => _pending = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'La tentative est clôturée. Tu peux vérifier ton panier.',
            ),
          ),
        );
      }
    } catch (error) {
      if (_current(generation)) setState(() => _error = _message(error));
    } finally {
      if (_current(generation))
        setState(() {
          _busy = false;
          _confirming = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_owner == null ||
        !context.read<OrderController>().supportsCheckoutRecovery)
      return const SizedBox.shrink();
    if (!_loading && _pending == null && _error == null)
      return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.m),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .45,
        ),
        child: SingleChildScrollView(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reprise de commande',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (_loading || (_busy && !_confirming))
                  const LinearProgressIndicator(),
                if (_pending != null) ...[
                  const SizedBox(height: AppSpacing.s),
                  const Text(
                    'Une commande interrompue doit être vérifiée avant une nouvelle commande. Reprendre peut finaliser sa création ; le paiement reste à confirmer.',
                  ),
                  const SizedBox(height: AppSpacing.s),
                  Wrap(
                    spacing: AppSpacing.s,
                    runSpacing: AppSpacing.s,
                    children: [
                      ElevatedButton(
                        onPressed: _loading || _busy
                            ? null
                            : () => _act(resolve: false),
                        child: const Text('Reprendre la commande'),
                      ),
                      OutlinedButton(
                        onPressed: _loading || _busy
                            ? null
                            : () => _act(resolve: true),
                        child: const Text('Vérifier et clôturer'),
                      ),
                    ],
                  ),
                ],
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  TextButton(
                    onPressed: _loading || _busy ? null : _load,
                    child: const Text('Réessayer la vérification'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
