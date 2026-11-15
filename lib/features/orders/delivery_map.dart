import 'dart:async';

import 'package:flutter/material.dart';

import 'package:latlong2/latlong.dart';

import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:miadounou/core/maps/google_map_view.dart';

import 'package:miadounou/core/maps/maps_repository.dart';

import 'package:miadounou/core/maps/maps_config.dart';

import 'package:miadounou/core/models/order_models.dart';

import 'package:miadounou/theme.dart';

class DeliveryMap extends StatefulWidget {
  final DemoOrder order;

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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshRoute());
    });

    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;

      setState(() {
        if (_courier == null) _route = null;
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

    if (oldWidget.order.id != widget.order.id) _lastAttempt = null;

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
          _routeError = 'Itinéraire indisponible. Réessayez.';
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

    final route = courier == null ? null : _route;

    if (!MapsConfig.enabled || center == null) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.m),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.map_outlined, size: 20, color: AppColors.action),
            const SizedBox(width: AppSpacing.s + 4),
            Expanded(
              child: Text(
                !MapsConfig.enabled
                    ? 'Google Maps indisponible ou non configuré. Le suivi des statuts reste disponible.'
                    : 'Aucune position GPS disponible pour cette commande.',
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
              routePoints: route?.points ?? const [],
              onReady: () => _mapReady = true,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                courier == null
                    ? 'Position du livreur indisponible ou ancienne'
                    : 'Position GPS récente · consentement actif',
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
            '${(route.distanceMeters / 1000).toStringAsFixed(1)} km · environ ${(route.durationSeconds / 60).ceil()} min de trajet estimé · arrivée estimée vers ${TimeOfDay.fromDateTime(route.computedAt.add(Duration(seconds: route.durationSeconds)).toLocal()).format(context)}',
          ),
        if (_routeError != null && courier != null)
          TextButton(
            onPressed: () => _refreshRoute(force: true),
            child: Text(_routeError!),
          ),
      ],
    );
  }
}
