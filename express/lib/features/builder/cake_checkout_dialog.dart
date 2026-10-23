import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';

class CakeCheckoutDialog extends StatefulWidget {
  const CakeCheckoutDialog({super.key, required this.quote});
  final CakeQuote quote;
  @override
  State<CakeCheckoutDialog> createState() => _CakeCheckoutDialogState();
}

class _CakeCheckoutDialogState extends State<CakeCheckoutDialog> {
  late final SessionController session;
  late final int epoch;
  late final CakeQuotesRepository repo;
  String? addressId, error;
  String key = HttpApiClient.newIdempotencyKey();
  CakeCheckout? checkout;
  bool busy = false;
  bool get current => mounted && session.accountEpoch == epoch;
  @override
  void initState() {
    super.initState();
    session = context.read<SessionController>();
    epoch = session.accountEpoch;
    repo = context.read<CakeQuotesRepository>();
    session.addListener(changed);
  }

  void changed() {
    if (mounted) {
      setState(() {
        if (!current) {
          checkout = null;
          addressId = null;
        }
      });
    }
  }

  @override
  void dispose() {
    session.removeListener(changed);
    super.dispose();
  }

  Future<void> submit() async {
    if (!current || busy || addressId == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (checkout == null) {
        final result = await repo.checkout(widget.quote, addressId!, key);
        if (current) setState(() => checkout = result);
      } else {
        final order = await repo.order(checkout!);
        if (!mounted || !current) return;
        Navigator.pop(context, order.id);
      }
    } catch (e) {
      if (current) {
        setState(
          () => error = e is ApiException ? e.message : 'Résultat incertain. Consulte Mes devis ou la reprise du checkout avant une nouvelle tentative.',
        );
      }
    } finally {
      if (current) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Commander ce gâteau'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!current)
              const Text('La session a changé. Ferme cette fenêtre.'),
            if (current) ...[
              if (session.addresses.isEmpty)
                const Text(
                  'Ajoute une adresse depuis ton compte avant de commander.',
                ),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(
                  labelText: 'Adresse de livraison',
                ),
                items: session.addresses
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.id,
                        child: Text('${a.label} : ${a.shortText}'),
                      ),
                    )
                    .toList(),
                onChanged: busy
                    ? null
                    : (value) => setState(() {
                        addressId = value;
                        checkout = null;
                        key = HttpApiClient.newIdempotencyKey();
                      }),
              ),
              if (checkout != null) ...[
                Text(checkout!.terms),
                Text('Gâteau : ${Formatters.price(checkout!.subtotal)}'),
                Text('Livraison : ${Formatters.price(checkout!.deliveryFee)}'),
                Text('Total : ${Formatters.price(checkout!.total)}'),
                Text(
                  'Allergènes déclarés : ${checkout!.allergens.isEmpty ? 'aucun renseigné' : checkout!.allergens.join(', ')}. Risque de contamination croisée possible.',
                ),
                const Text(
                  'La production commencera après confirmation du paiement. Le stock et la capacité sont revérifiés à la création.',
                ),
              ],
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (busy) const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy && current ? null : () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
      FilledButton(
        onPressed: busy || !current || addressId == null ? null : submit,
        child: Text(
          checkout == null ? 'Vérifier le total' : 'Créer ma commande',
        ),
      ),
    ],
  );
}
