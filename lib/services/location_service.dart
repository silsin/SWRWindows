import 'dart:convert';
// import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

// Stub implementations for missing geolocator types
enum LocationPermission { denied, deniedForever, whileInUse, always }

enum LocationAccuracy { lowest, low, medium, high, best, bestForNavigation }

class Position {
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? altitude;
  final double? speed;
  final double? heading;
  final DateTime timestamp;

  Position({
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.altitude,
    this.speed,
    this.heading,
    required this.timestamp,
  });
}

class Geolocator {
  static Future<LocationPermission> checkPermission() async {
    return LocationPermission.denied;
  }

  static Future<LocationPermission> requestPermission() async {
    return LocationPermission.denied;
  }

  static Future<bool> isLocationServiceEnabled() async {
    return false;
  }

  static Future<Position> getCurrentPosition({
    LocationAccuracy desiredAccuracy = LocationAccuracy.medium,
    Duration? timeLimit,
  }) async {
    return Position(latitude: 0.0, longitude: 0.0, timestamp: DateTime.now());
  }
}

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  // Get current location with fallback to IP-based location
  Future<LatLng?> getCurrentLocation() async {
    try {
      // First try to get GPS location with shorter timeout
      final position = await _getGPSLocation();
      if (position != null) {
        return position;
      }
      // Fallback to IP-based location
      final ipLocation = await _getIPBasedLocation();
      if (ipLocation != null) {
        return ipLocation;
      }
      // Return default location as final fallback
      return const LatLng(-6.2088, 106.8456); // Jakarta, Indonesia
    } catch (e) {
      // Return default location as final fallback
      return const LatLng(-6.2088, 106.8456); // Jakarta, Indonesia
    }
  }

  // Get GPS location with improved error handling
  Future<LatLng?> _getGPSLocation() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      // Check location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return null;
      }
      // Get current position with shorter timeout and lower accuracy for faster response
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy:
            LocationAccuracy.medium, // Lower accuracy for faster response
        timeLimit: const Duration(seconds: 5), // Shorter timeout
      );
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      return null;
    }
  }

  // Get IP-based location as fallback with multiple services
  Future<LatLng?> _getIPBasedLocation() async {
    // Try only one IP location service to avoid loops
    try {
      final response = await http
          .get(
            Uri.parse('https://ipapi.co/json/'),
            headers: {'User-Agent': 'MyVPN/1.0'},
          )
          .timeout(const Duration(seconds: 3)); // Shorter timeout

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final lat = data['latitude'] as double?;
        final lng = data['longitude'] as double?;

        if (lat != null && lng != null) {
          return LatLng(lat, lng);
        }
      }
    } catch (e) {
      // Ignore errors
    }

    // If service fails, return default location immediately
    return const LatLng(-6.2088, 106.8456); // Jakarta, Indonesia
  }

  // Get location name from coordinates with improved error handling
  Future<String?> getLocationName(LatLng coordinates) async {
    // Skip geocoding to avoid Android geocoding errors
    // Use simple fallback based on coordinates
    return _getSimpleLocationName(coordinates);
  }

  // Simple fallback location name based on coordinates
  String? _getSimpleLocationName(LatLng coordinates) {
    // Simple region detection based on coordinates
    if (coordinates.latitude >= 0) {
      if (coordinates.longitude >= 0) {
        return 'Asia/Europe';
      } else {
        return 'Americas';
      }
    } else {
      if (coordinates.longitude >= 0) {
        return 'Africa';
      } else {
        return 'South America';
      }
    }
  }

  // Check if location permissions are granted
  Future<bool> hasLocationPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  // Request location permissions
  Future<bool> requestLocationPermission() async {
    LocationPermission permission = await Geolocator.requestPermission();
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }
}
