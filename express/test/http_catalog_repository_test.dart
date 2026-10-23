import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:miadounou/core/repositories/http_repositories.dart';

void main() {
  test('maps the backend catalog envelope to app models', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/catalog/categories')) {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'cat-1', 'name': 'Plats', 'slug': 'plats', 'sortOrder': 1},
            ],
            'meta': {'requestId': 'test'},
          }),
          200,
        );
      }

      return http.Response(
        jsonEncode({
          'data': [
            {
              'id': 'product-1',
              'name': 'Jollof Rice',
              'description': 'Riz épicé et poulet.',
              'basePriceMinor': 4500,
              'category': {'id': 'cat-1', 'name': 'Plats', 'slug': 'plats'},
              'variants': [
                {
                  'id': 'variant-1',
                  'name': 'Portion standard',
                  'priceMinor': 4500,
                },
              ],
              'modifierGroups': [
                {
                  'id': 'protein',
                  'title': 'Protéine',
                  'selection': 'single',
                  'min': 1,
                  'max': 1,
                  'step': 1,
                  'options': [
                    {
                      'id': 'chicken',
                      'label': 'Poulet',
                      'priceDelta': 500,
                      'available': true,
                      'allergens': ['soja'],
                      'incompatibleWith': [],
                      'requiresOptionIds': ['base'],
                    },
                  ],
                },
              ],
            },
          ],
          'meta': {'requestId': 'test'},
        }),
        200,
      );
    });

    final repository = HttpCatalogRepository(
      baseUrl: 'https://api.example.test/api/v1',
      client: client,
    );

    final categories = await repository.fetchCategories();
    final products = await repository.fetchProducts();

    expect(
      products.single.modifierGroups.single.options.single.requiresOptionIds,
      ['base'],
    );
    expect(categories.single.id, 'cat-1');
    expect(products.single.name, 'Jollof Rice');
    expect(products.single.basePrice, 4500);
    expect(products.single.available, isTrue);
    expect(products.single.variants.single.label, 'Portion standard');
    expect(products.single.modifierGroups.single.title, 'Protéine');
    expect(
      products.single.modifierGroups.single.options.single.priceDelta,
      500,
    );
    expect(products.single.modifierGroups.single.options.single.allergens, [
      'soja',
    ]);
  });

  test(
    'surfaces a clear error when the backend reports a missing product',
    () async {
      final repository = HttpCatalogRepository(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'code': 'NOT_FOUND', 'message': 'Produit introuvable'},
            }),
            404,
          ),
        ),
      );

      await expectLater(
        repository.fetchProduct('missing'),
        throwsA(
          isA<CatalogApiException>().having(
            (error) => error.message,
            'message',
            'Produit introuvable.',
          ),
        ),
      );
    },
  );
}
