import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'package:miadounou/features/address/address_map_picker.dart';

class FakePlaces extends MapsRepository {
  @override
  Future<List<PlaceSuggestion>> search(String input, String token) async =>
      input == 'Adresse A'
      ? [const PlaceSuggestion('place-a', 'Resultat A')]
      : [];
  @override
  Future<MapPlace> place(String id, String token) async =>
      const MapPlace(LatLng(1, 2), 'Adresse A', 'Ville', 'Quartier');
  @override
  Future<MapCoverage> coverage(LatLng point) async =>
      const MapCoverage(false, []);
  @override
  Future<MapPlace> reverse(LatLng point) async => MapPlace(point, '', '', '');
  @override
  Future<DeliveryRoute?> route(String id) async => null;
}

void main() {
  testWidgets(
    'New search invalidates the selected pin before debounce and after empty results',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        Provider<MapsRepository>.value(
          value: FakePlaces(),
          child: const MaterialApp(home: Scaffold(body: AddressMapPicker())),
        ),
      );
      final field = find.byType(TextField);
      await tester.enterText(field, 'Adresse A');
      await tester.pump(const Duration(milliseconds: 401));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resultat A'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull,
      );
      await tester.enterText(field, 'Adresse B');
      await tester.pump();
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      await tester.pump(const Duration(milliseconds: 401));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
    },
  );
}
