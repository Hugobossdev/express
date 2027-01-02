import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/order_models.dart';
import '../../core/repositories/http_api_client.dart';
import '../../core/repositories/reviews_repository.dart';
import '../../core/state/order_controller.dart';
import '../../core/validation/user_error_message.dart';
import '../../shared/widgets/accessible_actions.dart';
import '../../shared/widgets/rating_stars.dart';
import '../../theme.dart';

/// Ouvre la note d'un plat livré, puis relit la commande : l'écran montre
/// toujours ce que le serveur a gardé, même après une réponse perdue.
Future<void> rateDish(
  BuildContext context,
  String orderId,
  OrderItem item,
) async {
  final orders = context.read<OrderController>();
  final messenger = ScaffoldMessenger.of(context);
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _DishReviewSheet(orderId: orderId, item: item),
  );
  try {
    await orders.refreshOrder(orderId);
  } catch (_) {
    // L'erreur d'actualisation est déjà conservée par le contrôleur.
  }
  if (sent == null) return;
  final noted =
      orders
          .byId(orderId)
          ?.items
          .any((line) => line.id == item.id && line.review != null) ??
      false;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        sent
            ? 'Note reçue, en attente de modération.'
            : noted
            ? 'Tu as déjà noté ce plat.'
            : 'Ta note n’a pas été enregistrée. Réessaie.',
      ),
    ),
  );
}

class _DishReviewSheet extends StatefulWidget {
  const _DishReviewSheet({required this.orderId, required this.item});
  final String orderId;
  final OrderItem item;
  @override
  State<_DishReviewSheet> createState() => _DishReviewSheetState();
}

class _DishReviewSheetState extends State<_DishReviewSheet> {
  final comment = TextEditingController();
  int rating = 0;
  bool sending = false;
  String? error, key;

  /// Une clé gardée = un envoi sans réponse : la note ne change plus.
  bool get locked => sending || key != null;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (sending) return;
    if (rating == 0) {
      setState(() => error = 'Choisis une note de 1 à 5 étoiles.');
      return;
    }
    key ??= HttpApiClient.newIdempotencyKey();
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await context.read<ReviewsRepository>().submitDish(
        widget.orderId,
        widget.item.id,
        rating,
        comment.text.trim(),
        key!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final status = e is ApiException ? e.statusCode ?? 0 : 0;
      if (status == 409) return Navigator.pop(context, false);
      setState(() {
        sending = false;
        if (status >= 400 && status < 500 && status != 408) {
          key = null;
          error = userErrorMessage(e);
        } else {
          error = 'La réponse n’est pas confirmée. La même note sera renvoyée sans créer de doublon.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => AccessibleActions(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.l,
        0,
        AppSpacing.l,
        AppSpacing.l + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.item.productName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.s),
          RatingStars(
            rating: rating,
            onRated: locked ? null : (value) => setState(() => rating = value),
          ),
          TextField(
            controller: comment,
            enabled: !locked,
            maxLength: 240,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Commentaire (facultatif)',
            ),
          ),
          const Text(
            'Ta note paraît après validation, sous le nom « Client vérifié ». Ne partage pas de coordonnées personnelles.',
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  style: TextStyle(color: AccessibleActions.error),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.m),
          FilledButton(
            onPressed: sending ? null : send,
            child: Text(
              sending
                  ? 'Envoi…'
                  : key != null
                  ? 'Vérifier l’envoi'
                  : 'Envoyer ma note',
            ),
          ),
        ],
      ),
    ),
  );
}
