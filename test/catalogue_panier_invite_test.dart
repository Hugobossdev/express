import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/api_fixtures.dart';

http.Response _ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

CartItem _line(String id) => CartItem(
  id: id,
  productId: 'p1',
  productName: 'Riz',
  imageAsset: '',
  unitBasePrice: 1500,
  quantity: 2,
  note: 'sans piment',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  test('CAT-03 : 101 favoris lus en suivant le curseur', () async {
    final cursors = <String?>[];
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        final cursor = request.url.queryParameters['cursor'];
        cursors.add(cursor);
        final all = List.generate(101, (i) => 'p$i');
        final rows = cursor == null ? all.take(100) : all.skip(100);
        return _ok({
          'items': [
            for (final id in rows)
              {
                'productId': id,
                'product': {'id': id},
              },
          ],
          'nextCursor': cursor == null ? 'p99' : null,
        });
      }),
    )..accessToken = 'access';
    final ids = await HttpEngagementRepository(api).fetchFavoriteProductIds();
    expect(ids, hasLength(101));
    expect(ids.last, 'p100');
    expect(cursors, [null, 'p99']);
  });

  test('CAT-01 : l’image de catégorie vient de imageUrl', () async {
    final repo = HttpCatalogRepository(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(
        (_) async => _ok([
          {
            'id': 'c1',
            'name': 'Bols',
            'slug': 'bols',
            'imageUrl': 'https://cdn.example.test/bols.jpg',
          },
        ]),
      ),
    );
    final categories = await repo.fetchCategories();
    expect(categories.single.imageAsset, 'https://cdn.example.test/bols.jpg');
  });

  group('CART-04 : panier invité persistant', () {
    HttpCartRepository guestRepo() => HttpCartRepository(
      HttpApiClient(baseUrl: 'https://api.example.test/api/v1'),
    );

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('restauré après redémarrage puis remis une seule fois', () async {
      await guestRepo().saveSnapshot([_line('a'), _line('b')]);

      final restarted = guestRepo();
      final snapshot = await restarted.loadSnapshot();
      expect(snapshot.items.map((i) => i.id), ['a', 'b']);
      expect(snapshot.items.first.note, 'sans piment');

      expect(restarted.takeGuestItems(), hasLength(2));
      await Future<void>.delayed(Duration.zero);
      expect((await guestRepo().loadSnapshot()).items, isEmpty);
    });

    test(
      'vidé à la déconnexion et ignoré si le stockage est corrompu',
      () async {
        final repo = guestRepo();
        await repo.saveSnapshot([_line('a')]);
        repo.resetLocal();
        await Future<void>.delayed(Duration.zero);
        expect((await guestRepo().loadSnapshot()).items, isEmpty);

        SharedPreferences.setMockInitialValues({'cart.guest': '{pas du json'});
        expect((await guestRepo().loadSnapshot()).items, isEmpty);
      },
    );
  });

  test('PERF-05 : les images embarquées jamais utilisées sont retirées', () {
    for (final path in [
      'assets/images/cheeseburger.jpg',
      'assets/images/fries.jpg',
      'assets/images/attieke-cassava.jpg',
      'assets/images/pepperoni-pizza.jpg',
      'assets/brand/logo.png',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
  });
}
