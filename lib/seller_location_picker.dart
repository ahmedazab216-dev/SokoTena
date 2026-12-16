import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Private seller-location picker. Coordinates are returned to the caller and
/// must only be persisted in the owner-only seller_private_locations table.
class SellerLocationPickerPage extends StatefulWidget {
  const SellerLocationPickerPage({super.key, this.initialLatitude, this.initialLongitude});

  final double? initialLatitude;
  final double? initialLongitude;

  @override
  State<SellerLocationPickerPage> createState() => _SellerLocationPickerPageState();
}

class _SellerLocationPickerPageState extends State<SellerLocationPickerPage> {
  static const LatLng _darEsSalaam = LatLng(-6.7924, 39.2083);
  GoogleMapController? _mapController;
  LatLng? _selected;
  bool _locating = false;

  LatLng get _initial => widget.initialLatitude != null && widget.initialLongitude != null
      ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
      : _darEsSalaam;

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) throw StateError('Turn on device location services and try again.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw StateError('Location permission was not granted.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw StateError('Location permission is blocked. Enable it in Android app settings.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final point = LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() => _selected = point);
      await _mapController?.animateCamera(CameraUpdate.newLatLngZoom(point, 16));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Bad state: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final marker = _selected;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pin your seller location'),
        actions: [
          IconButton(
            tooltip: 'Use current GPS location',
            onPressed: _locating ? null : _useCurrentLocation,
            icon: _locating
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Move the map and tap the exact point for your shop or pickup area. '
              'Your precise pin is private and is not shown on your public profile.',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: _initial, zoom: 12),
              onMapCreated: (controller) => _mapController = controller,
              onTap: (point) => setState(() => _selected = point),
              markers: marker == null
                  ? const <Marker>{}
                  : {Marker(markerId: const MarkerId('seller-private-pin'), position: marker)},
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: true,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: marker == null ? null : () => Navigator.of(context).pop(marker),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Use this private location'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<LatLng?> showSellerLocationPicker(
  BuildContext context, {
  double? initialLatitude,
  double? initialLongitude,
}) {
  return Navigator.of(context).push<LatLng>(
    MaterialPageRoute(
      builder: (_) => SellerLocationPickerPage(
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
      ),
    ),
  );
}
