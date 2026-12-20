import 'dart:async';

import 'package:flutter/material.dart';
import 'package:miadounou/core/utils/formatters.dart';

import 'package:latlong2/latlong.dart';

import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:miadounou/core/maps/google_map_view.dart';

import 'package:miadounou/core/maps/maps_repository.dart';

import 'package:miadounou/core/maps/maps_config.dart';

import 'package:miadounou/core/models/order_models.dart';

import 'package:miadounou/theme.dart';

/// Courier moves shorter than this are GPS noise, not a direction.
const _headingMinMeters = 15.0;

/// Direction from [from] to [to] in degrees clockwise from north, or null
/// when the two real positions are too close to tell a direction.
double? courierBearing(LatLng from, LatLng to) {
  const distance = Distance();
  if (distance.as(LengthUnit.Meter, from, to) < _headingMinMeters) return null;
  return (distance.bearing(from, to) + 360) % 360;
}

/// "à l'instant" / "il y a 40 s" / "il y a 3 min" for a GPS fix.
String courierFixAge(DateTime recordedAt, DateTime now) {
  final seconds = now.difference(recordedAt).inSeconds;
  if (seconds < 15) return 'Position du livreur relevée à l’instant';
  if (seconds < 60) return 'Position du livreur relevée il y a $seconds s';
  return 'Position du livreur relevée il y a ${seconds ~/ 60} min';
}

class DeliveryMap extends StatefulWidget {
  final CustomerOrder order;

  final TrackingSnapshot? position;

  const DeliveryMap({super.key, required this.order, this.position});

  @override
  State<DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<DeliveryMap> with WidgetsBindingObserver {
  bool _paused = false;

  final _map = MapController();
  bool _mapReady = false;

  DeliveryRoute? _route;

  String? _routeError;

  Timer? _timer;

  bool _loading = false;

  int _generation = 0;

  DateTime? _lastAttempt;

  /// Last position that set the heading, and the heading itself: both come
  /// from real fixes only, and reset when the courier position goes away.
  LatLng? _anchor;
  double? _heading;

  void _trackHeading() {
    final courier = _courier;
    if (courier == null) {
      _anchor = null;
      _heading = null;
      return;
    }
    final anchor = _anchor;
    if (anchor == null) {
      _anchor = courier;
      return;
    }
    final bearing = courierBearing(anchor, courier);
    if (bearing != null) {
      _heading = bearing;
      _anchor = courier;
    }
  }

  LatLng? _valid(double? lat, double? lng) =>
      lat != null &&
          lng != null &&
          lat.isFinite &&
          lng.isFinite &&
          lat.abs() <= 90 &&
          lng.abs() <= 180
      ? LatLng(lat, lng)
      : null;

  LatLng? get _courier {
    final snapshot = widget.position;

    final timestamp = snapshot?.recordedAt;

    if (timestamp == null ||
        DateTime.now().difference(timestamp).inSeconds > 300 ||
        timestamp.isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return null;
    }

    return _valid(snapshot?.courierLatitude, snapshot?.courierLongitude);
  }

  LatLng? get _destination =>
      _valid(widget.order.address.latitude, widget.order.address.longitude);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trackHeading();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshRoute());
    });

    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;

      setState(() {
        if (_courier == null) _route = null;
        _trackHeading();
      });

      unawaited(_refreshRoute());
    });
  }

  @override
  void didUpdateWidget(covariant DeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_courier == null || oldWidget.order.id != widget.order.id) {
      _generation++;
      _route = null;
    }

    if (oldWidget.order.id != widget.order.id) {
      _lastAttempt = null;
      _anchor = null;
      _heading = null;
    }
    _trackHeading();

    unawaited(_refreshRoute());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _paused = state != AppLifecycleState.resumed;
    if (!_paused) unawaited(_refreshRoute());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _timer?.cancel();
    _map.dispose();
    super.dispose();
  }

  Future<void> _refreshRoute({bool force = false}) async {
    if (!MapsConfig.enabled ||
        _paused ||
        _loading ||
        _courier == null ||
        _destination == null) {
      return;
    }

    if (!force &&
        _lastAttempt != null &&
        DateTime.now().difference(_lastAttempt!).inSeconds < 60) {
      return;
    }

    final generation = ++_generation;

    _lastAttempt = DateTime.now();

    _loading = true;

    try {
      final route = await context.read<MapsRepository>().route(widget.order.id);

      if (!mounted || generation != _generation || _courier == null) return;

      setState(() {
        _route = route;
        _routeError = route == null
            ? 'Itinéraire indisponible actuellement.'
            : null;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _route = null;
          _routeError = 'Itinéraire indisponible. Réessaie.';
        });
      }
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final courier = _courier, destination = _destination;

    final center = courier ?? destination;
    final route = _route;

    // No courier position yet (most of the order's life): a full map would
    // only show the customer's own address, so a short note is clearer.
    if (!MapsConfig.enabled || center == null || courier == null) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.m),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.map_outlined,
              size: 20,
              color: AppColors.primaryDeep,
            ),
            const SizedBox(width: AppSpacing.s + 4),
            Expanded(
              child: Text(
                !MapsConfig.enabled
                    ? 'Carte indisponible. Le suivi des statuts reste disponible.'
                    : 'La position du livreur s’affichera ici pendant la livraison.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.text, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 260,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: GoogleMapView(
              controller: _map,
              center: center,
              zoom: 14,
              destination: destination,
              courier: courier,
              courierHeading: _heading,
              routePoints: route?.points ?? const [],
              onReady: () => _mapReady = true,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                courierFixAge(widget.position!.recordedAt!, DateTime.now()),
              ),
            ),
            IconButton(
              tooltip: 'Recentrer',
              onPressed: () => _mapReady ? _map.move(center, 14) : null,
              icon: const Icon(Icons.center_focus_strong),
            ),
          ],
        ),
        if (route != null)
          Text(
            '${(route.distanceMeters / 1000).toStringAsFixed(1)} km · environ ${(route.durationSeconds / 60).ceil()} min de trajet estimé · arrivée estimée vers ${Formatters.time(route.computedAt.add(Duration(seconds: route.durationSeconds)))}',
          ),
        if (_routeError != null)
          TextButton(
            onPressed: () => _refreshRoute(force: true),
            child: Text(_routeError!),
          ),
      ],
    );
  }
}
