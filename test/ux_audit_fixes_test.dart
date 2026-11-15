import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/network/network_status.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/recent_searches.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/auth/otp_page.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/shared/widgets/network_banner.dart';
import 'package:miadounou/theme.dart';

import 'catalog_builder_fixes_test.dart' as f;
import 'fixtures/mock_repositories.dart';

CartItem _item(String id) => CartItem(
  id: id,
  productId: 'p-$id',
  productName: 'Plat $id',
  imageAsset: '',
  unitBasePrice: 2000,
  quantity: 1,
  createdAt: DateTime(2026, 11, 10),
  updatedAt: DateTime(2026, 11, 10),
);

void main() {
  group('RecentSearches', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('keeps the newest first, without case duplicates', () async {
      await RecentSearches.add('Attiéké');
      await RecentSearches.add('poulet');
      final terms = await RecentSearches.add('attiéké');
      expect(terms, ['attiéké', 'poulet']);
    });

    test('ignores one-letter terms and caps the list', () async {
      expect(await RecentSearches.add(' a '), isEmpty);
      for (var i = 0; i < 12; i++) {
        await RecentSearches.add('plat $i');
      }
      final terms = await RecentSearches.load();
      expect(terms, hasLength(RecentSearches.maxEntries));
      expect(terms.first, 'plat 11');
    });

    test('remove and clear', () async {
      await RecentSearches.add('riz');
      await RecentSearches.add('alloco');
      expect(await RecentSearches.remove('riz'), ['alloco']);
      await RecentSearches.clear();
      expect(await RecentSearches.load(), isEmpty);
    });
  });

  group('userErrorMessage', () {
    test('keeps customer copy carried by API exceptions', () {
      expect(
        userErrorMessage(const ApiException('Stock épuisé.', statusCode: 409)),
        'Stock épuisé.',
      );
      expect(
        userErrorMessage(const CatalogApiException('Carte indisponible.')),
        'Carte indisponible.',
      );
    });

    test('never shows a class name or diagnostic', () {
      final text = userErrorMessage(
        const FormatException('Unexpected character'),
        fallback: 'Réessaie.',
      );
      expect(text, 'Réessaie.');
    });
  });

  group('NetworkStatus', () {
    tearDown(NetworkStatus.instance.reset);

    test('HTTP client reports outages and recoveries', () async {
      var fail = true;
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((_) async {
          if (fail) throw http.ClientException('offline');
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        api.get('/public/zones'),
        throwsA(isA<ApiException>()),
      );
      expect(NetworkStatus.instance.unreachable, isTrue);
      fail = false;
      await api.get('/public/zones');
      expect(NetworkStatus.instance.unreachable, isFalse);
    });

    testWidgets('banner appears while unreachable and leaves after', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: const NetworkBannerHost(child: Scaffold(body: Text('page'))),
        ),
      );
      expect(find.byKey(const ValueKey('offline-banner')), findsNothing);
      NetworkStatus.instance.markUnreachable();
      await tester.pump();
      expect(find.byKey(const ValueKey('offline-banner')), findsOneWidget);
      expect(find.text('page'), findsOneWidget);
      NetworkStatus.instance.markReachable();
      await tester.pump();
      expect(find.byKey(const ValueKey('offline-banner')), findsNothing);
    });
  });

  group('Panier', () {
    test('a removed line can be restored at its former position', () async {
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: f.ImmediatePrices(),
      );
      await cart.init();
      await cart.addItem(_item('a'));
      await cart.addItem(_item('b'));
      await cart.addItem(_item('c'));
      final removed = cart.items[1];
      await cart.removeItem(removed.id);
      await cart.restoreItem(removed, 1);
      expect(cart.items.map((i) => i.id), ['a', 'b', 'c']);
      // A second undo does not duplicate the line.
      await cart.restoreItem(removed, 1);
      expect(cart.items, hasLength(3));
      cart.dispose();
    });

    test('the disabled checkout button always has a reason', () async {
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: f.ImmediatePrices(),
      );
      await cart.init();
      await cart.addItem(_item('a'));
      expect(checkoutBlockedReason(cart), isNull);
      cart.setDeliveryContext('k1', available: false);
      expect(checkoutBlockedReason(cart), contains('zone'));
      cart.setDeliveryContext('k2', available: true);
      expect(checkoutBlockedReason(cart), contains('cuisine'));
      cart.dispose();
    });
  });

  testWidgets('OTP field supports SMS autofill and submits at 6 digits', (
    tester,
  ) async {
    var verifications = 0;
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/request')) {
          return http.Response('{"challengeId":"test"}', 200);
        }
        verifications++;
        return http.Response('{"message":"Code incorrect."}', 400);
      }),
    );
    final session = SessionController(
      auth: HttpAuthRepository(api),
      delivery: MockDeliveryRepository(),
    );
    await session.requestOtp('+2250700000000');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp(
          theme: lightTheme,
          home: const OtpPage(phone: '+2250700000000'),
        ),
      ),
    );
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('otp-code')),
    );
    expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
    expect(field.autofocus, isTrue);
    expect(field.decoration?.labelText, 'Code à 6 chiffres');

    await tester.enterText(find.byKey(const ValueKey('otp-code')), '12345');
    await tester.pumpAndSettle();
    expect(verifications, 0);
    await tester.enterText(find.byKey(const ValueKey('otp-code')), '123456');
    await tester.pumpAndSettle();
    expect(verifications, 1);
    expect(session.isAuthenticated, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    session.dispose();
  });
}
