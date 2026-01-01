/// Response for location lookup
class LocationResponse {
  final bool success;
  final String ip;
  final String country;
  final String countryCode;
  final String city;
  final String isp;
  final double latitude;
  final double longitude;

  LocationResponse({
    required this.success,
    required this.ip,
    required this.country,
    required this.countryCode,
    required this.city,
    required this.isp,
    required this.latitude,
    required this.longitude,
  });

  factory LocationResponse.fromJson(Map<String, dynamic> json) {
    return LocationResponse(
      success: json['success'] ?? false,
      ip: json['ip'] ?? '',
      country: json['country'] ?? '',
      countryCode: json['country_code'] ?? '',
      city: json['city'] ?? '',
      isp: json['isp'] ?? '',
      latitude: double.tryParse(json['latitude'].toString()) ?? 0.0,
      longitude: double.tryParse(json['longitude'].toString()) ?? 0.0,
    );
  }
}
