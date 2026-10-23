import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miadounou/core/repositories/checkout_recovery.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

const ownerA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const ownerB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const quoteA = '11111111-1111-4111-8111-111111111111';
const quoteB = '33333333-3333-4333-8333-333333333333';
const orderA = '22222222-2222-4222-8222-222222222222';
const environmentA = 'https://api.example.test/api/v1';
const environmentB = 'https://api.example.test/api/v1.shadow';

http.Response ok(dynamic data) => http.Response(
  jsonEncode({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);
http.Response fail(int code) =>
    http.Response('{}', code, headers: {'content-type': 'application/json'});

class Server {
  Map<String, dynamic>? order;
  bool failCreate = false;
  bool commitBeforeFailure = false;
  bool failLookup = false;
  bool logoutFailure = false;
  final orderKeys = <String?>[];
  final paymentKeys = <String?>[];
  final resolveKeys = <String?>[];
  Completer<void>? started;
  Completer<http.Response>? heldCreation;
  Completer<http.Response>? heldLogout;
  Completer<void>? logoutStarted;
}

class Rig {
  Rig(
    this.server, {
    this.owner = ownerA,
    String environment = environmentA,
    CheckoutRecoveryStore? store,
  }) {
    this.store = store ?? CheckoutRecoveryStore();
    api = HttpApiClient(baseUrl: environment, client: MockClient(handle));
    api.setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});
    repo = HttpOrderRepository(api, checkoutStore: this.store);
    auth = HttpAuthRepository(
      api,
      onLogout: (owner) => owner == null
          ? Future<void>.value()
          : this.store.clearOwner(api.environmentKey, owner),
    );
  }
  final Server server;
  String owner;
  late final CheckoutRecoveryStore store;
  late final HttpApiClient api;
  late final HttpOrderRepository repo;
  late final HttpAuthRepository auth;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/me')) return ok({'id': owner});
    if (path.endsWith('/auth/logout')) {
      server.logoutStarted?.complete();
      if (server.heldLogout != null) return server.heldLogout!.future;
      return server.logoutFailure ? fail(503) : ok({});
    }
    if (path.endsWith('/orders/draft')) return ok({'id': 'draft'});
    if (path.endsWith('/orders') && request.method == 'POST') {
      server.orderKeys.add(request.headers['Idempotency-Key']);
      server.started?.complete();
      if (server.heldCreation != null) return server.heldCreation!.future;
      if (!server.failCreate || server.commitBeforeFailure) {
        server.order ??= {
          'id': orderA,
          'quoteId': jsonDecode(request.body)['quoteId'],
          'status': 'CREATED',
          'paymentStatus': 'PENDING',
        };
      }
      return server.failCreate ? fail(503) : ok(server.order);
    }
    if (path.contains('/orders/by-quote/')) {
      if (server.failLookup) return fail(503);
      return server.order != null && owner == ownerA
          ? ok(server.order)
          : fail(404);
    }
    if (path.endsWith('/orders/$orderA'))
      return owner == ownerA ? ok(server.order) : fail(404);
    if (path.endsWith('/payment-intents')) {
      expect(jsonDecode(request.body)['orderId'], orderA);
      server.paymentKeys.add(request.headers['Idempotency-Key']);
      return ok({'checkoutUrl': 'https://checkout.example.test/existing'});
    }
    if (path.endsWith('/resolve')) {
      server.resolveKeys.add(request.headers['Idempotency-Key']);
      return ok(
        server.order == null
            ? {'outcome': 'QUOTE_CLOSED'}
            : {'outcome': 'ORDER_FOUND', 'orderId': orderA},
      );
    }
    throw StateError('Unexpected test request: ${request.method} $path');
  }

  Future<void> start({String quote = quoteA}) async {
    final draft = (await repo.fetchOrder('draft'))!;
    await repo.createOrder(draft, quoteId: quote);
  }
}

class FailingStore extends CheckoutRecoveryStore {
  @override
  Future<void> reserve(
    String environment,
    String owner,
    PendingCheckout value, {
    required bool Function() isCurrent,
  }) async {
    throw StateError('Disk unavailable');
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'logout preserves the pending checkout of another account on the same API',
    () async {
      final server = Server()..failCreate = true;
      final first = Rig(server);
      final second = Rig(server, owner: ownerB);
      await expectLater(first.start(), throwsA(isA<ApiException>()));
      await expectLater(
        second.start(quote: quoteB),
        throwsA(isA<ApiException>()),
      );
      await first.auth.logout();
      expect(await first.store.read(environmentA, ownerA), isNull);
      expect((await second.repo.pendingCheckout())!.quoteId, quoteB);
    },
  );

  test('a late logout cannot erase a replacement account session or its pending checkout', () async {
    final server = Server()
      ..failCreate = true
      ..logoutStarted = Completer<void>()
      ..heldLogout = Completer<http.Response>();
    final rig = Rig(server);
    await expectLater(rig.start(), throwsA(isA<ApiException>()));
    // Revocation now uses an isolated snapshot after immediate local logout.
    final logout = rig.auth.logout();
    await server.logoutStarted!.future;
    rig.owner = ownerB;
    rig.api.setTokens({
      'accessToken': 'replacement',
      'refreshToken': 'replacement-refresh',
    });
    await expectLater(rig.start(quote: quoteB), throwsA(isA<ApiException>()));
    server.heldLogout!.complete(ok({}));
    await logout;
    expect(rig.api.accessToken, 'replacement');
    expect((await rig.repo.pendingCheckout())!.quoteId, quoteB);
  });

  test('restart replays the recorded key only after explicit recovery and acknowledgement verifies the server', () async {
    final server = Server()..failCreate = true;
    final first = Rig(server);
    await expectLater(first.start(), throwsA(isA<ApiException>()));
    final pending = (await first.repo.pendingCheckout())!;
    expect(pending.orderKey, server.orderKeys.single);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefs.getKeys().single)!;
    expect((jsonDecode(raw) as Map).keys.toSet(), {
      'version',
      'quoteId',
      'orderKey',
      'paymentKey',
      'resolveKey',
    });
    expect(raw, isNot(contains('access')));
    expect(raw, isNot(contains('address')));
    expect(raw, isNot(contains('checkoutUrl')));
    server.failCreate = false;
    final restarted = Rig(server);
    expect((await restarted.repo.pendingCheckout())!.quoteId, quoteA);
    expect(server.orderKeys, hasLength(1));
    final recovered = await restarted.repo.recoverCheckout();
    expect(recovered.id, orderA);
    expect(server.orderKeys, [pending.orderKey, pending.orderKey]);
    expect(server.paymentKeys, [pending.paymentKey]);
    expect((await restarted.repo.pendingCheckout())!.orderId, orderA);
    await restarted.repo.acknowledgeCheckout(orderA);
    expect(await restarted.repo.pendingCheckout(), isNull);
  });

  test('a committed paid order is read after restart without another creation or payment', () async {
    final server = Server()
      ..failCreate = true
      ..commitBeforeFailure = true
      ..failLookup = true;
    final first = Rig(server);
    await expectLater(first.start(), throwsA(isA<ApiException>()));
    server.failLookup = false;
    server.order!['status'] = 'CONFIRMED';
    server.order!['paymentStatus'] = 'SUCCEEDED';
    final restarted = Rig(server);
    final recovered = await restarted.repo.recoverCheckout();
    expect(recovered.id, orderA);
    expect(server.orderKeys, hasLength(1));
    expect(server.paymentKeys, isEmpty);
    await restarted.repo.acknowledgeCheckout(orderA);
  });

  test('an unresolved checkout blocks a new quote; other accounts and API environments cannot load it', () async {
    final server = Server()..failCreate = true;
    final first = Rig(server);
    await expectLater(first.start(), throwsA(isA<ApiException>()));
    await expectLater(first.start(quote: quoteB), throwsA(isA<ApiException>()));
    expect(server.orderKeys, hasLength(1));
    expect(await Rig(server, owner: ownerB).repo.pendingCheckout(), isNull);
    expect(
      await Rig(server, environment: environmentB).repo.pendingCheckout(),
      isNull,
    );
  });

  test(
    'logout purges only this environment even when remote logout fails',
    () async {
      final server = Server()..failCreate = true;
      final first = Rig(server);
      await expectLater(first.start(), throwsA(isA<ApiException>()));
      final other = Rig(server, environment: environmentB);
      await expectLater(other.start(), throwsA(isA<ApiException>()));
      server.logoutFailure = true;
      await expectLater(first.auth.logout(), throwsA(isA<ApiException>()));
      expect(first.api.accessToken, isNull);
      expect(await first.store.read(environmentA, ownerA), isNull);
      expect(await other.repo.pendingCheckout(), isNotNull);
    },
  );

  test('a response arriving after logout cannot recreate the marker or start payment', () async {
    final server = Server()
      ..started = Completer<void>()
      ..heldCreation = Completer<http.Response>();
    final rig = Rig(server);
    final operation = rig.start();
    final rejected = expectLater(
      operation,
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );
    await server.started!.future;
    await rig.auth.logout();
    server.heldCreation!.complete(
      ok({
        'id': orderA,
        'quoteId': quoteA,
        'status': 'CREATED',
        'paymentStatus': 'PENDING',
      }),
    );
    await rejected;
    expect(await rig.store.read(environmentA, ownerA), isNull);
    expect(server.paymentKeys, isEmpty);
  });

  test(
    'storage failure prevents creation; a corrupt record also fails closed',
    () async {
      final server = Server();
      await expectLater(
        Rig(server, store: FailingStore()).start(),
        throwsStateError,
      );
      expect(server.orderKeys, isEmpty);
      server.failCreate = true;
      final rig = Rig(server);
      await expectLater(rig.start(), throwsA(isA<ApiException>()));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefs.getKeys().single, '{broken');
      await expectLater(rig.start(quote: quoteB), throwsFormatException);
      expect(server.orderKeys, hasLength(1));
    },
  );

  test('only server resolution releases an unused quote; existing orders are shown without a payment mutation', () async {
    final server = Server()..failCreate = true;
    final rig = Rig(server);
    await expectLater(rig.start(), throwsA(isA<ApiException>()));
    final pending = (await rig.repo.pendingCheckout())!;
    expect(await rig.repo.resolveCheckout(), isNull);
    expect(server.resolveKeys, [pending.resolveKey]);
    expect(await rig.repo.pendingCheckout(), isNull);
    server.commitBeforeFailure = true;
    server.failLookup = true;
    await expectLater(rig.start(quote: quoteB), throwsA(isA<ApiException>()));
    server.failLookup = false;
    final order = await rig.repo.resolveCheckout();
    expect(order!.id, orderA);
    expect(server.paymentKeys, isEmpty);
    expect(await rig.repo.pendingCheckout(), isNull);
  });

  test('two repository instances cannot reserve two checkouts for the same account', () async {
    final server = Server()..failCreate = true;
    final first = Rig(server);
    final second = Rig(server);
    final results = await Future.wait([
      first.start().then<Object?>((_) => null, onError: (Object e) => e),
      second
          .start(quote: quoteB)
          .then<Object?>((_) => null, onError: (Object e) => e),
    ]);
    expect(results.every((e) => e != null), isTrue);
    expect(server.orderKeys, hasLength(1));
  });
}
