import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miadounou/core/config/app_locale.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/repositories/session_storage.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/startup/language_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

SessionController session({SessionPreferencesStore? store}) =>
    SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
      localPreferences: store,
    );
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'unsupported persisted language migrates without losing device preferences',
    () async {
      final store = SessionPreferencesStore('locale-test');
      await store.write('device', {
        'languageCode': 'en',
        'onboardingDone': true,
        'other': 'retained',
      });
      final s = session(store: store);
      await s.initialize();
      expect(s.languageCode, 'fr');
      expect(s.onboardingDone, true);
      expect(await store.read('device'), {
        'languageCode': 'fr',
        'onboardingDone': true,
        'other': 'retained',
      });
    },
  );
  test('unsupported selections cannot claim an untranslated interface', () {
    final s = session();
    for (final code in ['en', 'ee', 'unknown']) {
      s.setLanguage(code);
      expect(s.languageCode, 'fr');
    }
    expect(AppLocale.normalize(null), 'fr');
    expect(AppLocale.normalize(42), 'fr');
    expect(AppLocale.supportedLocales, [const Locale('fr')]);
  });
  testWidgets(
    'Material controls use French even when device locale is English',
    (tester) async {
      tester.binding.platformDispatcher.localeTestValue = const Locale(
        'en',
        'US',
      );
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
      String? cancel;
      Locale? locale;
      await tester.pumpWidget(
        MaterialApp(
          locale: AppLocale.locale,
          supportedLocales: AppLocale.supportedLocales,
          localizationsDelegates: AppLocale.delegates,
          home: Builder(
            builder: (context) {
              cancel = MaterialLocalizations.of(context).cancelButtonLabel;
              locale = Localizations.localeOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(cancel, 'Annuler');
      expect(locale?.languageCode, 'fr');
    },
  );
  for (final fromAccount in [true, false]) {
    testWidgets(
      'language page ${fromAccount ? 'returns to account' : 'continues onboarding'} and fits enlarged text',
      (tester) async {
        tester.view.physicalSize = const Size(340, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final s = session();
        final router = GoRouter(
          initialLocation: fromAccount ? '/' : AppRoutes.language,
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: TextButton(
                  onPressed: () => context.push(AppRoutes.language),
                  child: const Text('Compte langues'),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.language,
              builder: (_, _) => const LanguagePage(),
            ),
            GoRoute(
              path: AppRoutes.zone,
              builder: (_, _) => const Scaffold(body: Text('Zone cible')),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: s,
            child: MaterialApp.router(
              theme: lightTheme,
              routerConfig: router,
              locale: AppLocale.locale,
              supportedLocales: AppLocale.supportedLocales,
              localizationsDelegates: AppLocale.delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (fromAccount) {
          await tester.tap(find.text('Compte langues'));
          await tester.pumpAndSettle();
        }
        await tester.scrollUntilVisible(
          find.text('English'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        expect(s.languageCode, 'fr');
        expect(find.text('Traductions de démonstration'), findsNothing);
        await tester.tap(
          find.text(fromAccount ? 'Retour' : 'Continuer en français'),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(fromAccount ? 'Compte langues' : 'Zone cible'),
          findsOneWidget,
        );
      },
    );
  }
}
