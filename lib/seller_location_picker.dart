import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'tanzania_geofence.dart';

/// Private seller-location picker. Coordinates are returned to the caller and
/// must only be persisted in the owner-only seller_private_locations table.
class SellerLocationPickerPage extends StatefulWidget {
  const SellerLocationPickerPage({super.key, this.initialLatitude, this.initialLongitude, this.languageCode = 'en'});

  final String languageCode;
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
  bool _boundaryLoading = true;
  String? _boundaryError;
  TanzaniaGeofence? _geofence;

  @override
  void initState() {
    super.initState();
    _loadBoundary();
  }

  Future<void> _loadBoundary() async {
    try {
      final boundary = await TanzaniaGeofence.load();
      if (!mounted) return;
      setState(() {
        _geofence = boundary;
        _boundaryLoading = false;
        if (widget.initialLatitude != null && widget.initialLongitude != null) {
          final initial = LatLng(widget.initialLatitude!, widget.initialLongitude!);
          _selected = boundary.contains(initial) ? initial : null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _boundaryLoading = false;
        _boundaryError = error.toString();
        _selected = null;
      });
    }
  }

  bool _isInsideTanzania(LatLng point) =>
      _geofence?.contains(point) == true && _boundaryError == null;

  String _text(String en, String sw, String fr, String ar) => switch (widget.languageCode) {
    'sw' => sw, 'fr' => fr, 'ar' => ar, _ => en,
  };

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
      if (!_isInsideTanzania(point)) {
        throw StateError(_boundaryError == null
          ? 'Your GPS position is outside Tanzania. Select a location inside the country.'
          : 'Tanzania boundary data could not be loaded. Location selection is disabled.');
      }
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
        title: Text(_text('Pin your seller location', 'Weka alama ya eneo la biashara', 'Épinglez votre emplacement vendeur', 'حدد موقع متجرك على الخريطة')),
        actions: [
          IconButton(
            tooltip: _text('Use current GPS location', 'Tumia eneo la sasa la GPS', 'Utiliser la position GPS actuelle', 'استخدم موقع GPS الحالي'),
            onPressed: _locating ? null : _useCurrentLocation,
            icon: _locating
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _text('Choose a point inside the Tanzania boundary. Your precise pin is private and is not shown on your public profile.', 'Chagua eneo ndani ya mipaka ya Tanzania. Alama yako kamili ni ya faragha na haitaonekana kwenye wasifu wa umma.', 'Choisissez un point à l’intérieur des frontières de la Tanzanie. Votre position précise reste privée.', 'اختر نقطة داخل حدود تنزانيا. موقعك الدقيق خاص ولن يظهر في ملفك العام.'),
              textAlign: TextAlign.center,
            ),
          ),
          if (_boundaryLoading) const LinearProgressIndicator(),
          if (_boundaryError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                _text('Boundary data failed to load. Location selection is disabled.', 'Imeshindwa kupakia mipaka. Uteuzi wa eneo umezimwa.', 'Échec du chargement des limites. La sélection est désactivée.', 'تعذر تحميل بيانات الحدود. تم تعطيل اختيار الموقع.'),
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: _initial, zoom: 12),
              onMapCreated: (controller) => _mapController = controller,
              onTap: (point) {
                if (!_isInsideTanzania(point)) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(_text(
                      'Choose a point inside Tanzania.',
                      'Chagua eneo ndani ya Tanzania.',
                      'Choisissez un point en Tanzanie.',
                      'اختر نقطة داخل تنزانيا.',
                    )),
                  ));
                  return;
                }
                setState(() => _selected = point);
              },
              polygons: _geofence?.mapPolygons ?? const <Polygon>{},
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
                  onPressed: marker == null || _boundaryLoading || _boundaryError != null || !_isInsideTanzania(marker) ? null : () => Navigator.of(context).pop(marker),
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(_text('Use this private location', 'Tumia eneo hili la faragha', 'Utiliser cet emplacement privé', 'استخدم هذا الموقع الخاص')),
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
  String languageCode = 'en',
}) {
  return Navigator.of(context).push<LatLng>(
    MaterialPageRoute(
      builder: (_) => SellerLocationPickerPage(
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
        languageCode: languageCode,
      ),
    ),
  );
}
