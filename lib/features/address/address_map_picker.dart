import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:miadounou/core/maps/google_map_view.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'package:miadounou/core/maps/location_service.dart';
import 'package:miadounou/theme.dart';

import '../../core/validation/user_error_message.dart';

class AddressMapSelection {
  final MapPlace place;
  final MapCoverage coverage;
  const AddressMapSelection(this.place, this.coverage);
}

class AddressMapPicker extends StatefulWidget {
  final LatLng? initialPoint;
  const AddressMapPicker({super.key, this.initialPoint});
  @override
  State<AddressMapPicker> createState() => _AddressMapPickerState();
}

class _AddressMapPickerState extends State<AddressMapPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  final _map = MapController();
  bool _mapReady = false;
  String _token = newMapSearchSession();
  int _generation = 0;
  List<PlaceSuggestion> _suggestions = [];
  MapPlace? _place;
  MapCoverage? _coverage;
  LatLng? _point;
  String? _error;
  bool _busy = false;
  DeliveryAreas _areas = DeliveryAreas.empty;
  @override
  void initState() {
    super.initState();
    _point = widget.initialPoint;
    unawaited(_loadAreas());
  }

  // Perimeters are a visual aid: the map stays usable if they fail to load.
  Future<void> _loadAreas() async {
    try {
      final areas = await context.read<MapsRepository>().areas();
      if (!mounted) return;
      setState(() => _areas = areas);
      _showAreas();
    } catch (_) {}
  }

  // Without a pin the map opens on the whole world: frame the served zones.
  void _showAreas() {
    final points = _areas.points;
    if (!_mapReady || _point != null || points.length < 2) return;
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.all(32),
        maxZoom: 15,
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _query(String input) {
    _debounce?.cancel();
    final generation = ++_generation;
    setState(() {
      _suggestions = [];
      _place = null;
      _coverage = null;
      _point = null;
      _error = null;
      _busy = false;
    });
    if (input.trim().length < 3) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _busy = true);
      try {
        final results = await context.read<MapsRepository>().search(
          input.trim(),
          _token,
        );
        if (!mounted || generation != _generation) return;
        setState(() {
          _suggestions = results;
          if (results.isEmpty) {
            _error = 'Aucun résultat. Essaie une autre adresse ou déplace le repère.';
          }
        });
      } catch (e) {
        if (mounted && generation == _generation) {
          setState(() => _error = userErrorMessage(e));
        }
      } finally {
        if (mounted && generation == _generation) setState(() => _busy = false);
      }
    });
  }

  Future<void> _select({
    LatLng? point,
    PlaceSuggestion? suggestion,
    bool gps = false,
  }) async {
    _debounce?.cancel();
    final generation = ++_generation;
    final repo = context.read<MapsRepository>();
    setState(() {
      _busy = true;
      _error = null;
      _suggestions = [];
      _coverage = null;
      _place = null;
    });
    try {
      if (gps) point = await LocationService().current();
      MapPlace place;
      if (suggestion != null) {
        place = await repo.place(suggestion.id, _token);
        if (!mounted || generation != _generation) return;
        _token = newMapSearchSession(); // A selected place closes the Google Places billing session.
        point = place.point;
      } else {
        if (point == null) return;
        try {
          place = await repo.reverse(point);
        } catch (_) {
          place = MapPlace(point, '', '', '');
        }
      }
      final coverage = await repo.coverage(point);
      if (!mounted || generation != _generation) return;
      setState(() {
        _point = point;
        _place = place;
        _coverage = coverage;
        if (coverage.configured && coverage.zoneIds.isEmpty) {
          _error = 'Cette position est hors des zones desservies.';
        }
        if (place.address.isNotEmpty) _search.text = place.address;
      });
      if (_mapReady) _map.move(point, 16);
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _error = userErrorMessage(e));
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Position de livraison',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                  tooltip: 'Fermer',
                ),
              ],
            ),
            TextField(
              controller: _search,
              onChanged: _query,
              decoration: const InputDecoration(
                labelText: 'Rechercher une adresse',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            if (_suggestions.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView(
                  shrinkWrap: true,
                  children: _suggestions
                      .map(
                        (s) => ListTile(
                          leading: const Icon(Icons.place_outlined),
                          title: Text(s.text),
                          onTap: () => _select(suggestion: s),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: GoogleMapView(
                  controller: _map,
                  center: point ?? const LatLng(0, 0),
                  zoom: point == null ? 2 : 16,
                  destination: point,
                  polygons: [
                    for (final area in _areas.polygons)
                      Polygon(
                        points: area.outer,
                        holePointsList: area.holes,
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderColor: AppColors.primary,
                        borderStrokeWidth: 2,
                      ),
                  ],
                  circles: [
                    for (final area in _areas.circles)
                      CircleMarker(
                        point: area.center,
                        radius: area.radiusMeters,
                        useRadiusInMeter: true,
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderColor: AppColors.primary,
                        borderStrokeWidth: 2,
                      ),
                  ],
                  onReady: () {
                    _mapReady = true;
                    _showAreas();
                  },
                  onSelect: (value) => _select(point: value),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : () => _select(gps: true),
              icon: const Icon(Icons.my_location),
              label: const Text('Utiliser ma position actuelle'),
            ),
            const Text(
              'Touche la carte ou déplace le repère. Ta position n’est utilisée que si tu la demandes.',
            ),
            if (!_areas.isEmpty)
              Text(
                'Zones livrées en surbrillance (tracés © contributeurs OpenStreetMap).'
                '${_areas.zonesWithoutArea > 0 ? ' ${_areas.zonesWithoutArea} zone(s) desservie(s) sans contour restent sélectionnables dans le formulaire.' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (_coverage?.configured == false)
              const Text(
                'Les zones ne sont pas tracées sur la carte : choisis ta zone dans le formulaire.',
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    !_busy &&
                        _place != null &&
                        _coverage != null &&
                        (!_coverage!.configured ||
                            _coverage!.zoneIds.isNotEmpty)
                    ? () => Navigator.pop(
                        context,
                        AddressMapSelection(_place!, _coverage!),
                      )
                    : null,
                child: const Text('Confirmer ce repère'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
