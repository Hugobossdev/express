import 'package:flutter/material.dart';

/// Report a failed mutation without closing the editor or claiming success.
Future<bool> performCartAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return context.mounted;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Modification non confirmée. Recharge le panier avant de réessayer.',
          ),
        ),
      );
    }
    return false;
  }
}
