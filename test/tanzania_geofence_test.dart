import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sokotena/tanzania_geofence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TanzaniaGeofence geofence;

  setUpAll(() async {
    geofence = await TanzaniaGeofence.load();
  });

  test('accepts mainland Tanzania locations', () {
    expect(geofence.contains(const LatLng(-6.7924, 39.2083)), isTrue); // Dar es Salaam
    expect(geofence.contains(const LatLng(-6.163, 35.751)), isTrue); // Dodoma
  });

  test('accepts Zanzibar and Pemba islands', () {
    expect(geofence.contains(const LatLng(-6.1659, 39.2026)), isTrue); // Zanzibar
    expect(geofence.contains(const LatLng(-5.05, 39.75)), isTrue); // Pemba
  });

  test('rejects points in neighboring countries and outside the boundary', () {
    expect(geofence.contains(const LatLng(-1.2864, 36.8172)), isFalse); // Nairobi
    expect(geofence.contains(const LatLng(-4.0435, 39.6682)), isFalse); // Mombasa
    expect(geofence.contains(const LatLng(0.3476, 32.5825)), isFalse); // Kampala
    expect(geofence.contains(const LatLng(-6.0, 41.0)), isFalse); // Indian Ocean
  });

  test('renders all seven polygon components on the map', () {
    expect(geofence.mapPolygons.length, 7);
  });
}
