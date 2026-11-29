import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class FuelStation {
  const FuelStation({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.brand,
  });

  final String name;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final String brand;
}

class FuelService {
  Future<List<FuelStation>> fetchNearbyFuelStations({
    double? latitude,
    double? longitude,
  }) async {
    double lat;
    double lng;

    if (latitude != null && longitude != null) {
      lat = latitude;
      lng = longitude;
    } else {
      final pos = await _resolvePosition();
      if (pos == null) {
        return const <FuelStation>[];
      }
      lat = pos.latitude;
      lng = pos.longitude;
    }

    try {
      // Overpass API Query for amenity=fuel within 8000 meters (8km)
      final query =
          '[out:json][timeout:5];node["amenity"="fuel"](around:8000,$lat,$lng);out body;';
      final uri = Uri.https('overpass-api.de', '/api/interpreter', {
        'data': query,
      });

      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return const <FuelStation>[];
      }

      return parseResponse(response.body, latitude: lat, longitude: lng);
    } catch (e) {
      debugPrint("Fuel stations query error: $e");
      return const <FuelStation>[];
    }
  }

  @visibleForTesting
  static List<FuelStation> parseResponse(
    String body, {
    required double latitude,
    required double longitude,
  }) {
    try {
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) {
        return const <FuelStation>[];
      }

      final elements = data['elements'] as List?;
      if (elements == null || elements.isEmpty) {
        return const <FuelStation>[];
      }

      final stations = <FuelStation>[];
      for (final element in elements) {
        if (element is! Map<String, dynamic>) continue;
        final elementLat = (element['lat'] as num?)?.toDouble();
        final elementLng = (element['lon'] as num?)?.toDouble();
        if (elementLat == null || elementLng == null) continue;

        final tags = element['tags'] as Map<String, dynamic>? ?? {};
        final name =
            tags['name']?.toString() ??
            tags['brand']?.toString() ??
            "Fuel Station";
        final brand = tags['brand']?.toString() ?? "Independent";

        // Calculate distance
        final dist =
            Geolocator.distanceBetween(
              latitude,
              longitude,
              elementLat,
              elementLng,
            ) /
            1000.0;

        stations.add(
          FuelStation(
            name: name,
            latitude: elementLat,
            longitude: elementLng,
            distanceKm: dist,
            brand: brand,
          ),
        );
      }

      // Sort by distance
      stations.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      return stations.take(6).toList();
    } catch (_) {
      return const <FuelStation>[];
    }
  }

  Future<void> navigateTo(double lat, double lng) async {
    final googleMapsUrl = Uri.parse(
      "https://www.google.com/maps/search/?api=1&query=$lat,$lng",
    );
    if (await canLaunchUrl(googleMapsUrl)) {
      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
    } else {
      throw Exception("Could not open maps application");
    }
  }

  Future<Position?> _resolvePosition() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 4),
        ),
      );
    } catch (_) {
      return null;
    }
  }
}
