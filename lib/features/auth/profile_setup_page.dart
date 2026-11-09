import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../core/validation/form_validators.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../theme.dart';

/// EX-06 Inscription / profil
class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: context.read<SessionController>().user?.fullName ?? '',
  );
  late final TextEditingController _email = TextEditingController(
    text: context.read<SessionController>().user?.email ?? '',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<SessionController>().updateProfile(
        fullName: _name.text.trim(),
      );
      if (!mounted) return;
      context.go(context.read<SessionController>().takeReturnLocation());
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final session = context.watch<SessionController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Ton profil')),
      body: SafeArea(
        child: !session.isAuthenticated
            ? Center(
                child: ElevatedButton(
                  onPressed: () => context.go(AppRoutes.login),
                  child: const Text('Vérifier mon compte'),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.l),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Presque terminé', style: t.headlineSmall),
                      const SizedBox(height: AppSpacing.s),
                      Text(
                        'Ces informations servent à préparer et livrer tes commandes.',
                        style: t.bodyMedium?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.l),
                      TextFormField(
                        controller: _name,
                        maxLength: 100,
                        enabled: !_saving,
                        autofillHints: const [AutofillHints.name],
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nom complet',
                          hintText: 'Ex. Awa Koné',
                        ),
                        validator: (v) => FormValidators.text(
                          v,
                          label: 'Nom',
                          min: 2,
                          max: 100,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.m),
                      if (session.user?.phone.isNotEmpty ?? false)
                        TextFormField(
                          initialValue: session.user?.phone,
                          enabled: false,
                          decoration: const InputDecoration(
                            labelText: 'Téléphone vérifié',
                          ),
                        ),
                      const SizedBox(height: AppSpacing.m),
                      if (session.user?.email?.isNotEmpty ?? false)
                        TextFormField(
                          controller: _email,
                          readOnly: true,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email vérifié',
                          ),
                          validator: (v) {
                            final value = (v ?? '').trim();
                            if (value.isEmpty) return null;
                            final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(value);
                            return ok ? null : 'Format d\'e-mail invalide';
                          },
                        ),
                      const SizedBox(height: AppSpacing.l),
                      if (_error != null)
                        AppNotice(
                          message: _error!,
                          tone: AppNoticeTone.danger,
                          icon: Icons.error_outline,
                        ),
                      if (AppEnvironment.useDemoData)
                        const DemoDataBadge(
                          label: 'Profil stocké localement (démo)',
                        ),
                      const SizedBox(height: AppSpacing.l),
                      ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Enregistrer et continuer'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
