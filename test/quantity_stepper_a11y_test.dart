import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';

void main() {
  testWidgets('quantity buttons are named and at least 44 px', (tester) async {
    final handle = tester.ensureSemantics();
    var value = 2;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: QuantityStepper(value: value, onChanged: (v) => value = v),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Augmenter la quantité'), findsOneWidget);
    expect(find.bySemanticsLabel('Diminuer la quantité'), findsOneWidget);

    final plus = tester.getSize(find.byType(InkResponse).last);
    expect(plus.width, greaterThanOrEqualTo(48));
    expect(plus.height, greaterThanOrEqualTo(48));

    await tester.tap(find.bySemanticsLabel('Augmenter la quantité'));
    expect(value, 3);
    handle.dispose();
  });

  testWidgets('minimum quantity disables decrease instead of deleting', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final changes = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: QuantityStepper(value: 1, onChanged: changes.add)),
      ),
    );
    expect(find.bySemanticsLabel("Retirer l'article"), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Diminuer la quantité')),
      isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
    );
    await tester.tap(find.bySemanticsLabel('Diminuer la quantité'));
    expect(changes, isEmpty);
    expect(find.bySemanticsLabel('Quantité : 1'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('without onChanged both buttons are disabled', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: QuantityStepper(value: 2, onChanged: null)),
        ),
      ),
    );
    for (final label in ['Augmenter la quantité', 'Diminuer la quantité']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
        reason: label,
      );
    }
    handle.dispose();
  });
}
