import 'host.dart';
import 'protocol.dart';

/// Server model based on IVPN documentation
class Server {
  final String id;
  final String hostname;
  final String countryCode;
  final String country;
  final String city;
  final double latitude;
  final double longitude;
  final String ipAddresses;
  final String gateway;
  final String tunnel;
  final double? rate;
  final Host hosts;
  final Protocol type;
  final bool isFavourite;
  final int latency;
  final double distance;
  final String? config;

  Server({
    required this.id,
    required this.hostname,
    required this.countryCode,
    required this.country,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.ipAddresses,
    required this.gateway,
    required this.tunnel,
    this.rate,
    required this.hosts,
    required this.type,
    required this.isFavourite,
    this.latency = 0,
    this.distance = 0.0,
    this.config,
  });

  factory Server.fromJson(Map<String, dynamic> json, {Protocol? type}) {
    Protocol serverType;
    if (type != null) {
      serverType = type;
    } else {
      serverType = Protocol.fromString(json['type']?.toString() ?? 'openvpn');
    }

    final dynamic rawConfig = json['config'] ??
        json['wg_config'] ??
        json['wgconfig'] ??
        json['wireguard_config'] ??
        json['ServiceFile1'] ?? // PascalCase common in panels
        json['serviceFile1'] ??
        json['service_file1'] ??
        json['file'] ??
        json['url'];

    return Server(
      id: json['id']?.toString() ?? '',
      hostname: json['hostname'] ?? '',
      countryCode: json['location'] ?? json['country_code'] ?? '',
      country: json['country_name'] ?? json['country'] ?? '',
      city: json['city'] ?? '',
      latitude: double.tryParse(json['lat']?.toString() ?? json['latitude']?.toString() ?? '0') ?? 0.0,
      longitude: double.tryParse(json['lon']?.toString() ?? json['longitude']?.toString() ?? '0') ?? 0.0,
      ipAddresses: json['ip'] ?? json['ip_addresses'] ?? '',
      gateway: json['gateway'] ?? '',
      tunnel: json['tunnel'] ?? '',
      rate: double.tryParse(json['rate']?.toString() ?? '0'),
      hosts: json['hosts'] != null 
          ? Host.fromJson(json['hosts']) 
          : Host(hostname: json['hostname'] ?? '', host: json['ip'] ?? json['ip_addresses'] ?? ''),
      type: serverType, 
      isFavourite: json['is_favourite'] ?? false,
      latency: json['latency'] ?? 0,
      distance: double.tryParse(json['distance'].toString()) ?? 0.0,
      config: rawConfig?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'hostname': hostname,
      'country_code': countryCode,
      'location': countryCode,
      'country': country,
      'country_name': country,
      'city': city,
      'latitude': latitude,
      'lat': latitude.toString(),
      'longitude': longitude,
      'lon': longitude.toString(),
      'ip_addresses': ipAddresses,
      'ip': ipAddresses,
      'gateway': gateway,
      'tunnel': tunnel,
      'rate': rate,
      'hosts': hosts.toJson(),
      'type': type.toString(),
      'is_favourite': isFavourite,
      'latency': latency,
      'distance': distance,
      'config': config,
    };
  }
}
