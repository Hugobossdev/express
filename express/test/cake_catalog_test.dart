import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/features/builder/cake_builder_page.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

Product cake() => Product.fromJson({
  ...DemoCatalog.products().first.toJson(),
  'cakePolicy': {
    'minimumLeadHours': 48,
    'messageMaxLength': 12,
    'quoteSizeOptionIds': ['large'],
  },
  'modifierGroups': [
    {
      'id': 'size',
      'title': 'Taille',
      'selection': 'single',
      'min': 1,
      'max': 1,
      'options': [
        const ModifierOption(id: 'small', label: 'Petit').toJson(),
        const ModifierOption(id: 'large', label: 'Grand').toJson(),
      ],
    },
    {
      'id': 'extras',
      'title': 'Extras',
      'selection': 'multiple',
      'min': 0,
      'max': 1,
      'options': [
        const ModifierOption(
          id: 'cake_message',
          label: 'Message',
          priceDelta: 500,
        ).toJson(),
      ],
    },
  ],
});

void main() {
  test(
    'order history displays the cake message from the frozen server snapshot',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://api.test/api/v1',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': {
                'id': 'order',
                'items': [
                  {
                    'productId': 'cake',
                    'productName': 'Gâteau',
                    'details': 'Petit',
                    'cake': {'message': 'Bravo'},
                    'unitPrice': 10500,
                    'quantity': 1,
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      )..accessToken = 'test';
      final order = await HttpOrderRepository(api).fetchOrder('order');
      expect(order!.items.single.details, 'Petit · Message : Bravo');
    },
  );

  test(
    'public HTTP catalog exposes cake scheduling and message policy',
    () async {
      final product = cake();
      final repository = HttpCatalogRepository(
        baseUrl: 'https://api.test/api/v1',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': [
                {
                  'id': product.id,
                  'name': 'Gâteau catalogue',
                  'basePriceMinor': 10000,
                  'metadata': {'cakeBuilder': product.cakePolicy!.toJson()},
                  'modifierGroups': product.modifierGroups
                      .map((g) => g.toJson())
                      .toList(),
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      final decoded = (await repository.fetchProducts()).single;
      expect(decoded.cakePolicy!.minimumLeadHours, 48);
      expect(decoded.cakePolicy!.messageMaxLength, 12);
      expect(
        Product.fromJson(decoded.toJson()).cakePolicy!.quoteSizeOptionIds,
        ['large'],
      );
    },
  );

  test(
    'cake uses catalog policy, priced message and immutable cart snapshot',
    () {
      final b = FoodBuilderController(cake());
      expect(b.isComplete, true);
      b.setCakeMessage('Bon anniversaire');
      expect(b.isComplete, false);
      final group = b.product.modifierGroups.last;
      b.toggle(group, group.options.single);
      expect(b.isComplete, false); // Catalog limit, not a hard-coded 40.
      b.setCakeMessage('Bravo');
      expect(b.isComplete, true);
      final item = b.buildCartItem();
      expect(item.cakeMessage, 'Bravo');
      expect(item.summaryLine, contains('Message : Bravo'));
      expect(item.requiresSchedule, true);
      expect(item.modifiersTotal, 500);
      expect(item.copyWith(quantity: 2).cakeMessage, 'Bravo');
      expect(CartItem.fromJson(item.toJson()).requiresSchedule, true);
      expect(CartItem.fromJson(item.toJson()).cakeMessage, 'Bravo');
      b.setCakeMessage('Autre');
      expect(item.cakeMessage, 'Bravo');
      expect(
        b.product.copyWith(available: false).cakePolicy!.minimumLeadHours,
        48,
      );
      b.dispose();
    },
  );

  test('manual quote sizes remain blocked without inventing approval', () {
    final b = FoodBuilderController(cake());
    final group = b.product.modifierGroups.first;
    b.toggle(group, group.options.last);
    expect(b.isComplete, false);
    expect(b.missingRequirements.join(), contains('devis manuel'));
    b.dispose();
  });

  test(
    'HTTP validation, cart and quote preserve the priced cake message',
    () async {
      final sent = <String>[];
      final b = FoodBuilderController(cake());
      b.toggle(
        b.product.modifierGroups.last,
        b.product.modifierGroups.last.options.single,
      );
      b.setCakeMessage('Bravo');
      final item = b.buildCartItem();
      final api = HttpApiClient(
        baseUrl: 'https://api.test/api/v1',
        client: MockClient((request) async {
          sent.add(request.url.path);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final line = body['items'] is List
              ? (body['items'] as List).single
              : body;
          expect(line['cake'], {'message': 'Bravo'});
          expect(
            line['modifiers'],
            contains(equals({'groupId': 'extras', 'optionId': 'cake_message'})),
          );
          expect(line.containsKey('unitBasePrice'), false);
          if (request.url.path.endsWith('/quotes')) {
            expect(body['requestedTime'], '2026-12-01T12:00:00.000Z');
          }
          return http.Response(
            jsonEncode({
              'data': {'id': 'quote', 'subtotal': 1000},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      )..accessToken = 'test';
      final pricing = HttpPricingRepository(api);
      await pricing.validateCustomization(item);
      await HttpCartRepository(api).save([item]);
      await pricing.quote(
        items: [item],
        zone: null,
        addressId: 'address',
        requestedTime: DateTime.utc(2026, 12, 1, 12),
      );
      expect(sent, [
        '/api/v1/customizations/validate',
        '/api/v1/cart',
        '/api/v1/checkout/quotes',
      ]);
      b.dispose();
    },
  );

  testWidgets('real Cake Builder shows empty catalog instead of demo options', (
    tester,
  ) async {
    final catalog = CatalogController(MockCatalogRepository())
      ..state = LoadState.ready;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: catalog,
        child: const MaterialApp(home: CakeBuilderPage()),
      ),
    );
    expect(
      find.text('Aucun gâteau configurable proposé actuellement.'),
      findsOneWidget,
    );
    expect(find.text('Aperçu uniquement'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    catalog.dispose();
  });
}
