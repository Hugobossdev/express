import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/features/orders/order_tracking_page.dart';

void main() {
  const online = 'Notre équipe va te contacter pour la suite.';
  const cash = 'Ta commande est annulée, rien ne t’a été encaissé.';

  test('each reason has its own sentence, then the next step', () {
    const reasons = {
      'CUSTOMER_UNREACHABLE': 'Le livreur n’a pas pu te joindre.',
      'ADDRESS_ISSUE': 'Le livreur n’a pas trouvé l’adresse.',
      'DAMAGED_ORDER': 'La commande a été abîmée pendant la livraison.',
      'OTHER': 'La livraison n’a pas pu aboutir.',
    };
    reasons.forEach((reason, why) {
      expect(deliveryFailureMessage(reason, cash: false), '$why $online');
      expect(deliveryFailureMessage(reason, cash: true), '$why $cash');
    });
  });

  test('a missing or unknown reason reads as other', () {
    for (final reason in [null, '', 'SOMETHING_NEW']) {
      expect(
        deliveryFailureMessage(reason, cash: false),
        'La livraison n’a pas pu aboutir. $online',
      );
    }
  });

  testWidgets('the failure box shows the message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderTimeline(
          currentStep: -1,
          failed: true,
          failureMessage: deliveryFailureMessage('ADDRESS_ISSUE', cash: true),
        ),
      ),
    );
    expect(find.text('Échec de livraison'), findsOneWidget);
    expect(
      find.text('Le livreur n’a pas trouvé l’adresse. $cash'),
      findsOneWidget,
    );
  });
}
