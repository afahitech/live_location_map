import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({Key? key}) : super(key: key);

  @override
  State createState() => _MapScreenState();
}

class _MapScreenState extends State {
  GoogleMapController? _mapController;
  Timer? _locationTimer;

  // Initial camera position (will be updated)
  CameraPosition _initialPosition = const CameraPosition(
    target: LatLng(23.7580, 90.3580),
    zoom: 15,
  );

  // Location tracking variables
  LatLng? _currentLocation;
  LatLng? _previousLocation;
  final Set<Marker> _markers = {};
  final Set <Polyline>_polylines = {};
  final List _polylineCoordinates = [];

  bool _isLoading = true;
  String _statusMessage = "Initializing...";

  @override
  void initState() {
    super.initState();
    _initializeLocation();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  // Initialize location services
  Future _initializeLocation() async {
    try {
      // Request location permission
      final permissionStatus = await _requestLocationPermission();

      if (!permissionStatus) {
        setState(() {
          _statusMessage = "Location permission denied";
          _isLoading = false;
        });
        return;
      }

      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _statusMessage = "Location services are disabled";
          _isLoading = false;
        });
        return;
      }

      // Get initial location
      await _updateLocation();

      // Start periodic location updates (every 10 seconds)
      _locationTimer = Timer.periodic(
        const Duration(seconds: 10),
            (timer) => _updateLocation(),
      );

      setState(() {
        _isLoading = false;
        _statusMessage = "Tracking location...";
      });
    } catch (e) {
      setState(() {
        _statusMessage = "Error: $e";
        _isLoading = false;
      });
    }
  }

  // Request location permission
  Future _requestLocationPermission() async {
    var status = await Permission.location.status;

    if (status.isDenied) {
      status = await Permission.location.request();
    }

    if (status.isPermanentlyDenied) {
      await openAppSettings();
      return false;
    }

    return status.isGranted;
  }

  // Update current location
  Future _updateLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _previousLocation = _currentLocation;
        _currentLocation = LatLng(position.latitude, position.longitude);

        // Update marker
        _updateMarker();

        // Update polyline if we have a previous location
        if (_previousLocation != null && _currentLocation != null) {
          _updatePolyline();
        }

        // Animate camera to current location
        _animateToLocation(_currentLocation!);
      });
    } catch (e) {
      debugPrint("Error getting location: $e");
    }
  }

  // Update marker on the map
  void _updateMarker() {
    if (_currentLocation == null) return;

    _markers.clear();
    _markers.add(
      Marker(
        markerId: const MarkerId('current_location'),
        position: _currentLocation!,
        infoWindow: InfoWindow(
          title: 'My current location',
          snippet: 'Lat: ${_currentLocation!.latitude.toStringAsFixed(6)}, '
              'Lng: ${_currentLocation!.longitude.toStringAsFixed(6)}',
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
      ),
    );
  }

  // Update polyline connecting locations
  void _updatePolyline() {
    if (_previousLocation == null || _currentLocation == null) return;

    // Add current location to polyline coordinates
    _polylineCoordinates.add(_currentLocation!);

    _polylines.clear();
    _polylines.add(
      Polyline(
        polylineId: const PolylineId('location_path'),
        points: List<LatLng>.from(_polylineCoordinates),
        color: Colors.blue,
        width: 5,
        patterns: [PatternItem.dot, PatternItem.gap(10)],
      ),
    );
  }

  // Animate camera to location
  void _animateToLocation(LatLng location) {
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: location,
          zoom: 17,
          tilt: 45,
        ),
      ),
    );
  }

  // Map created callback
  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;

    // Animate to current location if available
    if (_currentLocation != null) {
      _animateToLocation(_currentLocation!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Location Tracker'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 2,
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: () {
              if (_currentLocation != null) {
                _animateToLocation(_currentLocation!);
              }
            },
            tooltip: 'Center on location',
          ),
        ],
      ),
      body: _isLoading
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(_statusMessage),
          ],
        ),
      )
          : Stack(
        children: [
          GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: _initialPosition,
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            mapType: MapType.normal,
            compassEnabled: true,
            zoomControlsEnabled: false,
            rotateGesturesEnabled: true,
            scrollGesturesEnabled: true,
            tiltGesturesEnabled: true,
            zoomGesturesEnabled: true,
          ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on,
                            color: Colors.blue, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Current Location',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_currentLocation != null) ...[
                      Text(
                        'Latitude: ${_currentLocation!.latitude.toStringAsFixed(6)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        'Longitude: ${_currentLocation!.longitude.toStringAsFixed(6)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Points tracked: ${_polylineCoordinates.length}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ] else
                      const Text('Fetching location...'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'clear',
            onPressed: () {
              setState(() {
                _polylineCoordinates.clear();
                _polylines.clear();
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Polyline cleared')),
              );
            },
            backgroundColor: Colors.red,
            child: const Icon(Icons.clear),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'refresh',
            onPressed: _updateLocation,
            child: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }
}
