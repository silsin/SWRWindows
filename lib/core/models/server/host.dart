/// Host information for a server
class Host {
  final String hostname;
  final String host;
  final String? publicKey; // For WireGuard
  final String? localIp; // For WireGuard
  final List<int>? multihopPort;

  Host({
    required this.hostname,
    required this.host,
    this.publicKey,
    this.localIp,
    this.multihopPort,
  });

  factory Host.fromJson(Map<String, dynamic> json) {
    return Host(
      hostname: json['hostname'] ?? '',
      host: json['host'] ?? '',
      publicKey: json['public_key'],
      localIp: json['local_ip'],
      multihopPort: json['multihop_port'] != null
          ? (json['multihop_port'] as List).map((e) => e as int).toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'hostname': hostname,
      'host': host,
      'public_key': publicKey,
      'local_ip': localIp,
      'multihop_port': multihopPort,
    };
  }
}
