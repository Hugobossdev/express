import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';
import 'package:miadounou/features/support/support_pages.dart';
import 'package:provider/provider.dart';

import 'fixtures/mock_repositories.dart';

class _Repo extends MockSupportRepository {
  _Repo(this.contact);
  final BusinessContact? contact; // null: the server fails

  @override
  Future<BusinessContact> fetchBusinessContact() async =>
      contact ?? (throw Exception('offline'));
}

const _call = Key('help-call');
const _whatsapp = Key('help-whatsapp');
const _email = Key('help-email');
const _title = 'Besoin d\'aide immédiate ?';

/// Mounts the help centre for a signed-out customer and scrolls to the card.
Future<List<Uri>> _open(
  WidgetTester tester,
  BusinessContact? contact, {
  bool launched = true,
}) async {
  final opened = <Uri>[];
  final support = SupportController(_Repo(contact));
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  );
  addTearDown(() {
    support.dispose();
    session.dispose();
  });
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: support),
        ChangeNotifierProvider.value(value: session),
      ],
      child: MaterialApp(
        home: HelpCenterPage(
          launch: (uri) async {
            opened.add(uri);
            return launched;
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text(_title),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  return opened;
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  const full = BusinessContact(
    phone: '+2250700000000',
    email: 'aide@miadounou.ci',
  );

  testWidgets('a signed-out customer sees the three contact buttons', (
    tester,
  ) async {
    await _open(tester, full);
    expect(find.byKey(_call), findsOneWidget);
    expect(find.byKey(_whatsapp), findsOneWidget);
    expect(find.byKey(_email), findsOneWidget);
  });

  testWidgets('each button opens its link', (tester) async {
    final opened = await _open(tester, full);
    await _tap(tester, _call);
    await _tap(tester, _whatsapp);
    await _tap(tester, _email);
    expect(opened.map((u) => u.toString()), [
      'tel:+2250700000000',
      'https://wa.me/2250700000000',
      'mailto:aide@miadounou.ci',
    ]);
  });

  testWidgets('blank values show no button', (tester) async {
    await _open(
      tester,
      BusinessContact.fromJson({'phone': '  ', 'email': ''}),
    );
    expect(find.byKey(_call), findsNothing);
    expect(find.byKey(_whatsapp), findsNothing);
    expect(find.byKey(_email), findsNothing);
  });

  testWidgets('a server failure leaves the card as it was', (tester) async {
    await _open(tester, null);
    expect(find.text(_title), findsOneWidget);
    expect(find.byKey(_call), findsNothing);
    expect(find.byKey(_email), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('an email alone shows only the email button', (tester) async {
    await _open(tester, const BusinessContact(email: 'aide@miadounou.ci'));
    expect(find.byKey(_email), findsOneWidget);
    expect(find.byKey(_call), findsNothing);
    expect(find.byKey(_whatsapp), findsNothing);
  });

  testWidgets('the three buttons fit a 320 px screen', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, full);
    expect(find.byKey(_email), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a link nothing can open tells the customer', (tester) async {
    await _open(tester, full, launched: false);
    await tester.ensureVisible(find.byKey(_call));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_call));
    await tester.pump();
    expect(find.text('Impossible d’ouvrir l’application.'), findsOneWidget);
  });
}
