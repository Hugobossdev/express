import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/catalog_decoder.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/mock_repositories.dart';
import 'catalog_builder_fixes_test.dart' as f;
import 'corrections_ui_test.dart' as visual;

Product classic({bool variants = false}) => Product(
  id: 'classic',
  name: 'Plat classique — test isolé',
  shortDescription: '',
  description: '',
  categoryId: 'c',
  basePrice: 2000,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  variants: variants ? f.variants : [],
);

class FailingCart extends MockCartRepository {
  bool fail = false;
  @override
  Future<void> save(List<CartItem> items) async {
    if (fail) throw const ApiException('Rupture de stock', statusCode: 409);
    await super.save(items);
  }
}

Future<void> capture(GlobalKey key, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_CATALOG_OPERATIONS')) return;
  final img =
      await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
          .toImage(pixelRatio: 1);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(
    'docs/testing/evidence/catalog-operations-20261103/$name.png',
  );
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  img.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/catalog-operations-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  test('portion and explicit option defaults decode from API and survive the product cache', () {
    final product = decodeCatalogProduct({
      'id': 'p',
      'name': 'Isolated API fixture',
      'currency': 'XOF',
      'basePriceMinor': 2000,
      'available': true,
      'configurable': true,
      'prepMinutes': 20,
      'createdAt': '2026-11-03T00:00:00Z',
      'updatedAt': '2026-11-03T00:00:00Z',
      'metadata': {'portion': 'Portion saisie en cuisine'},
      'modifierGroups': [
        {
          'id': 'drink',
          'title': 'Boisson',
          'selection': 'single',
          'min': 1,
          'max': 1,
          'options': [
            {
              'id': 'water',
              'label': 'Eau',
              'available': true,
              'isDefault': true,
              'priceDelta': 0,
            },
          ],
        },
      ],
    });
    final cached = Product.fromJson(product.toJson());
    expect(cached.portion, 'Portion saisie en cuisine');
    expect(cached.modifierGroups.single.options.single.isDefault, isTrue);
  });
  testWidgets(
    'builder network failure has a retry and does not pretend the product disappeared',
    (tester) async {
      final catalog = CatalogController(MockCatalogRepository())
        ..state = LoadState.error;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: catalog,
          child: const MaterialApp(home: FoodBuilderPage(productId: 'p')),
        ),
      );
      expect(find.text('Catalogue indisponible'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
      expect(find.text('Composition indisponible'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      catalog.dispose();
    },
  );
  test('explicit defaults precede the first option and survive cache serialization', () {
    const group = ModifierGroup(
      id: 'drink',
      title: 'Boisson',
      selection: ModifierSelection.single,
      min: 1,
      max: 1,
      step: 1,
      options: [
        ModifierOption(id: 'juice', label: 'Jus'),
        ModifierOption(id: 'water', label: 'Eau', isDefault: true),
      ],
    );
    final decoded = ModifierGroup.fromJson(group.toJson());
    final choices = ModifierChoices([decoded])..applyDefaults();
    expect(choices.inGroup('drink'), {'water'});
    expect(choices.complete, isTrue);
  });
  test('classic note/variant replacement keeps the original on failure and rejects concurrent edits', () async {
    final repo = FailingCart();
    final cart = CartController(cart: repo, pricing: f.ImmediatePrices());
    await cart.init();
    final original = CartItem.fromBuilder(
      id: 'line',
      product: classic(variants: true),
      variant: f.variants.first,
      modifiers: [],
      quantity: 2,
      note: 'Sans oignon',
    );
    await cart.addItem(original);
    final edit =
        FoodBuilderController(classic(variants: true), initialItem: original)
          ..setInstructions('Sauce à part')
          ..setVariant(f.variants.last);
    repo.fail = true;
    await expectLater(
      cart.replaceItem(original, edit.buildCartItem()),
      throwsA(isA<ApiException>()),
    );
    expect(cart.items.single.toJson(), original.toJson());
    repo.fail = false;
    await cart.replaceItem(original, edit.buildCartItem());
    expect(cart.items.single.note, 'Sauce à part');
    expect(cart.items.single.variantId, 'large');
    expect(cart.items.single.id, 'line');
    await expectLater(
      cart.replaceItem(original, edit.buildCartItem()),
      throwsA(isA<ApiException>()),
    );
    cart.dispose();
    edit.dispose();
  });
  for (final width in [390.0, 1280.0]) {
    testWidgets('classic cart edit, cancellation and save fit at $width', (
      t,
    ) async {
      t.view.physicalSize = Size(width, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final product = classic();
      final repo = MockCartRepository();
      final cart = CartController(cart: repo, pricing: f.ImmediatePrices());
      await cart.init();
      final original = CartItem.fromBuilder(
        id: 'line',
        product: product,
        variant: null,
        modifiers: [],
        quantity: 2,
        note: 'Sans oignon',
      );
      await cart.addItem(original);
      final catalog = CatalogController(MockCatalogRepository())
        ..products = [product]
        ..state = LoadState.ready;
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final router = GoRouter(
        initialLocation: '/panier',
        routes: [
          GoRoute(path: '/panier', builder: (_, s) => const CartPage()),
          GoRoute(
            path: '/food-builder/:id',
            builder: (_, s) =>
                FoodBuilderPage(productId: product.id, cartItemId: 'line'),
          ),
        ],
      );
      final key = GlobalKey();
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider.value(value: catalog),
            ChangeNotifierProvider.value(value: session),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp.router(theme: lightTheme, routerConfig: router),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Modifier'), findsOneWidget);
      // The card offers the ordinary edit route for a product without options/variants.
      await t.tap(find.text('Modifier'));
      await t.pumpAndSettle();
      expect(find.text('Composition indisponible'), findsNothing);
      expect(find.text('Sans oignon'), findsOneWidget);
      await t.runAsync(() => capture(key, 'classic-edit-${width.toInt()}'));
      expect(t.takeException(), isNull);
      await t.tap(find.byIcon(Icons.close));
      await t.pumpAndSettle();
      expect(cart.items.single.toJson(), original.toJson());
      await t.tap(find.text('Modifier'));
      await t.pumpAndSettle();
      await t.enterText(
        find.widgetWithText(TextField, 'Instructions pour la cuisine'),
        'Sauce séparée',
      );
      await t.ensureVisible(find.text('Enregistrer la composition'));
      await t.tap(find.text('Enregistrer la composition'));
      await t.pumpAndSettle();
      expect(cart.items.single.note, 'Sauce séparée');
      expect(cart.items.single.id, original.id);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      router.dispose();
      cart.dispose();
      catalog.dispose();
      session.dispose();
    });
  }
}
