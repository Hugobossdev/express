import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

void main() {
  test(
    'Express reads the shared delivered order through its real repository',
    () async {
      final env = Platform.environment;
      expect(
        env['MIADOUNOU_LIVE_API'],
        isNotNull,
        reason:
            'Run backend npm run test:flutter-order with isolated fixtures.',
      );
      final api = HttpApiClient(baseUrl: env['MIADOUNOU_LIVE_API']!)
        ..accessToken = env['MIADOUNOU_LIVE_ACCESS'];
      final repository = HttpOrderRepository(api);
      final order = await repository.fetchOrder(env['MIADOUNOU_LIVE_ORDER']!);
      expect(order, isNotNull);
      expect(order!.id, env['MIADOUNOU_LIVE_ORDER']);
      expect(order.paymentStatus.name, 'paid');
      expect(order.deliveryStatus.name, 'delivered');
      expect(order.total, int.parse(env['MIADOUNOU_LIVE_TOTAL']!));
      expect(order.items, isNotEmpty);
      expect(
        (await repository.fetchOrders()).where((row) => row.id == order.id),
        hasLength(1),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
