import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';

void main() {
  test(
    'loads the live Core API catalog through Express repositories',
    () async {
      final client = http.Client();
      final repository = HttpCatalogRepository(
        baseUrl: AppEnvironment.apiBaseUrl,
        client: client,
      );
      final controller = CatalogController(repository);
      try {
        await controller.load();
        expect(controller.state, LoadState.ready, reason: controller.error);
        expect(controller.categories, isNotEmpty);
        expect(controller.products, isNotEmpty);
        for (final product in controller.products) {
          expect(controller.categoryById(product.categoryId), isNotNull);
          final detail = await repository.fetchProduct(product.id);
          expect(detail.id, product.id);
          expect(detail.basePrice, product.basePrice);
        }
      } finally {
        controller.dispose();
        client.close();
      }
    },
    skip: !const bool.fromEnvironment('LIVE_API_TESTS'),
  );
}
