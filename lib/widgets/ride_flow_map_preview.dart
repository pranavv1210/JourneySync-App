import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/geocoding_service.dart';
import '../services/routing_service.dart';
import '../theme/app_theme.dart';
import 'openstreetmap_layers.dart';

class RideFlowMapPreview extends StatefulWidget {
  const RideFlowMapPreview({
    super.key,
    required this.title,
    required this.subtitle,
    required this.readEndpoints,
  });

  final String title;
  final String subtitle;
  final (String, String) Function() readEndpoints;

  @override
  State<RideFlowMapPreview> createState() => _RideFlowMapPreviewState();
}

class _RideFlowMapPreviewState extends State<RideFlowMapPreview> {
  LatLng? _start;
  LatLng? _destination;
  RoadRoute? _route;
  bool _loading = false;
  int _revision = 0;
  String? _message;

  Future<void> _preview() async {
    final (from, to) = widget.readEndpoints();
    if (from.trim().isEmpty || to.trim().isEmpty) {
      setState(() => _message = 'Enter a meeting point and destination first.');
      return;
    }
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final locations = await GeocodingService().resolveAll([from, to]);
      final start = locations[from.trim()];
      final end = locations[to.trim()];
      final route =
          start != null && end != null
              ? await RoutingService().fetchRoute(start, end)
              : null;
      if (!mounted) return;
      setState(() {
        _start = start;
        _destination = end;
        _route = route;
        _revision++;
        if (start == null || end == null) {
          _message = 'Check the meeting point or destination and try again.';
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = [
      if (_start != null) _start!,
      if (_destination != null) _destination!,
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (points.isNotEmpty)
            SizedBox(
              height: 156,
              child: FlutterMap(
                key: ValueKey(_revision),
                options: MapOptions(
                  initialCenter: points.first,
                  initialZoom: 13,
                  initialCameraFit:
                      points.length > 1
                          ? CameraFit.coordinates(
                            coordinates: _route?.points ?? points,
                            padding: const EdgeInsets.all(24),
                            maxZoom: 15,
                          )
                          : null,
                ),
                children: [
                  openStreetMapTiles(),
                  if (_route case final RoadRoute route)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route.points,
                          strokeWidth: 4,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (_start case final LatLng point)
                        Marker(
                          point: point,
                          child: const Icon(
                            Icons.trip_origin,
                            color: AppColors.success,
                          ),
                        ),
                      if (_destination case final LatLng point)
                        Marker(
                          point: point,
                          child: const Icon(
                            Icons.location_on,
                            color: AppColors.primary,
                          ),
                        ),
                    ],
                  ),
                  const OpenStreetMapCredit(),
                ],
              ),
            ),
          ListTile(
            title: Text(widget.title),
            subtitle: Text(_message ?? widget.subtitle),
            trailing: IconButton(
              tooltip: 'Preview route',
              onPressed: _loading ? null : _preview,
              icon:
                  _loading
                      ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.route_outlined),
            ),
          ),
        ],
      ),
    );
  }
}
