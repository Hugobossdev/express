import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'maps_config.dart';

/// Mapbox raster tiles; no background GPS collection or native SDK required.
class MapboxMapView extends StatefulWidget {
  final MapController controller;
  final LatLng center;
  final double zoom;
  final LatLng? destination, courier;
  final List<LatLng> routePoints;
  final ValueChanged<LatLng>? onSelect;
  final VoidCallback? onReady;
  const MapboxMapView({
    super.key,
    required this.controller,
    required this.center,
    this.zoom = 14,
    this.destination,
    this.courier,
    this.routePoints = const [],
    this.onSelect,
    this.onReady,
  });
  @override
  State<MapboxMapView> createState() => _MapboxMapViewState();
}

class _MapboxMapViewState extends State<MapboxMapView> {
  final _mapKey = GlobalKey();
  LatLng? _dragPoint;
  bool _tileError = false;
  int _retry = 0;
  void _drag(Offset global) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    setState(
      () => _dragPoint = widget.controller.camera.screenOffsetToLatLng(
        box.globalToLocal(global),
      ),
    );
  }

  Widget _link(String text, String url) => InkWell(
    onTap: () =>
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Text(text, style: const TextStyle(fontSize: 10)),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!MapsConfig.enabled) {
      return const Center(
        child: Text(
          'Mapbox non configuré. Renseigne le jeton public pour afficher la carte.',
        ),
      );
    }
    final pin = _dragPoint ?? widget.destination;
    return Stack(
      children: [
        FlutterMap(
          key: _mapKey,
          mapController: widget.controller,
          options: MapOptions(
            initialCenter: widget.center,
            initialZoom: widget.zoom,
            maxZoom: 20,
            onMapReady: widget.onReady,
            onTap: widget.onSelect == null
                ? null
                : (_, point) => widget.onSelect!(point),
          ),
          children: [
            TileLayer(
              key: ValueKey(_retry),
              urlTemplate: MapsConfig.tileUrl,
              userAgentPackageName: 'com.miadounou.express',
              maxNativeZoom: 22,
              errorTileCallback: (_, __, ___) {
                if (!_tileError && mounted) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _tileError = true);
                  });
                }
              },
            ),
            if (widget.routePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: widget.routePoints,
                    color: const Color(0xFFF45D3B),
                    strokeWidth: 5,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (pin != null)
                  Marker(
                    point: pin,
                    width: 48,
                    height: 48,
                    child: GestureDetector(
                      onPanUpdate: widget.onSelect == null
                          ? null
                          : (e) => _drag(e.globalPosition),
                      onPanEnd: widget.onSelect == null
                          ? null
                          : (_) {
                              final selected = _dragPoint;
                              setState(() => _dragPoint = null);
                              if (selected != null) {
                                widget.onSelect!(selected);
                              }
                            },
                      child: const Tooltip(
                        message: 'Adresse de livraison',
                        child: Icon(
                          Icons.location_on,
                          color: Color(0xFFF45D3B),
                          size: 42,
                        ),
                      ),
                    ),
                  ),
                if (widget.courier != null)
                  Marker(
                    point: widget.courier!,
                    width: 44,
                    height: 44,
                    child: const Tooltip(
                      message: 'Livreur : position récente',
                      child: CircleAvatar(
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.delivery_dining,
                          color: Color(0xFFF45D3B),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          left: 4,
          bottom: 4,
          child: InkWell(
            onTap: () => launchUrl(Uri.parse(MapsConfig.attributionUrl)),
            child: SvgPicture.asset(
              'assets/maps/mapbox-logo.svg',
              width: 88,
              height: 24,
              semanticsLabel: 'Mapbox',
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            color: Colors.white.withValues(alpha: 0.92),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _link('© Mapbox', MapsConfig.attributionUrl),
                _link(
                  '© OpenStreetMap',
                  MapsConfig.openStreetMapAttributionUrl,
                ),
              ],
            ),
          ),
        ),
        if (_tileError)
          Positioned(
            top: 4,
            left: 4,
            right: 4,
            child: Material(
              color: Colors.white,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _tileError = false;
                  _retry++;
                }),
                icon: const Icon(Icons.refresh),
                label: const Text('Carte indisponible. Réessayer'),
              ),
            ),
          ),
      ],
    );
  }
}
