import 'fixtures/api_fixtures.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';

void main() {
  test('home sections use API category slugs while preserving UUIDs', () async {
    final categories = [
      {'id': 'uuid-bowl', 'name': 'Bols', 'slug': 'cat_bowls'},
      {'id': 'uuid-burger', 'name': 'Burgers', 'slug': 'cat_burger'},
      {'id': 'uuid-drink', 'name': 'Boissons', 'slug': 'cat_drinks'},
    ];
    final client = MockClient(
      (request) async => http.Response(
        encodeApiFixture({
          'data': request.url.path.endsWith('/categories')
              ? categories
              : categories
                    .map(
                      (category) => {
                        'id': 'product-${category['id']}',
                        'name': category['name'],
                        'category': category,
                        'basePriceMinor': 1500,
                      },
                    )
                    .toList(),
        }),
        200,
      ),
    );
    final controller = CatalogController(
      HttpCatalogRepository(
        baseUrl: 'http://localhost:3000/api/v1',
        client: client,
      ),
    );
    await controller.load();
    expect(controller.state, LoadState.ready);
    expect(controller.traditional.single.categoryId, 'uuid-bowl');
    expect(controller.fastFood.single.categoryId, 'uuid-burger');
    expect(controller.drinksAndDesserts.single.categoryId, 'uuid-drink');
    expect(controller.byCategory('uuid-bowl').single.id, 'product-uuid-bowl');
    controller.dispose();
    client.close();
  });
}
