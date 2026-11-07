import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

void main() {
  test(
    'L11 Express reads its accepted Cake and the completed paid order',
    () async {
      final e = Platform.environment;
      final api = HttpApiClient(baseUrl: e['L11_API_URL']!)
        ..setTokens({
          'accessToken': e['L11_CUSTOMER_ACCESS']!,
          'refreshToken': 'unused-synthetic',
        });
      final cake = await api.get(
        '/cake-quotes/${e['L11_CAKE_ID']}',
        authenticated: true,
      );
      expect(cake['status'], 'ACCEPTED');
      expect(cake['orderId'], e['L11_ORDER_ID']);
      final order = await api.get(
        '/orders/${e['L11_ORDER_ID']}',
        authenticated: true,
      );
      expect(order['status'], 'COMPLETED');
      expect(order['paymentStatus'], 'SUCCEEDED');
      expect(order['total'], 4300);
    },
    skip: Platform.environment['L11_API_URL'] == null,
  );
}
