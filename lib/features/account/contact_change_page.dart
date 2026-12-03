import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/repositories/http_api_client.dart';
import '../../core/state/session_controller.dart';
import '../../core/validation/form_validators.dart';
import '../../core/validation/user_error_message.dart';
import '../../nav.dart';
import '../../shared/widgets/app_back_button.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../theme.dart';

/// Changes the account's phone ([email] false) or e-mail: a code is sent to
/// the NEW contact and the change is saved only once that code is confirmed.
class ContactChangePage extends StatefulWidget {
  const ContactChangePage({super.key, required this.email});

  final bool email;

  @override
  State<ContactChangePage> createState() => _ContactChangePageState();
}

class _ContactChangePageState extends State<ContactChangePage> {
  final _formKey = GlobalKey<FormState>();
  final _contact = TextEditingController();
  final _code = TextEditingController();
  String _dialCode = '+225';
  String? _sentTo;
  DateTime? _expiresAt;
  int _failures = 0;
  int _resendIn = 0;
  bool _busy = false;
  String? _error;
  Timer? _clock;

  /// Mirrors the server: 5 tries per code.
  bool get _locked => _failures >= SessionController.otpMaxAttempts;
  bool get _expired =>
      _expiresAt != null && !_expiresAt!.isAfter(DateTime.now());

  @override
  void dispose() {
    _clock?.cancel();
    _contact.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _destination => widget.email
      ? _contact.text.trim().toLowerCase()
      : '$_dialCode${_contact.text.trim()}';

  Future<void> _send() async {
    if (_busy) return;
    if (_sentTo == null && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final destination = _sentTo ?? _destination;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final validity = await context
          .read<SessionController>()
          .requestContactChange(destination, widget.email ? 'email' : 'sms');
      if (!mounted) return;
      _clock?.cancel();
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _resendIn = _resendIn > 0 ? _resendIn - 1 : 0);
        }
      });
      setState(() {
        _sentTo = destination;
        _expiresAt = validity == null ? null : DateTime.now().add(validity);
        _failures = 0;
        _resendIn = 30;
        _code.clear();
      });
    } catch (e) {
      if (mounted) setState(() => _error = userErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    if (_busy || _locked || _expired) return;
    if (code.length != 6) {
      setState(() => _error = 'Saisis les 6 chiffres du code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<SessionController>().confirmContactChange(code);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.email ? 'E-mail mis à jour.' : 'Téléphone mis à jour.',
          ),
        ),
      );
      context.canPop() ? context.pop() : context.go(AppRoutes.profile);
    } catch (e) {
      if (!mounted) return;
      final wrongCode = e is ApiException && e.code == 'OTP_INVALID';
      setState(() {
        if (wrongCode) _failures++;
        final left = SessionController.otpMaxAttempts - _failures;
        _error = !wrongCode
            ? userErrorMessage(e)
            : left <= 0
            ? 'Trop d’essais pour ce code. Demande un nouveau code.'
            : 'Code incorrect ou expiré. Encore $left essai${left > 1 ? 's' : ''}.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final label = widget.email ? 'e-mail' : 'numéro';
    final sentTo = _sentTo;
    final left = _expiresAt?.difference(DateTime.now());
    final waiting = _resendIn > 0 && !_locked && !_expired;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.profile),
        title: Text(widget.email ? 'Changer d’e-mail' : 'Changer de numéro'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  sentTo == null
                      ? 'Saisis ton nouvel $label. Nous y enverrons un code : le changement n’est enregistré qu’après sa saisie.'
                      : 'Code envoyé ${widget.email ? 'à' : 'au'} $sentTo.',
                  style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
                ),
                const SizedBox(height: AppSpacing.l),
                if (sentTo == null)
                  widget.email
                      ? TextFormField(
                          key: const ValueKey('contact-email'),
                          controller: _contact,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          maxLength: 254,
                          decoration: const InputDecoration(
                            labelText: 'Nouvel e-mail',
                            counterText: '',
                          ),
                          validator: FormValidators.email,
                          onFieldSubmitted: (_) => _send(),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 104,
                              child: DropdownButtonFormField<String>(
                                initialValue: _dialCode,
                                // Large text must ellipsize, not overflow.
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Indicatif',
                                ),
                                items: [
                                  for (final code in const [
                                    '+225',
                                    '+228',
                                    '+229',
                                  ])
                                    DropdownMenuItem(
                                      value: code,
                                      child: Text(code),
                                    ),
                                ],
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(() => _dialCode = v!),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s),
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey('contact-phone'),
                                controller: _contact,
                                enabled: !_busy,
                                keyboardType: TextInputType.phone,
                                autofillHints: const [
                                  AutofillHints.telephoneNumberNational,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Nouveau numéro',
                                ),
                                validator: (v) =>
                                    FormValidators.phone(v, _dialCode),
                                onFieldSubmitted: (_) => _send(),
                              ),
                            ),
                          ],
                        )
                else
                  TextField(
                    key: const ValueKey('contact-code'),
                    controller: _code,
                    enabled: !_busy && !_locked && !_expired,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: t.headlineMedium?.copyWith(letterSpacing: 12),
                    decoration: const InputDecoration(
                      counterText: '',
                      labelText: 'Code à 6 chiffres',
                      floatingLabelAlignment: FloatingLabelAlignment.center,
                    ),
                    onChanged: (v) {
                      setState(() => _error = null);
                      if (v.length == 6) _confirm();
                    },
                  ),
                if (sentTo != null && left != null) ...[
                  const SizedBox(height: AppSpacing.s),
                  Text(
                    _expired
                        ? 'Ce code a expiré. Demande un nouveau code.'
                        : 'Valable encore ${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}.',
                    style: t.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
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
                const SizedBox(height: AppSpacing.l),
                ElevatedButton(
                  onPressed: _busy || (sentTo != null && (_locked || _expired))
                      ? null
                      : sentTo == null
                      ? _send
                      : _confirm,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(sentTo == null ? 'Recevoir le code' : 'Confirmer'),
                ),
                if (sentTo != null) ...[
                  const SizedBox(height: AppSpacing.s),
                  TextButton(
                    onPressed: _busy || waiting ? null : _send,
                    child: Text(
                      waiting
                          ? 'Renvoyer le code dans $_resendIn s'
                          : 'Renvoyer le code',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _sentTo = null;
                            _error = null;
                            _clock?.cancel();
                          }),
                    child: Text('Saisir un autre $label'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
