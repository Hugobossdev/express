// Captures de « Compose ton plat », à la demande :
// flutter test --dart-define=CAPTURE_COMPOSE=<dossier> test/compose_plate_capture_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'compose_plate_ui_test.dart' as ui_test;
import 'corrections_ui_test.dart' as visual;
import 'fixtures/compose_plate.dart';

const _dir = String.fromEnvironment('CAPTURE_COMPOSE');

Future<void> _shoot(WidgetTester t, String name) async {
  // Twice: the first decode of a photo lands after the first pass.
  for (var pass = 0; pass < 2; pass++) {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pumpAndSettle();
  }
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(ui_test.screenKey),
  );
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  if (_dir.isEmpty) {
    test('captures à la demande', () {}, skip: true);
    return;
  }
  setUpAll(() => visual.fonts(force: true));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Photos de test déjà présentes dans l'application, jamais du catalogue.
  final photos = plateProduct((j) {
    for (final (id, photo) in [
      ('alloco', 'fried-plantain.jpg'),
      ('poulet', 'grilled-chicken-skewers.jpg'),
      ('poisson', 'grilled-fish.jpg'),
      ('crudites', 'fresh-vegetable-salad-bowl.jpg'),
    ]) {
      optionJson(j, id)['imageUrl'] = 'assets/images/$photo';
    }
  });
  for (final width in [320.0, 390.0, 430.0]) {
    testWidgets('captures ${width.toInt()}', (t) async {
      await ui_test.pumpApp(t, width: width);
      final b = ui_test.builderOf(t)
        ..compose({...plateChoices, 'oeuf': 2, 'arachide': 1});
      await _shoot(t, '${width.toInt()}-1-base-sans-photo');
      b.goTo(b.totalSteps - 1);
      await _shoot(t, '${width.toInt()}-3-recapitulatif');
      await t.pumpWidget(const SizedBox());
      await ui_test.pumpApp(t, width: width, product: photos);
      ui_test.builderOf(t)
        ..compose({...plateChoices, 'oeuf': 2, 'arachide': 1})
        ..goTo(1);
      await _shoot(t, '${width.toInt()}-2-proteine-photos');
      await t.pumpWidget(const SizedBox());
      await ui_test.pumpApp(
        t,
        width: width,
        location: '/budget',
        budget: (_) => ui_test.budgetAnswer(
          suggestions: [
            ui_test.suggestionJson(ui_test.plateLine(plateChoices)),
          ],
        ),
      );
      await t.enterText(find.byType(TextField).first, '2500');
      await ui_test.tapOn(t, find.text('Trouver mes assiettes'));
      await _shoot(t, '${width.toInt()}-4-budget');
    });
  }
}
