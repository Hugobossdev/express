import 'dart:convert';

/// Explicitly complete legacy synthetic responses with the real API's required
/// fields. Deliberately malformed-response tests must not use this helper.
dynamic completeApiFixture(dynamic value) {
  if (value is List) return value.map(completeApiFixture).toList();
  if (value is! Map) return value;
  final j = Map<String, dynamic>.from(value);
  const stamp = '2026-11-03T10:00:00.000Z';
  if (j.containsKey('basePriceMinor') && j.containsKey('name')) {
    j.putIfAbsent('currency', () => 'XOF');
    j.putIfAbsent('available', () => true);
    j.putIfAbsent(
      'configurable',
      () =>
          (j['modifierGroups'] as List? ?? []).isNotEmpty ||
          (j['variants'] as List? ?? []).isNotEmpty,
    );
    j.putIfAbsent('prepMinutes', () => 20);
    j.putIfAbsent('createdAt', () => stamp);
    j.putIfAbsent('updatedAt', () => stamp);
  }
  if (j.containsKey('priceMinor') ||
      (j.containsKey('priceDelta') && j.containsKey('label'))) {
    j.putIfAbsent('available', () => true);
  }
  if (j.containsKey('served') && j.containsKey('city')) {
    j.putIfAbsent('kitchenId', () => 'kitchen-test');
  }
  if (j.containsKey('zoneId') && j.containsKey('line1')) {
    j.putIfAbsent('createdAt', () => stamp);
    j.putIfAbsent('updatedAt', () => stamp);
  }
  if (j.containsKey('code') && j.containsKey('discount')) {
    j.putIfAbsent('startsAt', () => stamp);
    j.putIfAbsent('expiresAt', () => '2099-01-01T00:00:00Z');
    j.putIfAbsent('active', () => true);
    j.putIfAbsent('minimumTotal', () => 0);
    j.putIfAbsent('usedCount', () => 0);
    j.putIfAbsent('maxUses', () => 10);
  }
  if (j.containsKey('id') &&
      (j.containsKey('paymentStatus') ||
          [
            'CREATED',
            'CONFIRMED',
            'FULFILLING',
            'COMPLETED',
            'CANCELED',
          ].contains(j['status']))) {
    j.putIfAbsent('items', () => []);
    for (final key in ['subtotal', 'deliveryFee', 'serviceFee', 'discount']) {
      j.putIfAbsent(key, () => 0);
    }
    j.putIfAbsent(
      'total',
      () => j['subtotal'] + j['deliveryFee'] + j['serviceFee'] - j['discount'],
    );
    j.putIfAbsent('createdAt', () => stamp);
    j.putIfAbsent('updatedAt', () => stamp);
    j.putIfAbsent(
      'address',
      () => {'id': 'address-test', 'createdAt': stamp, 'updatedAt': stamp},
    );
    final address = Map<String, dynamic>.from(j['address']);
    address.putIfAbsent('id', () => 'address-test');
    address.putIfAbsent('createdAt', () => stamp);
    address.putIfAbsent('updatedAt', () => stamp);
    j['address'] = address;
  }
  return j.map((key, value) => MapEntry(key, completeApiFixture(value)));
}

String encodeApiFixture(dynamic value) => jsonEncode(completeApiFixture(value));
