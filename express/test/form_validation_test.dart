import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/validation/form_validators.dart';

void main() {
  test('names preserve accents and apostrophes but reject whitespace, controls and excess length', () {
    for (final value in ['Awa Koné', "N’Guessan", '李明']) {
      expect(
        FormValidators.text(value, label: 'Nom', min: 2, max: 100),
        isNull,
      );
    }
    for (final value in [' ', 'A', 'A\u0000B', List.filled(101, 'a').join()]) {
      expect(
        FormValidators.text(value, label: 'Nom', min: 2, max: 100),
        isNotNull,
      );
    }
  });
  test(
    'email and phone validate bounded input rather than only nonempty strings',
    () {
      expect(FormValidators.email(' Awa@example.com '), isNull);
      expect(FormValidators.email('a@@example.com'), isNotNull);
      expect(
        FormValidators.email('${List.filled(65, 'a').join()}@example.com'),
        isNotNull,
      );
      expect(FormValidators.email('awa\n@example.com'), isNotNull);
      expect(FormValidators.phone('0100000000', '+225'), isNull);
      expect(FormValidators.phone('12345678abc', '+225'), isNotNull);
      expect(FormValidators.phone('1234567890123', '+225'), isNotNull);
    },
  );
  test('address and support lengths are bounded, optional notes and multiline remain valid', () {
    expect(
      FormValidators.text(
        '',
        label: 'Instructions',
        min: 0,
        max: 1000,
        multiline: true,
      ),
      isNull,
    );
    expect(
      FormValidators.text(
        'Bonjour\nCommande incomplète',
        label: 'Message',
        min: 10,
        max: 4000,
        multiline: true,
      ),
      isNull,
    );
    expect(
      FormValidators.text(
        List.filled(251, 'a').join(),
        label: 'Adresse',
        min: 5,
        max: 250,
      ),
      isNotNull,
    );
  });
}
