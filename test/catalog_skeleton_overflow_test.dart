import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';

void main() {
  testWidgets('the loading skeleton never overflows a short space', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox(height: 200, child: CatalogSkeleton())),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('inside a list the skeleton keeps its natural height', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: const [CatalogSkeleton(itemCount: 2)]),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(CatalogSkeleton)).height,
      greaterThan(200),
    );
  });
}
