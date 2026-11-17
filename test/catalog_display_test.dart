import 'fixtures/api_fixtures.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';

void main() {
  test(
    'rows list orderable dishes first and cards use the thumbnail',
    () async {
      const category = {'id': 'cat-1', 'name': 'Saveurs', 'slug': 'saveurs'};
      final client = MockClient(
        (request) async => http.Response(
          encodeApiFixture({
            'data': request.url.path.endsWith('/categories')
                ? [category]
                : [
                    {
                      'id': 'sold-out',
                      'name': 'Foutou',
                      'category': category,
                      'basePriceMinor': 1500,
                      'available': false,
                    },
                    {
                      'id': 'orderable',
                      'name': 'Garba',
                      'category': category,
                      'basePriceMinor': 2500,
                      'available': true,
                      'imageUrl': 'https://cdn.test/garba/main.jpg',
                      'metadata': {
                        'photo': {
                          'thumbnailUrl': 'https://cdn.test/garba/thumb.jpg',
                        },
                      },
                    },
                  ],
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

      final row = controller.byCategory('cat-1');
      expect(row.map((p) => p.id), ['orderable', 'sold-out']);
      expect(row.first.listImage, 'https://cdn.test/garba/thumb.jpg');
      expect(row.first.imageAsset, 'https://cdn.test/garba/main.jpg');
      // No thumbnail: lists fall back to the main photo.
      expect(row.last.listImage, row.last.imageAsset);
      controller.dispose();
      client.close();
    },
  );
}
