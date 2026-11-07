import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/state/catalog_controller.dart';
import '../../core/state/engagement_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/validation/auth_error_message.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../theme.dart';

/// EX-07 Vérification OTP.
class OtpPage extends StatefulWidget {
  const OtpPage({super.key, required this.phone});
  final String phone;

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  int _secondsLeft = 30;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  Future<void> _tick() async {
    while (mounted && _secondsLeft > 0) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() => _secondsLeft--);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _controller.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Saisis les 6 chiffres du code.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final ok = await context.read<SessionController>().verifyOtp(code);
    if (!mounted) return;
    setState(() => _loading = false);
    if (ok) {
      await context.read<CatalogController>().refreshFavorites();
      if (!mounted) return;
      final engagement = context.read<EngagementController>();
      engagement.loadLoyalty();
      engagement.loadNotifications();
      if (!mounted) return;
      context.go(
        context.read<SessionController>().needsProfile
            ? AppRoutes.signup
            : context.read<SessionController>().takeReturnLocation(),
      );
    } else {
      setState(
        () => _error = AppEnvironment.useDemoData
            ? 'Code incorrect. En démonstration, utilise 000000.'
            : context.read<SessionController>().authError ??
                  'Code incorrect ou expiré. Demande un nouveau code.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final session = context.watch<SessionController>();
    final email = session.pendingChannel == 'email';
    final hasChallenge =
        session.pendingPhone == widget.phone && widget.phone.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Vérification')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Entre le code reçu', style: t.headlineSmall),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Code envoyé ${email ? 'par email à' : 'par SMS au'} ${widget.phone}',
                style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(height: AppSpacing.l),
              TextField(
                controller: _controller,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                style: t.headlineMedium?.copyWith(
                  letterSpacing: 12,
                  fontWeight: FontWeight.w800,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: '------',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.m),
                AppNotice(
                  message: _error!,
                  tone: AppNoticeTone.danger,
                  icon: Icons.error_outline,
                ),
              ],
              const SizedBox(height: AppSpacing.m),
              if (AppEnvironment.useDemoData)
                AppNotice(
                  title: 'OTP de démonstration',
                  message: 'Ce code ne sécurise aucune session réelle. Code valide : 000000.',
                  tone: AppNoticeTone.warning,
                  icon: Icons.science_outlined,
                )
              else
                AppNotice(
                  title: 'Code à usage unique',
                  message:
                      'Saisis le code reçu ${email ? 'par email' : 'par SMS'}. Il expire après quelques minutes.',
                  tone: AppNoticeTone.info,
                  icon: Icons.sms_outlined,
                ),
              const SizedBox(height: AppSpacing.l),
              ElevatedButton(
                onPressed: _loading || !hasChallenge ? null : _verify,
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Vérifier'),
              ),
              const SizedBox(height: AppSpacing.m),
              Center(
                child: TextButton(
                  onPressed: _secondsLeft > 0 || _loading || !hasChallenge
                      ? null
                      : () async {
                          final session = context.read<SessionController>();
                          setState(() {
                            _secondsLeft = 30;
                            _loading = true;
                            _error = null;
                          });
                          try {
                            await session.requestOtp(
                              widget.phone,
                              channel: session.pendingChannel,
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppEnvironment.useDemoData
                                      ? 'Nouveau code simulé envoyé (000000).'
                                      : 'Nouveau code envoyé ${email ? 'par email' : 'par SMS'}.',
                                ),
                              ),
                            );
                            _tick();
                          } catch (error) {
                            if (!context.mounted) return;
                            setState(() {
                              _secondsLeft = 0;
                              _error = authErrorMessage(
                                error,
                                fallback:
                                    'Impossible de renvoyer le code. Réessaie.',
                              );
                            });
                          } finally {
                            if (mounted) setState(() => _loading = false);
                          }
                        },
                  child: Text(
                    _secondsLeft > 0
                        ? 'Renvoyer le code dans $_secondsLeft s'
                        : 'Renvoyer le code',
                  ),
                ),
              ),
              TextButton(
                onPressed: _loading ? null : () => context.go(AppRoutes.login),
                child: Text(
                  hasChallenge
                      ? 'Changer de numéro ou d’email'
                      : 'Demander un nouveau code pour continuer',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
