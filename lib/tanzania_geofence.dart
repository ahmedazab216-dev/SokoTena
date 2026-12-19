import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Tanzania ADM0 point-in-polygon validation shared by the seller map picker.
/// The same source geometry is installed in the database migration trigger.
class TanzaniaGeofence {
  TanzaniaGeofence._(this._polygons);

  final List<List<List<LatLng>>> _polygons;

  static Future<TanzaniaGeofence> load() async {
    final raw = await rootBundle.loadString('assets/geo/tanzania_adm0.geojson');
    return TanzaniaGeofence.fromGeoJson(raw);
  }

  factory TanzaniaGeofence.fromGeoJson(String raw) {
    final feature = jsonDecode(raw) as Map<String, dynamic>;
    final geometry = feature['geometry'] as Map<String, dynamic>;
    if (geometry['type'] != 'MultiPolygon') {
      throw const FormatException('Tanzania boundary must be a MultiPolygon.');
    }
    final coordinates = geometry['coordinates'] as List<dynamic>;
    final polygons = coordinates.map((polygon) {
      return (polygon as List<dynamic>).map((ring) {
        return (ring as List<dynamic>).map((point) {
          final pair = point as List<dynamic>;
          final longitude = (pair[0] as num).toDouble();
          final latitude = (pair[1] as num).toDouble();
          return LatLng(latitude, longitude);
        }).toList(growable: false);
      }).toList(growable: false);
    }).toList(growable: false);
    if (polygons.isEmpty || polygons.any((polygon) => polygon.isEmpty || polygon.first.length < 4)) {
      throw const FormatException('Tanzania boundary geometry is incomplete.');
    }
    return TanzaniaGeofence._(polygons);
  }

  Set<Polygon> get mapPolygons => {
    for (var index = 0; index < _polygons.length; index++)
      Polygon(
        polygonId: PolygonId('tanzania-adm0-$index'),
        points: _polygons[index].first,
        strokeWidth: 2,
        strokeColor: const Color(0xFF168A35),
        fillColor: const Color(0x33168A35),
        geodesic: false,
      ),
  };

  bool contains(LatLng point) {
    for (final polygon in _polygons) {
      if (!_containsPointInRing(point, polygon.first)) continue;
      var insideHole = false;
      for (final hole in polygon.skip(1)) {
        if (_containsPointInRing(point, hole)) {
          insideHole = true;
          break;
        }
      }
      if (!insideHole) return true;
    }
    return false;
  }

  bool _containsPointInRing(LatLng point, List<LatLng> ring) {
    final x = point.longitude;
    final y = point.latitude;
    var inside = false;
    const epsilon = 1e-10;

    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final xi = ring[i].longitude;
      final yi = ring[i].latitude;
      final xj = ring[j].longitude;
      final yj = ring[j].latitude;

      final cross = (x - xi) * (yj - yi) - (y - yi) * (xj - xi);
      if (cross.abs() <= epsilon &&
          x >= (xi < xj ? xi : xj) - epsilon &&
          x <= (xi > xj ? xi : xj) + epsilon &&
          y >= (yi < yj ? yi : yj) - epsilon &&
          y <= (yi > yj ? yi : yj) + epsilon) {
        return true;
      }

      if ((yi > y) != (yj > y)) {
        final crossingX = (xj - xi) * (y - yi) / (yj - yi) + xi;
        if (x < crossingX) inside = !inside;
      }
    }
    return inside;
  }
}
