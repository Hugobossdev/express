import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/features/startup/onboarding_page.dart';
import 'package:miadounou/theme.dart';

void main() {
  testWidgets(
    'onboarding handles small viewports and resize without overflow',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in [
        const Size(390, 844),
        const Size(320, 480),
        const Size(240, 200),
        const Size(1, 138),
        const Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(theme: lightTheme, home: const OnboardingPage()),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'viewport $size');
      }
      tester.view.physicalSize = const Size(320, 480);
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const OnboardingPage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
