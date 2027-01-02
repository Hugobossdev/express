import 'package:flutter/material.dart';

import '../../core/models/payment_models.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// MTN, Moov ou Orange : la validation se fait sur le téléphone.
class PhoneWaitingCard extends StatelessWidget {
  const PhoneWaitingCard({
    super.key = const ValueKey('payment-waiting-phone'),
    required this.channels,
    required this.attempt,
    required this.expired,
  });
  final List<PaymentChannel> channels;
  final PaymentAttempt attempt;

  /// Les vérifications automatiques sont finies.
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final label =
        channels.where((c) => c.id == attempt.channel).firstOrNull?.label ??
        'Mobile Money';
    final last4 = attempt.payerPhoneLast4;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!expired)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              if (!expired) const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    'Valide le paiement sur ton téléphone',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            expired
                ? 'Toujours en attente. Si tu as validé, vérifie le paiement ; sinon change de moyen.'
                : '$label${last4 == null ? '' : ' · numéro se terminant par $last4'} : confirme avec ton code secret. Cette page se met à jour toute seule.',
          ),
        ],
      ),
    );
  }
}

/// Wave ou la page de carte : le paiement se termine hors de l'application.
class ExternalWaitingCard extends StatelessWidget {
  const ExternalWaitingCard({
    super.key = const ValueKey('payment-waiting-external'),
    required this.attempt,
    required this.onOpen,
  });
  final PaymentAttempt attempt;
  final ValueChanged<Uri>? onOpen;

  @override
  Widget build(BuildContext context) {
    final action = attempt.nextAction;
    final open = onOpen;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            attempt.channel == 'wave-ci'
                ? 'Termine le paiement dans Wave'
                : 'Termine le paiement',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          const Text(
            'Reviens ensuite ici : le résultat est vérifié automatiquement au retour.',
          ),
          if (action is OpenPaymentPage)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: open == null ? null : () => open(action.url),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Rouvrir la page de paiement'),
              ),
            ),
        ],
      ),
    );
  }
}
