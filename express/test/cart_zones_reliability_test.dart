import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/features/startup/zone_page.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/account_state.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';

CartItem item(String id) => CartItem.fromBuilder(
  id: id,
  product: DemoCatalog.products().first,
  variant: null,
  modifiers: [],
  quantity: 1,
);
Future<void> tick() => Future<void>.delayed(Duration.zero);

class Cart extends MockCartRepository {
  List<CartItem> stored = [];
  final writes = <List<CartItem>>[];
  final replies = <Completer<void>>[];
  @override
  Future<List<CartItem>> load() async => List.of(stored);
  @override
  Future<void> save(List<CartItem> items) async {
    writes.add(List.of(items));
    final reply = Completer<void>();
    replies.add(reply);
    await reply.future;
    stored = List.of(items);
  }
}

class Pricing extends MockPricingRepository {
  int calls = 0;
  String? lastInstructions;
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? instructions,
  }) async {
    calls++;
    lastInstructions = instructions;
    return const PriceQuote(
      quoteId: 'quote',
      subtotal: 100,
      deliveryFee: 0,
      serviceFee: 0,
    );
  }
}

class Delivery extends MockDeliveryRepository {
  final replies = <Completer<List<DeliveryZone>>>[];
  @override
  Future<List<DeliveryZone>> fetchZones() {
    final reply = Completer<List<DeliveryZone>>();
    replies.add(reply);
    return reply.future;
  }
}

void main() {
  test(
    'reorder waits for prior save and later edits use the replaced cart',
    () async {
      final repo = Cart();
      final cart = CartController(cart: repo, pricing: Pricing());
      final first = cart.addItem(item('before'));
      var called = false;
      final reorder = cart.reorder(() async {
        called = true;
        repo.stored = [item('reordered')];
      });
      final last = cart.addItem(item('after'));
      await tick();
      expect(called, false);
      repo.replies[0].complete();
      await first;
      await reorder;
      await tick();
      expect(repo.writes[1].map((i) => i.id), ['reordered', 'after']);
      repo.replies[1].complete();
      await last;
    },
  );

  testWidgets(
    'zone page shows loading, empty state and retry without demo choices',
    (tester) async {
      final delivery = Delivery();
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: delivery,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: const MaterialApp(home: ZonePage()),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Valider ma zone'),
            )
            .onPressed,
        isNull,
      );
      delivery.replies[0].complete([]);
      await tester.pumpAndSettle();
      expect(find.text('Aucune zone disponible'), findsOneWidget);
      await tester.tap(find.text('Réessayer'));
      await tester.pump();
      delivery.replies[1].completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Zones indisponibles'), findsOneWidget);
    },
  );

  test('real session starts without demo zones; empty and failed reload remove stale zones', () async {
    final delivery = Delivery();
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: delivery,
    );
    expect(session.allZones, isEmpty);
    expect(session.zone.served, false);
    final first = session.loadZones();
    expect(session.zonesLoading, true);
    delivery.replies[0].complete(DemoCatalog.zones);
    await first;
    expect(session.allZones, isNotEmpty);
    final second = session.loadZones();
    expect(session.allZones, isEmpty);
    delivery.replies[1].complete([]);
    await second;
    expect(session.zone.served, false);
    expect(session.zonesError, isNull);
    final third = session.loadZones();
    delivery.replies[2].completeError(StateError('offline'));
    await third;
    expect(session.zonesError, isNotNull);
    expect(session.zonesLoading, false);
    session.setZone(DemoCatalog.zones.first);
    expect(session.zone.served, false);
  });
  test(
    'late public zone response cannot overwrite a more recent reload',
    () async {
      final delivery = Delivery();
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: delivery,
      );
      final old = session.loadZones();
      final recent = session.loadZones();
      delivery.replies[1].complete([]);
      await recent;
      delivery.replies[0].complete(DemoCatalog.zones);
      await old;
      expect(session.allZones, isEmpty);
    },
  );
  test('saves are serialized and commit only after acknowledgement', () async {
    final repo = Cart();
    final pricing = Pricing();
    final cart = CartController(cart: repo, pricing: pricing);
    await cart.init();
    final first = cart.addItem(item('A'));
    final second = cart.addItem(item('B'));
    expect(cart.quote.quoteId, isNull);
    expect(cart.readyForCheckout, false);
    await tick();
    expect(repo.writes.length, 1);
    expect(cart.items, isEmpty);
    repo.replies[0].complete();
    await first;
    await tick();
    expect(repo.writes[1].map((i) => i.id), ['A', 'B']);
    repo.replies[1].complete();
    await second;
    expect(cart.items.map((i) => i.id), ['A', 'B']);
    expect(cart.saving, false);
    expect(cart.quote.quoteId, 'quote');
  });
  test('failed write keeps confirmed items, cancels queued changes and requires reload', () async {
    final repo = Cart()..stored = [item('original')];
    final cart = CartController(cart: repo, pricing: Pricing());
    await cart.init();
    final first = cart.removeItem('original');
    final firstCheck = expectLater(first, throwsStateError);
    final second = cart.addItem(item('next'));
    final secondCheck = expectLater(second, throwsStateError);
    await tick();
    repo.replies[0].completeError(StateError('offline'));
    await firstCheck;
    await secondCheck;
    expect(repo.writes.length, 1);
    expect(cart.items.single.id, 'original');
    expect(cart.loadError, isNotNull);
    expect(cart.readyForCheckout, false);
    // A lost response may mean the server committed. Reload is authoritative.
    repo.stored = [item('server')];
    await cart.init();
    expect(cart.items.single.id, 'server');
    expect(cart.loadError, isNull);
  });
  test('account switch discards queued writes and late success', () async {
    final repo = Cart();
    final cart = CartController(cart: repo, pricing: Pricing());
    final first = cart.addItem(item('A'));
    final check1 = expectLater(first, throwsA(isA<AccountChanged>()));
    final second = cart.addItem(item('queued'));
    final check2 = expectLater(second, throwsA(isA<AccountChanged>()));
    await tick();
    cart.resetAccount();
    repo.replies[0].complete();
    await check1;
    await check2;
    expect(repo.writes.length, 1);
    expect(cart.items, isEmpty);
    expect(cart.saving, false);
  });
  test('instructions invalidate quote immediately and debounce successive keystrokes', () async {
    final pricing = Pricing();
    final cart = CartController(cart: Cart(), pricing: pricing);
    await cart.init();
    final initialCalls = pricing.calls;
    cart.setOrderInstructions('P');
    cart.setOrderInstructions('Portail');
    expect(cart.quote.quoteId, isNull);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(pricing.calls, initialCalls + 1);
    expect(pricing.lastInstructions, 'Portail');
    cart.setOrderInstructions('Old account');
    cart.resetAccount();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(pricing.calls, initialCalls + 1);
    cart.dispose();
  });
}
