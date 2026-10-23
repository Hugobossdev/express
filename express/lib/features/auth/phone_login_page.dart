import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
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
      context.push('${AppRoutes.otp}?phone=${Uri.encodeComponent(full)}');
    } catch (e) {
      debugPrint('requestOtp failed: $e');
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final signingOut = session.signingOut;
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
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'sms',
                      enabled: AppEnvironment.otpSmsEnabled,
                      label: Text('SMS'),
                      icon: Icon(Icons.sms_outlined),
                    ),
                    ButtonSegment(
                      value: 'email',
                      label: Text('Email'),
                      icon: Icon(Icons.email_outlined),
                    ),
                  ],
                  selected: {_channel},
                  onSelectionChanged: _loading
                      ? null
                      : (values) => setState(() {
                          _channel = values.single;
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
                      labelText: 'Adresse email',
                      hintText: 'vous@exemple.com',
                    ),
                    validator: (value) =>
                        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch((value ?? '').trim())
                        ? null
                        : 'Indique une adresse email valide',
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
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(12),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Numéro de téléphone',
                            hintText: '07 00 00 00 00',
                          ),
                          validator: (v) {
                            final value = (v ?? '').trim();
                            if (value.isEmpty) return 'Numéro requis';
                            if (value.length < 8) return 'Numéro trop court';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.m),
                  AppNotice(
                    message: _error!,
                    tone: AppNoticeTone.danger,
                    icon: Icons.wifi_off,
                  ),
                ],
                const SizedBox(height: AppSpacing.l),
                if (AppEnvironment.useDemoData)
                  const AppNotice(
                    title: 'Mode démonstration',
                    message: 'Aucun message n\'est réellement envoyé. Le code de vérification à saisir est 000000.',
                    tone: AppNoticeTone.warning,
                    icon: Icons.science_outlined,
                  )
                else
                  AppNotice(
                    title: _channel == 'email'
                        ? 'Vérification par email'
                        : 'Vérification par SMS',
                    message: _channel == 'email'
                        ? 'Un code à usage unique sera envoyé à cette adresse.'
                        : 'Un code à usage unique sera envoyé à ce numéro.',
                    tone: AppNoticeTone.info,
                    icon: Icons.sms_outlined,
                  ),
                const SizedBox(height: AppSpacing.l),
                ElevatedButton(
                  onPressed: _loading || signingOut ? null : _submit,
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
                if (session.signOutError != null) ...[
                  Text(session.signOutError!),
                  TextButton(
                    onPressed: signingOut ? null : session.signOut,
                    child: const Text('Réessayer la déconnexion'),
                  ),
                ],
                if (signingOut)
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.s),
                    child: Text('Déconnexion en cours…'),
                  ),
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.s),
                  child: Text(
                    'À la connexion, ton panier enregistré est chargé. Les articles ajoutés sans compte ne sont pas transférés.',
                  ),
                ),
                const SizedBox(height: AppSpacing.s + 4),
                OutlinedButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: const Text('Continuer sans compte'),
                ),
                const SizedBox(height: AppSpacing.l),
                Center(
                  child: Text(
                    AppEnvironment.useDemoData
                        ? 'En continuant, tu acceptes les conditions d\'utilisation de démonstration.'
                        : 'En continuant, tu acceptes les conditions d\'utilisation de MIADOUNOU.',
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
    icon: const Icon(Icons.arrow_back),
    onPressed: () =>
        context.canPop() ? context.pop() : context.go(AppRoutes.home),
  );
}
