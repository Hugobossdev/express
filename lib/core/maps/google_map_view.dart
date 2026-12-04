import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'maps_config.dart';
import '../../theme.dart';

/// Google Map Tiles API raster tiles; no background GPS collection or native SDK required.
class GoogleMapView extends StatefulWidget {
  final MapController controller;
  final LatLng center;
  final double zoom;
  final LatLng? destination, courier;

  /// Direction the courier last moved in, degrees clockwise from north.
  final double? courierHeading;
  final List<LatLng> routePoints;

  /// Delivery perimeters drawn under the route and pins.
  final List<Polygon> polygons;
  final List<CircleMarker> circles;
  final ValueChanged<LatLng>? onSelect;
  final VoidCallback? onReady;
  const GoogleMapView({
    super.key,
    required this.controller,
    required this.center,
    this.zoom = 14,
    this.destination,
    this.courier,
    this.courierHeading,
    this.routePoints = const [],
    this.polygons = const [],
    this.circles = const [],
    this.onSelect,
    this.onReady,
  });
  @override
  State<GoogleMapView> createState() => _GoogleMapViewState();
}

class _GoogleMapViewState extends State<GoogleMapView> {
  // One tile session for the whole app (valid about two weeks); reset on retry.
  static Future<String>? _session;
  final _mapKey = GlobalKey();
  LatLng? _dragPoint;
  bool _tileError = false;
  int _retry = 0;
  String _copyright = '© Google';
  Timer? _copyrightTimer;

  static Future<String> _createSession() async {
    final response = await http
        .post(
          MapsConfig.sessionUri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'mapType': 'roadmap',
            'language': 'fr',
            'region': MapsConfig.region,
            'scale': 'scaleFactor2x',
            'highDpi': true,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final session = response.statusCode == 200
        ? (jsonDecode(response.body) as Map)['session']
        : null;
    if (session is! String || session.isEmpty) {
      // Never include the response or URL: they may echo the key.
      throw Exception('Carte indisponible.');
    }
    return session;
  }

  void _retrySession() => setState(() {
    _session = null;
    _tileError = false;
    _retry++;
  });

  // Google requires the copyright of the displayed viewport.
  void _scheduleCopyright(String session) {
    _copyrightTimer?.cancel();
    _copyrightTimer = Timer(const Duration(milliseconds: 600), () async {
      if (!mounted) return;
      try {
        final camera = widget.controller.camera;
        final bounds = camera.visibleBounds;
        final response = await http
            .get(
              MapsConfig.viewportUri(
                session,
                zoom: camera.zoom.round().clamp(0, 22),
                north: bounds.north,
                south: bounds.south,
                east: bounds.east,
                west: bounds.west,
              ),
            )
            .timeout(const Duration(seconds: 10));
        final text = response.statusCode == 200
            ? (jsonDecode(response.body) as Map)['copyright']
            : null;
        if (mounted && text is String && text.isNotEmpty) {
          setState(() => _copyright = text);
        }
      } catch (_) {
        // Keep the previous attribution; the map itself stays usable.
      }
    });
  }

  @override
  void dispose() {
    _copyrightTimer?.cancel();
    super.dispose();
  }

  void _drag(Offset global) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    setState(
      () => _dragPoint = widget.controller.camera.screenOffsetToLatLng(
        box.globalToLocal(global),
      ),
    );
  }

  // The white label stays small; the tap area around it is 48 dp.
  Widget _link(String text, String url) => Semantics(
    link: true,
    child: InkWell(
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Align(
          alignment: Alignment.bottomRight,
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            color: Colors.white.withValues(alpha: 0.92),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(text, style: const TextStyle(fontSize: 12)),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!MapsConfig.enabled) {
      return const Center(
        child: Text(
          'Google Maps non configuré. Renseigne la clé pour afficher la carte.',
        ),
      );
    }
    return FutureBuilder<String>(
      future: _session ??= _createSession(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: _retrySession,
              icon: const Icon(Icons.refresh),
              label: const Text('Carte indisponible. Réessayer'),
            ),
          );
        }
        final session = snapshot.data;
        if (session == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _map(session);
      },
    );
  }

  Widget _map(String session) {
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
            // A view-only map (tracking) must not swallow the page scroll.
            interactionOptions: InteractionOptions(
              flags: widget.onSelect == null
                  ? InteractiveFlag.none
                  : InteractiveFlag.all,
            ),
            onMapReady: () {
              widget.onReady?.call();
              _scheduleCopyright(session);
            },
            onPositionChanged: (_, __) => _scheduleCopyright(session),
            onTap: widget.onSelect == null
                ? null
                : (_, point) => widget.onSelect!(point),
          ),
          children: [
            TileLayer(
              key: ValueKey(_retry),
              urlTemplate: MapsConfig.tileUrl(session),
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
            if (widget.polygons.isNotEmpty)
              PolygonLayer(polygons: widget.polygons),
            if (widget.circles.isNotEmpty) CircleLayer(circles: widget.circles),
            if (widget.routePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: widget.routePoints,
                    color: AppColors.primary,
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
                          color: AppColors.primary,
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
                    child: Tooltip(
                      message: 'Livreur : position récente',
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const CircleAvatar(
                            backgroundColor: Colors.white,
                            child: Icon(
                              Icons.delivery_dining,
                              color: AppColors.primary,
                            ),
                          ),
                          if (widget.courierHeading != null)
                            Transform.rotate(
                              angle: widget.courierHeading! * math.pi / 180,
                              child: const Align(
                                alignment: Alignment.topCenter,
                                child: Icon(
                                  Icons.arrow_drop_up,
                                  size: 22,
                                  color: AppColors.primaryDeep,
                                ),
                              ),
                            ),
                        ],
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
          child: Container(
            color: Colors.white.withValues(alpha: 0.92),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            // Google allows the text mark when the logo is not used.
            child: const Text(
              'Google Maps',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: _link(_copyright, MapsConfig.attributionUrl),
        ),
        if (_tileError)
          Positioned(
            top: 4,
            left: 4,
            right: 4,
            child: Material(
              color: Colors.white,
              child: TextButton.icon(
                onPressed: _retrySession,
                icon: const Icon(Icons.refresh),
                label: const Text('Carte indisponible. Réessayer'),
              ),
            ),
          ),
      ],
    );
  }
}
