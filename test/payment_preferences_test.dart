import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/features/checkout/payment_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('SEC-09 : clear efface le canal et le numéro mémorisés', () async {
    SharedPreferences.setMockInitialValues({});
    await PaymentPreferences.save(channel: 'orange', phone: '0102030405');
    expect((await PaymentPreferences.load()).phone, '0102030405');
    await PaymentPreferences.clear();
    final loaded = await PaymentPreferences.load();
    expect(loaded.phone, isNull);
    expect(loaded.channel, isNull);
  });
}
