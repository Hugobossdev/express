import '../../theme.dart';
import '../config/app_locale.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'session_controller.dart';

/// No router/private screen is mounted before session restoration completes.
class SessionBootstrap extends StatefulWidget {
  const SessionBootstrap({super.key, required this.child});
  final Widget child;
  @override
  State<SessionBootstrap> createState() => _SessionBootstrapState();
}

class _SessionBootstrapState extends State<SessionBootstrap> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SessionController>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session.initialized) return widget.child;
    return MaterialApp(
      locale: AppLocale.locale,
      supportedLocales: AppLocale.supportedLocales,
      localizationsDelegates: AppLocale.delegates,
      title: 'Miadounou Express',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: session.restorationError == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(session.signOutError ?? session.restorationError!),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: session.restoring || session.signingOut
                              ? null
                              : session.initialize,
                          child: const Text('Réessayer'),
                        ),
                        TextButton(
                          onPressed: session.restoring || session.signingOut
                              ? null
                              : session.discardRestoredSession,
                          child: const Text('Se reconnecter'),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
