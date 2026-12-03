import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../core/validation/form_validators.dart';
import '../../core/validation/auth_error_message.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../shared/widgets/motion.dart';
import '../../theme.dart';

/// EX-05 Connexion par téléphone
class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key});

  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  String _channel = 'email';
  String _dialCode = '+225';
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final full = _channel == 'email'
          ? _email.text.trim().toLowerCase()
          : '$_dialCode${_phone.text.trim()}';
      await context.read<SessionController>().requestOtp(
        full,
        channel: _channel,
      );
      if (!mounted) return;
      context.push(AppRoutes.otp);
    } catch (e) {
      // The cause may carry the contact detail; keep it out of release logs.
      if (kDebugMode) debugPrint('requestOtp failed: $e');
      if (mounted) {
        setState(
          () => _error = authErrorMessage(
            e,
            fallback: 'Impossible d’envoyer le code. Vérifie tes coordonnées et réessaie.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(leading: const _BackButtonOrHome()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandLogo(size: 52, showTagline: false),
                const SizedBox(height: AppSpacing.xl),
                Text('Créer un compte ou se connecter', style: t.headlineSmall),
                const SizedBox(height: AppSpacing.s),
                Text(
                  'Choisis comment recevoir ton code de vérification.',
                  style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
                ),
                const SizedBox(height: AppSpacing.l),
                _ChannelSwitch(
                  selected: _channel,
                  smsEnabled: AppEnvironment.otpSmsEnabled,
                  onSelected: _loading
                      ? null
                      : (value) => setState(() {
                          _channel = value;
                          _error = null;
                        }),
                ),
                const SizedBox(height: AppSpacing.l),
                if (_channel == 'email')
                  TextFormField(
                    key: const ValueKey('email-login'),
                    controller: _email,
                    enabled: !_loading,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Adresse e-mail',
                      hintText: 'prenom@exemple.com',
                    ),
                    maxLength: 254,
                    buildCounter: (
                      _, {
                      required currentLength,
                      required isFocused,
                      required maxLength,
                    }) => null,
                    validator: FormValidators.email,
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 128,
                        child: DropdownButtonFormField<String>(
                          initialValue: _dialCode,
                          decoration: const InputDecoration(
                            labelText: 'Indicatif',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: '+225',
                              child: Text('+225'),
                            ),
                            DropdownMenuItem(
                              value: '+228',
                              child: Text('+228'),
                            ),
                            DropdownMenuItem(
                              value: '+229',
                              child: Text('+229'),
                            ),
                            DropdownMenuItem(
                              value: '+233',
                              child: Text('+233'),
                            ),
                          ],
                          onChanged: _loading
                              ? null
                              : (v) => setState(() => _dialCode = v ?? '+225'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s + 4),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('phone-login'),
                          enabled: !_loading,
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [
                            AutofillHints.telephoneNumberNational,
                          ],
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(12),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Numéro de téléphone',
                            hintText: '07 00 00 00 00',
                          ),
                          validator: (v) => FormValidators.phone(v, _dialCode),
                        ),
                      ),
                    ],
                  ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.m),
                  AppNotice(
                    message: _error!,
                    tone: AppNoticeTone.danger,
                    icon: Icons.error_outline,
                  ),
                ],
                if (_error == null) ...[
                  const SizedBox(height: AppSpacing.s + 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _channel == 'email'
                            ? Icons.mark_email_read_outlined
                            : Icons.sms_outlined,
                        size: 18,
                        color: AppColors.action,
                      ),
                      const SizedBox(width: AppSpacing.s),
                      Expanded(
                        child: Text(
                          _channel == 'email'
                              ? 'Un code à usage unique sera envoyé à cette adresse.'
                              : 'Un code à usage unique sera envoyé à ce numéro.',
                          style: t.bodySmall?.copyWith(
                            color: AppColors.secondaryText,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.l),
                ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Recevoir le code'),
                ),
                const SizedBox(height: AppSpacing.s + 4),
                OutlinedButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: const Text('Continuer sans compte'),
                ),
                const SizedBox(height: AppSpacing.l),
                Center(
                  child: Text(
                    'En continuant, tu acceptes les conditions d\'utilisation de Miadounou.',
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButtonOrHome extends StatelessWidget {
  const _BackButtonOrHome();

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Retour',
    icon: Icon(Icons.adaptive.arrow_back),
    onPressed: () =>
        context.canPop() ? context.pop() : context.go(AppRoutes.home),
  );
}

/// SMS or email, as two halves of one control. The current half sits on a
/// white thumb with a bolder label, so colour is not the only cue.
class _ChannelSwitch extends StatelessWidget {
  const _ChannelSwitch({
    required this.selected,
    required this.smsEnabled,
    required this.onSelected,
  });
  final String selected;
  final bool smsEnabled;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.surfaceSoft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      children: [
        Expanded(child: _segment(context, 'sms', 'SMS', Icons.sms_outlined)),
        Expanded(
          child: _segment(context, 'email', 'E-mail', Icons.email_outlined),
        ),
      ],
    ),
  );

  Widget _segment(
    BuildContext context,
    String value,
    String label,
    IconData icon,
  ) {
    final current = selected == value;
    final enabled = onSelected != null && (value != 'sms' || smsEnabled);
    // Bold white label on deep orange: large text (3.8:1 >= 3:1).
    final color = current ? Colors.white : AppColors.ink;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: current,
      enabled: enabled,
      child: Opacity(
        opacity: value == 'sms' && !smsEnabled ? 0.45 : 1,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppMotion.fast,
          curve: AppMotion.enter,
          decoration: BoxDecoration(
            color: current ? AppColors.primaryDeep : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: current ? AppShadows.soft : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: enabled && !current ? () => onSelected!(value) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: AppSpacing.s),
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: color,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
