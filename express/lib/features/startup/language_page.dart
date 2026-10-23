import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_locale.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Only translated languages can be selected, including in demo mode.
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  static const _languages = [
    ('fr', 'Français', 'Disponible'),
    ('en', 'English', 'Traduction indisponible pour le moment'),
    ('ee', 'Ewe', 'Traduction indisponible pour le moment'),
  ];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Langue')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.l),
          children: [
            Text('Langue de l’application', style: t.headlineSmall),
            const SizedBox(height: AppSpacing.s),
            Text(
              'L’interface est disponible en français. Les autres traductions ne sont pas encore disponibles.',
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.l),
            for (final language in _languages)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                child: Semantics(
                  selected: language.$1 == session.languageCode,
                  enabled: AppLocale.supports(language.$1),
                  child: AppCard(
                    onTap: AppLocale.supports(language.$1)
                        ? () => session.setLanguage(language.$1)
                        : null,
                    padding: const EdgeInsets.all(AppSpacing.m),
                    color: language.$1 == session.languageCode
                        ? AppColors.surfaceSoft
                        : AppColors.white,
                    child: Row(
                      children: [
                        Icon(
                          language.$1 == session.languageCode
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: AppLocale.supports(language.$1)
                              ? AppColors.primary
                              : AppColors.secondaryText,
                        ),
                        const SizedBox(width: AppSpacing.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(language.$2, style: t.titleSmall),
                              Text(
                                language.$3,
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
                ),
              ),
            if (session.localPreferencesError != null)
              Text(
                session.localPreferencesError!,
                style: t.bodyMedium?.copyWith(color: AppColors.danger),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppSpacing.m),
        child: ElevatedButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.zone);
            }
          },
          child: Text(context.canPop() ? 'Retour' : 'Continuer en français'),
        ),
      ),
    );
  }
}
