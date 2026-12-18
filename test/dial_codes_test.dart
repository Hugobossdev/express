import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/form_validators.dart';
import 'package:miadounou/features/account/contact_change_page.dart';
import 'package:miadounou/features/auth/phone_login_page.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/mock_repositories.dart';

Future<List<String>> _dialCodes(WidgetTester tester, Widget page) async {
  final auth = MockAuthRepository();
  final session = SessionController(
    auth: auth,
    delivery: MockDeliveryRepository(),
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: auth),
        ChangeNotifierProvider.value(value: session),
      ],
      child: MaterialApp(theme: lightTheme, home: page),
    ),
  );
  await tester.pumpAndSettle();
  if (page is PhoneLoginPage) {
    await tester.tap(find.text('SMS'));
    await tester.pumpAndSettle();
  }
  final dropdown = tester.widget<DropdownButton<String>>(
    find.byType(DropdownButton<String>),
  );
  final codes = [for (final item in dropdown.items!) item.value!];
  await tester.pumpWidget(const SizedBox.shrink());
  session.dispose();
  return codes;
}

void main() {
  testWidgets(
    'UX-02 : connexion et changement de numéro partagent les indicatifs',
    (tester) async {
      final login = await _dialCodes(tester, const PhoneLoginPage());
      final change = await _dialCodes(
        tester,
        const ContactChangePage(email: false),
      );
      expect(login, kSupportedDialCodes);
      expect(change, kSupportedDialCodes);
      expect(change, contains('+233'));
    },
  );
}
