import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Keeps direct links usable even when there is no previous app page.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, required this.fallback});
  final String fallback;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Retour',
    // Chevron on iOS, arrow on Android.
    icon: Icon(Icons.adaptive.arrow_back),
    onPressed: () {
      final router = GoRouter.of(context);
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(fallback);
      }
    },
  );
}
