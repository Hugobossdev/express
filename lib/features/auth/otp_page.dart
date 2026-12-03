import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/catalog_controller.dart';
import '../../core/state/engagement_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/validation/auth_error_message.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../theme.dart';

/// EX-07 Vérification OTP.
class OtpPage extends StatefulWidget {
  const OtpPage({super.key, this.phone});

  /// The number or e-mail the code went to. When omitted, the one held by
  /// the session is used, so it never has to travel in the route URL.
  final String? phone;

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  String get _phone =>
      widget.phone ?? context.read<SessionController>().pendingPhone ?? '';

  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  int _secondsLeft = 30;
  // One clock for the resend delay and the code's expiry.
  late final Timer _clock = Timer.periodic(const Duration(seconds: 1), (_) {
    if (mounted) {
      setState(() => _secondsLeft = _secondsLeft > 0 ? _secondsLeft - 1 : 0);
    }
  });

  @override
  void initState() {
    super.initState();
    _clock;
  }

  @override
  void dispose() {
    _clock.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Time left on the code, or null when the server gave no validity.
  Duration? _validity(SessionController session) {
    final expiresAt = session.otpExpiresAt;
    if (expiresAt == null) return null;
    final left = expiresAt.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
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
      HapticFeedback.lightImpact();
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
      HapticFeedback.heavyImpact();
      setState(
        () => _error =
            context.read<SessionController>().authError ??
            'Code incorrect ou expiré. Demande un nouveau code.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final session = context.watch<SessionController>();
    final email = session.pendingChannel == 'email';
    final validity = _validity(session);
    final expired = validity == Duration.zero || session.otpLocked;
    final hasChallenge =
        session.pendingPhone == _phone && _phone.isNotEmpty && !expired;
    return Scaffold(
      appBar: AppBar(title: const Text('Vérification')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  email ? Icons.mark_email_unread_outlined : Icons.sms_outlined,
                  size: 26,
                  color: AppColors.action,
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              Text('Entre le code reçu', style: t.headlineSmall),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Code envoyé ${email ? 'par e-mail à' : 'par SMS au'} $_phone',
                style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(height: AppSpacing.l),
              TextField(
                key: const ValueKey('otp-code'),
                controller: _controller,
                autofocus: hasChallenge,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                // Lets iOS offer the code received by SMS and Android
                // autofill services fill it in.
                autofillHints: const [AutofillHints.oneTimeCode],
                textAlign: TextAlign.center,
                maxLength: 6,
                style: t.headlineMedium?.copyWith(
                  letterSpacing: 12,
                  fontWeight: FontWeight.w600,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  counterText: '',
                  labelText: 'Code à 6 chiffres',
                  floatingLabelAlignment: FloatingLabelAlignment.center,
                  hintText: '------',
                ),
                onChanged: (value) {
                  setState(() => _error = null);
                  // Submits as soon as the sixth digit is typed or pasted.
                  if (value.length == 6 && !_loading && hasChallenge) {
                    _verify();
                  }
                },
                onSubmitted: (_) {
                  if (!_loading && hasChallenge) _verify();
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.m),
                Semantics(
                  liveRegion: true,
                  child: AppNotice(
                    message: _error!,
                    tone: AppNoticeTone.danger,
                    icon: Icons.error_outline,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s + 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: AppColors.action,
                  ),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                    child: Text(
                      session.otpLocked
                          ? 'Ce code n’est plus accepté. Demande un nouveau code.'
                          : expired
                          ? 'Ce code a expiré. Demande un nouveau code.'
                          : validity == null
                          ? 'Code à usage unique : saisis le code reçu ${email ? 'par e-mail' : 'par SMS'}. Il expire après quelques minutes.'
                          : 'Code à usage unique, valable encore ${validity.inMinutes}:${(validity.inSeconds % 60).toString().padLeft(2, '0')}.',
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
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
                  onPressed:
                      (_secondsLeft > 0 && !expired) ||
                          _loading ||
                          session.pendingPhone != _phone ||
                          _phone.isEmpty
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
                              _phone,
                              channel: session.pendingChannel,
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Nouveau code envoyé ${email ? 'par e-mail' : 'par SMS'}.',
                                ),
                              ),
                            );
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
                    _secondsLeft > 0 && !expired
                        ? 'Renvoyer le code dans $_secondsLeft s'
                        : 'Renvoyer le code',
                  ),
                ),
              ),
              TextButton(
                onPressed: _loading ? null : () => context.go(AppRoutes.login),
                child: Text(
                  hasChallenge
                      ? 'Changer de numéro ou d’e-mail'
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
