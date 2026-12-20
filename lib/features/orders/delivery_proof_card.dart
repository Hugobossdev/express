import 'dart:async';

import 'package:flutter/material.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:flutter/services.dart';

import '../../core/repositories/http_api_client.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// Code de remise à donner au livreur. Le serveur ne garde qu'une empreinte : chaque demande
/// produit un nouveau code et invalide le précédent. Il n'est demandé qu'à l'action du client.
class DeliveryProofCard extends StatefulWidget {
  const DeliveryProofCard({
    super.key,
    required this.orderId,
    required this.api,
  });
  final String orderId;
  final HttpApiClient api;

  @override
  State<DeliveryProofCard> createState() => _DeliveryProofCardState();
}

class _DeliveryProofCardState extends State<DeliveryProofCard> {
  String? _code;
  DateTime? _expiresAt;
  String? _error;
  bool _loading = false;
  Timer? _ticker;

  @override
  void didUpdateWidget(covariant DeliveryProofCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId) {
      _ticker?.cancel();
      setState(() {
        _code = null;
        _expiresAt = null;
        _error = null;
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  bool get _expired =>
      _expiresAt == null || !_expiresAt!.isAfter(DateTime.now());

  Future<void> _request() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.api.post(
        '/orders/${widget.orderId}/delivery-proof-code',
        authenticated: true,
      );
      final code = result is Map ? result['code'] : null;
      final expires = result is Map
          ? DateTime.tryParse('${result['expiresAt']}')
          : null;
      if (code is! String ||
          !RegExp(r'^\d{6}$').hasMatch(code) ||
          expires == null) {
        throw const ApiException('Code de remise indisponible. Réessaie.');
      }
      if (!mounted) return;
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) setState(() {});
      });
      setState(() {
        _code = code;
        _expiresAt = expires;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.statusCode == 429
            ? 'Trop de demandes. Réessaie dans une minute.'
            : error.statusCode == 409
            ? 'Le code n’est disponible que pendant la livraison.'
            : error.message,
      );
    } catch (_) {
      if (mounted) setState(() => _error = 'Code indisponible. Réessaie.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final showCode = _code != null && !_expired;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: AppColors.primaryDeep),
              const SizedBox(width: AppSpacing.s),
              Expanded(child: Text('Code de remise', style: t.titleMedium)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Donne ce code au livreur uniquement quand tu as ta commande en main.',
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.s),
          if (showCode) ...[
            Semantics(
              label: 'Code de remise ${_code!.split('').join(' ')}',
              child: SelectableText(
                '${_code!.substring(0, 3)} ${_code!.substring(3)}',
                key: const Key('delivery-proof-code'),
                style: t.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: 4,
                ),
              ),
            ),
            Text(
              'Valable jusqu’à ${Formatters.time(_expiresAt!)}',
              style: t.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.s,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: _code!)),
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copier'),
                ),
                TextButton(
                  onPressed: _loading ? null : _request,
                  child: const Text('Nouveau code'),
                ),
              ],
            ),
          ] else
            FilledButton.icon(
              key: const Key('delivery-proof-request'),
              onPressed: _loading ? null : _request,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.pin_outlined, size: 18),
              label: Text(
                _code == null
                    ? 'Afficher mon code'
                    : 'Code expiré · en obtenir un nouveau',
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _error!,
              style: t.bodySmall?.copyWith(color: AppColors.danger),
            ),
          ],
        ],
      ),
    );
  }
}
