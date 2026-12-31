import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/widgets/composition_name_dialog.dart';
import 'package:miadounou/nav.dart';

/// Garde les choix du récapitulatif dans le compte. [saved] est la composition
/// déjà ouverte, que le bouton met alors à jour.
class SaveCompositionButton extends StatefulWidget {
  const SaveCompositionButton({
    super.key,
    required this.saved,
    required this.onSaved,
  });
  final SavedComposition? saved;
  final ValueChanged<SavedComposition> onSaved;
  @override
  State<SaveCompositionButton> createState() => _SaveCompositionButtonState();
}

class _SaveCompositionButtonState extends State<SaveCompositionButton> {
  bool _busy = false;

  Future<void> _save() async {
    final b = context.read<FoodBuilderController>();
    final session = context.read<SessionController>();
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    final item = b.buildCartItem();
    if (!session.isAuthenticated) {
      session
        // The account's address may belong to another kitchen: the shared
        // offer finds the same dish there.
        ..pendingComposition = CartItem.fromJson({
          ...item.toJson(),
          'offerId': b.product.offerId,
        })
        ..returnLocation = AppRoutes.resumeComposition(b.product.id);
      say(
        'Connecte-toi pour enregistrer ta composition. Tes choix sont conservés.',
      );
      context.push(AppRoutes.login);
      return;
    }
    final repository = context.read<CompositionsRepository>();
    final saved = widget.saved;
    setState(() => _busy = true);
    try {
      final result = saved == null
          ? await askCompositionName(
              context,
              title: 'Nomme ta composition',
              name: b.product.name,
              send: (name) => repository.create(name, item),
            )
          : await repository.update(saved, item);
      if (result == null) return;
      session.pendingComposition = null;
      if (!mounted) return;
      widget.onSaved(result);
      say(
        saved == null
            ? 'Composition enregistrée.'
            : 'Modifications enregistrées.',
      );
    } catch (error) {
      if (!mounted) return;
      say(
        unconfirmed(error)
            ? 'La réponse n’est pas confirmée. Réessaie : rien ne sera enregistré en double.'
            : userErrorMessage(error),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final complete = context.watch<FoodBuilderController>().isComplete;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _busy || !complete ? null : _save,
        icon: const Icon(Icons.bookmark_add_outlined, size: 18),
        label: Text(
          widget.saved == null
              ? 'Enregistrer ma composition'
              : 'Enregistrer les modifications',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
