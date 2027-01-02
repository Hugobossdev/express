import 'package:flutter/material.dart';

import '../../core/repositories/compositions_repository.dart';
import '../../core/validation/user_error_message.dart';

/// Envoie une action et dit ce qu'il en est : faite, refusée, ou à vérifier faute de réponse.
Future<void> reportAction(
  BuildContext context,
  Future<void> Function() action, {
  required String done,
  required String check,
}) async {
  var text = done;
  try {
    await action();
  } catch (error) {
    text = unconfirmed(error)
        ? 'La réponse n’est pas confirmée. $check avant de recommencer.'
        : userErrorMessage(error);
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
