import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/order_models.dart';
import '../../core/repositories/repositories.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/validation/user_error_message.dart';
import '../../nav.dart';
import '../../shared/widgets/app_back_button.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../theme.dart';

/// Appareils connectés : the account's active sign-ins (`GET /me/sessions`).
class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  List<AccountSession>? _sessions;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final sessions = await context.read<AuthRepository>().fetchSessions();
      if (mounted) setState(() => _sessions = sessions);
    } catch (e) {
      if (mounted) setState(() => _error = userErrorMessage(e));
    }
  }

  Future<void> _signOut(AccountSession target) async {
    if (_busyId != null) return;
    final accepted = await confirmDialog(
      context,
      title: target.current
          ? 'Te déconnecter de cet appareil ?'
          : 'Déconnecter cet appareil ?',
      message: target.current
          ? 'Tu devras recevoir un nouveau code pour te reconnecter.'
          : 'Cet appareil devra recevoir un nouveau code pour accéder au compte.',
      confirmLabel: 'Déconnecter',
      destructive: true,
    );
    if (!accepted || !mounted) return;
    if (target.current) {
      final session = context.read<SessionController>();
      context.go(AppRoutes.account);
      await session.signOut();
      return;
    }
    setState(() => _busyId = target.id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AuthRepository>().revokeSession(target.id);
      if (!mounted) return;
      setState(
        () => _sessions = _sessions?.where((s) => s.id != target.id).toList(),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Appareil déconnecté.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Déconnexion impossible : ${userErrorMessage(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final sessions = _sessions;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.privacy),
        title: const Text('Appareils connectés'),
      ),
      body: _error != null && sessions == null
          ? AppStateMessage(
              icon: Icons.wifi_off,
              tone: AppStateTone.danger,
              title: 'Chargement impossible',
              message: _error!,
              actionLabel: 'Réessayer',
              onAction: _load,
            )
          : sessions == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.m),
                children: [
                  Text(
                    'Chaque appareil où tu as saisi un code reste connecté 30 jours au plus. Déconnecte ceux que tu ne reconnais pas.',
                    style: t.bodyMedium?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (i, s) in sessions.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            key: ValueKey('session-${s.id}'),
                            leading: Icon(
                              s.current
                                  ? Icons.smartphone
                                  : Icons.devices_other_outlined,
                              color: s.current
                                  ? AppColors.primaryDeep
                                  : AppColors.secondaryText,
                            ),
                            title: Text(
                              s.current
                                  ? 'Cet appareil'
                                  : 'Connecté le ${Formatters.dateTime(s.signedInAt)}',
                            ),
                            subtitle: Text(
                              s.current
                                  ? 'Connecté le ${Formatters.dateTime(s.signedInAt)}'
                                  : 'Dernière activité le ${Formatters.dateTime(s.lastActiveAt)}',
                            ),
                            trailing: _busyId == s.id
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : TextButton(
                                    onPressed: _busyId == null
                                        ? () => _signOut(s)
                                        : null,
                                    child: const Text('Déconnecter'),
                                  ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.m),
                    AppNotice(
                      message: _error!,
                      tone: AppNoticeTone.danger,
                      icon: Icons.error_outline,
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
