import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme.dart';

/// Two-choice confirmation: a native alert on iOS, a Material dialog on
/// Android. Returns true only when the person confirms.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Annuler',
  bool destructive = false,
}) async {
  final apple = switch (Theme.of(context).platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => true,
    _ => false,
  };
  final result = await showAdaptiveDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(message),
      actions: apple
          ? [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(cancelLabel),
              ),
              CupertinoDialogAction(
                isDefaultAction: !destructive,
                isDestructiveAction: destructive,
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(confirmLabel),
              ),
            ]
          : [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(cancelLabel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                style: destructive
                    ? TextButton.styleFrom(foregroundColor: AppColors.danger)
                    : null,
                child: Text(confirmLabel),
              ),
            ],
    ),
  );
  return result == true;
}
