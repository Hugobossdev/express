import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// EX-03 Langue
class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key, this.fromSettings = false});
  final bool fromSettings;

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  late String _code = context.read<SessionController>().languageCode;

  static const List<(String, String, String)> _langs = [
    ('fr', 'Français', 'Langue par défaut de l\'application'),
    ('en', 'English', 'Bientôt disponible'),
    ('ee', 'Ewe', 'Bientôt disponible'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        leading: widget.fromSettings
            ? const AppBackButton(fallback: AppRoutes.account)
            : null,
        title: const Text('Langue'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choisis ta langue', style: t.headlineSmall),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Le français est disponible. Les autres langues seront proposées ultérieurement.',
                style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(height: AppSpacing.l),
              ..._langs.map((l) {
                final selected = _code == l.$1;
                final enabled = l.$1 == 'fr';
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                  child: AppCard(
                    onTap: enabled ? () => setState(() => _code = l.$1) : null,
                    padding: const EdgeInsets.all(AppSpacing.m),
                    color: selected ? AppColors.surfaceSoft : AppColors.white,
                    child: Row(
                      children: [
                        Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: enabled
                              ? (selected
                                    ? AppColors.primary
                                    : AppColors.secondaryText)
                              : AppColors.border,
                        ),
                        const SizedBox(width: AppSpacing.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.$2, style: t.titleSmall),
                              Text(
                                l.$3,
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const Spacer(),
              const DemoDataBadge(label: 'Traductions de démonstration'),
              const SizedBox(height: AppSpacing.m),
              ElevatedButton(
                onPressed: () {
                  context.read<SessionController>().setLanguage(_code);
                  if (widget.fromSettings) {
                    context.canPop()
                        ? context.pop()
                        : context.go(AppRoutes.account);
                  } else {
                    context.go(AppRoutes.zone);
                  }
                },
                child: Text(widget.fromSettings ? 'Enregistrer' : 'Continuer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
