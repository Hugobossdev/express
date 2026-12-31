import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/availability.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/checkout/checkout_page.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';

import 'fixtures/mock_repositories.dart';
import 'fixtures/slots.dart';
import 'slot_availability_test.dart' show SlotPricing;

/// Réponses par jour ; un jour absent échoue comme un réseau coupé.
class _Days extends SlotPricing {
  _Days(this.first, [this.days = const {}]);
  DeliveryAvailability? first;
  final Map<String, DeliveryAvailability> days;
  final asked = <String?>[];
  @override
  Future<DeliveryAvailability> availability({
    required List<CartItem> items,
    required String addressId,
    String? date,
    DateTime? requestedTime,
    String? couponCode,
  }) async {
    asked.add(date);
    final answer = date == null ? first : days[date];
    if (answer == null) throw const ApiException('Réseau indisponible.');
    return answer;
  }
}

Future<CartController> _open(WidgetTester tester, _Days pricing) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  );
  final repo = MockCartRepository();
  final cart = CartController(cart: repo, pricing: pricing);
  addTearDown(session.dispose);
  await tester.runAsync(() async {
    await session.loadZones();
    await session.loadAddresses();
    await repo.save([slotCartItem()]);
    await cart.init();
  });
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        // L’écran libère le panier, donc la minuterie du devis, avant le contrôle de Flutter 3.47.
        ChangeNotifierProvider(create: (_) => cart),
        ChangeNotifierProvider.value(value: session),
      ],
      child: MaterialApp(
        theme: lightTheme,
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const CheckoutPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cart;
}

Finder chip(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip));

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

bool payable(WidgetTester tester) =>
    tester
        .widget<ElevatedButton>(
          find.ancestor(
            of: find.text('Choisir le paiement'),
            matching: find.byType(ElevatedButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  testWidgets(
    'les heures sont celles de la cuisine et la plage part au devis',
    (tester) async {
      // 13:00 à la cuisine : l’instant est donné pour une cuisine à UTC-9.
      final slot = DeliverySlot(
        startsAt: DateTime.utc(2026, 12, 29, 22),
        date: '2026-12-29',
        startTime: '13:00',
        endTime: '13:30',
      );
      final pricing = _Days(
        DeliveryAvailability(
          today: '2026-12-29',
          date: '2026-12-29',
          minDate: '2026-12-29',
          maxDate: '2027-01-10',
          asapTime: '12:50',
          slots: [slot],
        ),
      );
      final cart = await _open(tester, pricing);
      expect(find.text('Arrivée vers 12:50'), findsOneWidget);
      expect(payable(tester), true);
      await tap(tester, find.text('Choisir un créneau'));
      expect(find.text('Aujourd’hui, mardi 29 décembre'), findsOneWidget);
      // Rien n’est choisi : payer maintenant commanderait « dès que possible ».
      expect(payable(tester), false);
      expect(find.text('Choisis un créneau de livraison.'), findsOneWidget);
      await tap(tester, chip('13:00 – 13:30'));
      expect(cart.requestedTime, DateTime.utc(2026, 12, 29, 22));
      expect(pricing.quotedTimes.last, DateTime.utc(2026, 12, 29, 22));
      expect(payable(tester), true);
      await tap(tester, find.text('Dès que possible'));
      expect(cart.slot, isNull);
      expect(payable(tester), true);
    },
  );

  testWidgets('plage pleine annoncée et non sélectionnable', (tester) async {
    final cart = await _open(tester, _Days(slotAvailability(full: {'13:00'})));
    await tap(tester, find.text('Choisir un créneau'));
    expect(
      find.descendant(
        of: chip('13:00 – 13:30'),
        matching: find.text('Complet'),
      ),
      findsOneWidget,
    );
    await tap(tester, chip('13:00 – 13:30'));
    expect(cart.slot, isNull);
    await tap(tester, chip('13:30 – 14:00'));
    expect(cart.slot!.startTime, '13:30');
  });

  testWidgets('« Dès que possible » impossible : raison et plages ouvertes', (
    tester,
  ) async {
    final cart = await _open(
      tester,
      _Days(slotAvailability(asapReason: 'KITCHEN_CLOSED')),
    );
    expect(find.text('Cuisine fermée pour le moment'), findsOneWidget);
    expect(chip('13:00 – 13:30'), findsOneWidget);
    expect(payable(tester), false);
    await tap(tester, chip('13:00 – 13:30'));
    await tap(tester, find.text('Dès que possible'));
    expect(cart.slot, isNotNull);
    expect(payable(tester), true);
  });

  testWidgets('jour complet : bouton vers le prochain jour libre', (
    tester,
  ) async {
    final pricing = _Days(
      slotAvailability(
        full: {'13:00', '13:30', '14:00'},
        nextDate: '2026-12-31',
      ),
      {
        '2026-12-31': slotAvailability(date: '2026-12-31'),
        '2026-12-30': slotAvailability(date: '2026-12-30', slots: const []),
      },
    );
    await _open(tester, pricing);
    await tap(tester, find.text('Choisir un créneau'));
    expect(find.text('Tout est complet ce jour-là.'), findsOneWidget);
    await tap(tester, find.text('Voir : Jeudi 31 décembre'));
    expect(find.text('Jeudi 31 décembre'), findsOneWidget);
    expect(chip('13:00 – 13:30'), findsOneWidget);
    await tap(tester, find.byTooltip('Jour précédent'));
    expect(pricing.asked.last, '2026-12-30');
    expect(find.text('Pas de livraison ce jour-là.'), findsOneWidget);
  });

  testWidgets('les flèches et le calendrier s’arrêtent aux dates du serveur', (
    tester,
  ) async {
    await _open(tester, _Days(slotAvailability()));
    await tap(tester, find.text('Choisir un créneau'));
    final previous = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.chevron_left),
        matching: find.byType(IconButton),
      ),
    );
    expect(previous.onPressed, isNull);
    await tap(tester, find.text('Aujourd’hui, mardi 29 décembre'));
    final dialog = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(dialog.initialDate, DateTime(2026, 12, 29));
    expect(dialog.firstDate, DateTime(2026, 12, 29));
    expect(dialog.lastDate, DateTime(2027, 6, 27));
  });

  testWidgets('plages relues à l’ouverture, au retour et au devis expiré', (
    tester,
  ) async {
    final pricing = _Days(slotAvailability(asapReason: 'KITCHEN_CLOSED'));
    await _open(tester, pricing);
    expect(find.text('Cuisine fermée pour le moment'), findsOneWidget);
    pricing.first = slotAvailability(slots: ['13:30', '14:00']);
    unawaited(
      Navigator.of(tester.element(find.byType(CheckoutPage)))
          .push(MaterialPageRoute<void>(builder: (_) => const CheckoutPage())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cuisine fermée pour le moment'), findsNothing);
    expect(find.text('Arrivée vers 12:50'), findsOneWidget);
    await tap(tester, find.text('Choisir un créneau'));
    await tap(tester, chip('13:30 – 14:00'));
    pricing.first = slotAvailability(slots: ['14:00']);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(chip('13:30 – 14:00'), findsNothing);
    pricing.first = slotAvailability(slots: ['14:30']);
    await tester.pump(const Duration(minutes: 11));
    await tester.pumpAndSettle();
    expect(chip('14:30 – 15:00'), findsOneWidget);
  });

  testWidgets('erreur de lecture : message et nouvel essai', (tester) async {
    final pricing = _Days(null);
    await _open(tester, pricing);
    expect(find.text('Réseau indisponible.'), findsOneWidget);
    expect(pricing.asked, hasLength(1));
    pricing.first = slotAvailability();
    await tap(tester, find.text('Réessayer'));
    expect(find.text('Réseau indisponible.'), findsNothing);
    expect(find.text('Arrivée vers 12:50'), findsOneWidget);
  });

  testWidgets('panier impossible à servir : une seule explication', (
    tester,
  ) async {
    final pricing =
        _Days(
            slotAvailability(
              slots: const [],
              blocked: {
                'code': 'KITCHEN_FULL',
                'message': 'Kitchen at capacity',
              },
            ),
          )
          ..refusal = const ApiException(
            'Kitchen at capacity',
            statusCode: 409,
            code: 'CONFLICT',
          );
    await _open(tester, pricing);
    expect(find.textContaining('La cuisine est complète'), findsOneWidget);
    expect(payable(tester), false);
  });

  testWidgets('320 px, texte à 200 % : pas de débordement, cibles de 48 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: _Days(slotAvailability()),
    );
    addTearDown(cart.dispose);
    cart.availability = slotAvailability(full: {'13:00'});
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.m),
            children: [
              SlotPicker(cart: cart, choosing: true, onChoosing: (_) {}),
              const SummaryRow(
                label: 'Créneau',
                value: '29/12/2026, 13:00 – 13:30',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(chip('13:30 – 14:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}
