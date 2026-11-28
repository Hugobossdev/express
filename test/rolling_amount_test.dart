import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/theme.dart';

import 'corrections_ui_test.dart' as visual;

/// Optional frame captures for motion review:
/// `--dart-define=CAPTURE_DIR=<dir>`.
const _dir = String.fromEnvironment('CAPTURE_DIR');

/// The amount as the builder and cart show it.
Widget _amount(int value) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: Alignment.centerLeft,
  child: Text(
    Formatters.price(value),
    maxLines: 1,
    style: lightTheme.textTheme.titleLarge?.copyWith(
      fontSize: 21,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  ),
);

Widget _app(int value, {bool reduce = false, GlobalKey? key}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: lightTheme,
    home: Scaffold(
      body: Center(
        child: RepaintBoundary(
          key: key,
          child: Container(
            width: 220,
            color: AppColors.white,
            padding: const EdgeInsets.all(16),
            child: RollingAmount(value: value, child: _amount(value)),
          ),
        ),
      ),
    ),
  ),
);

Finder _text(int value) => find.text(Formatters.price(value));

/// Vertical offset, in lines, of the roll that carries [value].
double _dy(WidgetTester tester, int value) {
  final roll = find.ancestor(
    of: _text(value),
    matching: find.byType(FractionalTranslation),
  );
  if (roll.evaluate().isEmpty) return 0;
  return tester.widget<FractionalTranslation>(roll.first).translation.dy;
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (_dir.isEmpty) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() => visual.fonts(force: true));

  testWidgets('a higher price rolls in from below, the old one leaves up', (
    tester,
  ) async {
    await tester.pumpWidget(_app(3500));
    await tester.pumpWidget(_app(5000));
    await tester.pump(const Duration(milliseconds: 40));
    expect(_dy(tester, 5000), greaterThan(0));
    expect(_dy(tester, 3500), lessThan(0));
    await tester.pumpAndSettle();
    expect(_text(3500), findsNothing);
    expect(_dy(tester, 5000), 0);
  });

  testWidgets('a lower price rolls in from above', (tester) async {
    await tester.pumpWidget(_app(5000));
    await tester.pumpWidget(_app(3500));
    await tester.pump(const Duration(milliseconds: 40));
    expect(_dy(tester, 3500), lessThan(0));
    expect(_dy(tester, 5000), greaterThan(0));
  });

  testWidgets('both lines stay opaque during the roll', (tester) async {
    await tester.pumpWidget(_app(3500));
    await tester.pumpWidget(_app(5000));
    await tester.pump(const Duration(milliseconds: 40));
    // Only the page's own transitions sit above; none inside the roll.
    expect(
      find.descendant(
        of: find.byType(RollingAmount),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(_text(3500), findsOneWidget);
    expect(_text(5000), findsOneWidget);
  });

  testWidgets('a change mid-roll continues from the current position', (
    tester,
  ) async {
    await tester.pumpWidget(_app(3500));
    await tester.pumpWidget(_app(5000));
    await tester.pump(const Duration(milliseconds: 60));
    final before = _dy(tester, 5000);
    expect(before, greaterThan(0));
    // Back down before the rise has finished (a supplement removed at once).
    await tester.pumpWidget(_app(3500));
    expect(_dy(tester, 5000), closeTo(before, 0.001));
    expect(_dy(tester, 3500), lessThan(0));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_dy(tester, 5000), greaterThan(before));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_text(5000), findsNothing);
    expect(_text(3500), findsOneWidget);
    expect(_dy(tester, 3500), 0);
  });

  testWidgets('A → B → A in quick succession settles on A', (tester) async {
    await tester.pumpWidget(_app(3500));
    await tester.pumpWidget(_app(5000));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(_app(3500));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(_app(5000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_text(5000), findsOneWidget);
    expect(_text(3500), findsNothing);
  });

  testWidgets('reduce motion replaces the value at once', (tester) async {
    await tester.pumpWidget(_app(3500, reduce: true));
    await tester.pumpWidget(_app(5000, reduce: true));
    await tester.pump(const Duration(milliseconds: 1));
    expect(_text(3500), findsNothing);
    expect(_text(5000), findsOneWidget);
    expect(_dy(tester, 5000), 0);
  });

  testWidgets('frames for motion review', (tester) async {
    if (_dir.isEmpty) return;
    final frames = <String, List<String>>{};
    Future<void> step(
      String tag,
      GlobalKey key,
      int to,
      bool reduce,
      List<int> at,
      String name,
    ) async {
      await tester.pumpWidget(_app(to, reduce: reduce, key: key));
      var elapsed = 0;
      for (final ms in at) {
        await tester.pump(Duration(milliseconds: ms - elapsed));
        elapsed = ms;
        final file = '$tag-$name-$ms';
        await _capture(tester, key, file);
        frames.putIfAbsent(tag, () => []).add(file);
      }
    }

    for (final reduce in [false, true]) {
      final key = GlobalKey();
      final tag = reduce ? 'reduced' : 'normal';
      await tester.pumpWidget(_app(3500, reduce: reduce, key: key));
      await tester.pumpAndSettle();
      await _capture(tester, key, '$tag-before');
      await step(tag, key, 5000, reduce, [40, 80, 120, 160, 200, 240], 'up');
      await tester.pumpAndSettle();
      await _capture(tester, key, '$tag-up-settled');
      await step(tag, key, 3500, reduce, [40, 120, 200], 'down');
      await tester.pumpAndSettle();
      await _capture(tester, key, '$tag-down-settled');
      // Interruption: rise, then fall 60 ms into it.
      await step(tag, key, 5000, reduce, [60], 'int-up');
      await step(tag, key, 3500, reduce, [20, 60, 120, 200], 'int-down');
      await tester.pumpAndSettle();
      await _capture(tester, key, '$tag-int-settled');
    }
    // Real file IO must run outside the test's fake clock.
    await tester.runAsync(
      () => File('$_dir/report.json').writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'source': 'flutter widget test, pixelRatio 2, real price child',
          'durationMs': 240,
          'curve': 'easeOutCubic (both lines, one line offset, no fade)',
          'sequence':
              '3500→5000, 5000→3500, then 5000 interrupted at 60 ms by 3500',
          'normal': {'reducedMotion': false, 'frames': frames['normal']},
          'reduced': {'reducedMotion': true, 'frames': frames['reduced']},
        }),
      ),
    );
  });
}
