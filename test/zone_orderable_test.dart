import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fixtures/demo_catalog.dart';
import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/home/home_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

/// Demo zones carry no kitchen: served ones get one here, unserved stay so.
final zones = [
  for (final z in DemoCatalog.zones)
    DeliveryZone(
      kitchenId: z.served ? 'kitchen_1' : null,
      id: z.id,
      name: z.name,
      city: z.city,
      served: z.served,
      deliveryFee: z.deliveryFee,
      etaMinutes: z.etaMinutes,
    ),
];

class _Zones extends MockDeliveryRepository {
  _Zones(this.list);
  final List<DeliveryZone> list;
  @override
  Future<List<DeliveryZone>> fetchZones() async => list;
}

SessionController sessionWith(List<DeliveryZone> list) =>
    SessionController(auth: MockAuthRepository(), delivery: _Zones(list));

Widget providers(SessionController session, Widget child) => MultiProvider(
  providers: [
    ChangeNotifierProvider(
      create: (_) => CatalogController(MockCatalogRepository()),
    ),
    ChangeNotifierProvider(
      create: (_) => CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      ),
    ),
    ChangeNotifierProvider.value(value: session),
  ],
  child: child,
);

Future<SessionController> mountZonePage(
  WidgetTester tester,
  List<DeliveryZone> list,
) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session = sessionWith(list);
  await session.loadZones();
  final router = AppRouter.createRouter(initialLocation: AppRoutes.zone);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    providers(
      session,
      MaterialApp.router(theme: lightTheme, routerConfig: router),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  return session;
}

void main() {
  test('served zone without kitchen is not orderable', () {
    const z = DeliveryZone(
      id: 'a',
      name: 'A',
      city: 'Abidjan',
      served: true,
      deliveryFee: 0,
      etaMinutes: 0,
    );
    expect(z.orderable, isFalse);
    expect(
      zones.firstWhere((z) => z.id == 'zone_bingerville').orderable,
      isFalse,
    );
    expect(zones.firstWhere((z) => z.id == 'zone_cocody').orderable, isTrue);
  });

  test('loadZones falls back on first orderable zone', () async {
    final s = sessionWith([
      zones.firstWhere((z) => z.id == 'zone_bingerville'),
      zones.firstWhere((z) => z.id == 'zone_cocody'),
    ]);
    await s.loadZones();
    expect(s.zone.id, 'zone_cocody');
  });

  testWidgets('unserved zone shows Bientôt disponible and cannot be selected', (
    tester,
  ) async {
    final session = await mountZonePage(tester, zones);
    // Bingerville and Grand-Bassam
    expect(find.text('Bientôt disponible'), findsNWidgets(2));
    expect(find.textContaining('non desservie'), findsNothing);
    await tester.tap(find.textContaining('Bingerville'));
    await tester.pump();
    await tester.tap(find.text('Valider ma zone'));
    await tester.pumpAndSettle();
    expect(session.zone.id, isNot('zone_bingerville'));
    expect(session.zone.orderable, isTrue);
  });

  testWidgets('no orderable zone disables validation', (tester) async {
    await mountZonePage(tester, zones.where((z) => !z.served).toList());
    expect(
      find.text("Aucune zone n'est encore desservie. Reviens bientôt."),
      findsOneWidget,
    );
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Valider ma zone'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('zone sheet ignores unserved zone', (tester) async {
    final session = sessionWith(zones);
    await session.loadZones();
    await tester.pumpWidget(
      providers(
        session,
        MaterialApp(
          theme: lightTheme,
          home: const Scaffold(body: ZoneSwitchSheet()),
        ),
      ),
    );
    final before = session.zone.id;
    // The sheet list is capped at 320 px: Grand-Bassam is off screen.
    expect(find.text('Bientôt disponible'), findsWidgets);
    await tester.tap(find.text('Bingerville'));
    await tester.pump();
    expect(session.zone.id, before);
  });
}
