import '../services/vpn_manager.dart';

class VpnConfig {
  final String id;
  final String name;
  final VpnProtocol protocol;
  final String server;
  final int port;
  final String username;
  final String password;
  final Map<String, dynamic> config;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime? lastUsed;

  VpnConfig({
    required this.id,
    required this.name,
    required this.protocol,
    required this.server,
    required this.port,
    required this.username,
    required this.password,
    required this.config,
    this.isDefault = false,
    required this.createdAt,
    this.lastUsed,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'protocol': protocol.toString(),
      'server': server,
      'port': port,
      'username': username,
      'password': password,
      'config': config,
      'isDefault': isDefault,
      'createdAt': createdAt.toIso8601String(),
      'lastUsed': lastUsed?.toIso8601String(),
    };
  }

  factory VpnConfig.fromJson(Map<String, dynamic> json) {
    return VpnConfig(
      id: json['id'],
      name: json['name'],
      protocol: VpnProtocol.values.firstWhere(
        (e) => e.toString() == json['protocol'],
      ),
      server: json['server'],
      port: json['port'],
      username: json['username'],
      password: json['password'],
      config: json['config'],
      isDefault: json['isDefault'] ?? false,
      createdAt: DateTime.parse(json['createdAt']),
      lastUsed: json['lastUsed'] != null
          ? DateTime.parse(json['lastUsed'])
          : null,
    );
  }

  VpnConfig copyWith({
    String? id,
    String? name,
    VpnProtocol? protocol,
    String? server,
    int? port,
    String? username,
    String? password,
    Map<String, dynamic>? config,
    bool? isDefault,
    DateTime? createdAt,
    DateTime? lastUsed,
  }) {
    return VpnConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      protocol: protocol ?? this.protocol,
      server: server ?? this.server,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
      config: config ?? this.config,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      lastUsed: lastUsed ?? this.lastUsed,
    );
  }

  VpnConnection toVpnConnection() {
    return VpnConnection(
      id: id,
      name: name,
      protocol: protocol,
      server: server,
      port: port,
      username: username,
      password: password,
      config: config,
      createdAt: createdAt,
    );
  }

  // FlutterVPN specific helper methods for IKEv2
  String? get authType => config['authType'];
  String? get serverIdentifier => config['serverIdentifier'];
  String? get clientIdentifier => config['clientIdentifier'];
  String? get localIdentifier => config['localIdentifier'];
  String? get remoteIdentifier => config['remoteIdentifier'];
  String? get sharedSecret => config['sharedSecret'] ?? config['psk'];
  String? get certificateData => config['certificateData'];
  String? get certificatePassword => config['certificatePassword'];
  bool get useFlutterVpn =>
      config['useFlutterVpn'] ?? (protocol == VpnProtocol.ikev2);

  /// Check if this configuration supports FlutterVPN
  bool get supportsFlutterVpn => protocol == VpnProtocol.ikev2;

  /// Get FlutterVPN authentication type (EAP or PSK)
  String get flutterVpnAuthType {
    final psk = sharedSecret;
    if (psk != null && psk.isNotEmpty) {
      return 'psk';
    }
    return 'eap';
  }

  static VpnConfig create({
    required String name,
    required VpnProtocol protocol,
    required String server,
    required int port,
    required String username,
    required String password,
    required Map<String, dynamic> config,
    bool isDefault = false,
  }) {
    return VpnConfig(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      protocol: protocol,
      server: server,
      port: port,
      username: username,
      password: password,
      config: config,
      isDefault: isDefault,
      createdAt: DateTime.now(),
    );
  }

  static List<VpnConfig> getDefaultConfigs() {
    return [
      VpnConfig.create(
        name: 'OpenVPN Example',
        protocol: VpnProtocol.openvpn,
        server: 'vpn.example.com',
        port: 1194,
        username: 'user',
        password: 'password',
        config: {
          'config': '''
client
dev tun
proto udp
remote vpn.example.com 1194
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
cipher AES-256-CBC
verb 3
''',
          'certIsRequired': false,
        },
      ),
      VpnConfig.create(
        name: 'WireGuard Example',
        protocol: VpnProtocol.wireguard,
        server: 'wg.example.com',
        port: 51820,
        username: 'user',
        password: 'password',
        config: {
          'config': '''
[Interface]
PrivateKey = your_private_key_here
Address = 10.0.0.2/24
DNS = 8.8.8.8

[Peer]
PublicKey = server_public_key_here
Endpoint = wg.example.com:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
''',
        },
      ),
      VpnConfig.create(
        name: 'Cisco VPN Example',
        protocol: VpnProtocol.cisco,
        server: 'cisco.example.com:443',
        port: 443,
        username: 'user',
        password: 'password',
        config: {'group': 'VPNGroup'},
      ),
      VpnConfig.create(
        name: 'IKEv2 EAP (FlutterVPN)',
        protocol: VpnProtocol.ikev2,
        server: 'ikev2.example.com',
        port: 500,
        username: 'user',
        password: 'password',
        config: {
          'authType': 'eap',
          'useFlutterVpn': true,
          'serverIdentifier': 'ikev2.example.com',
          'clientIdentifier': 'user',
          'localIdentifier': 'user',
          'remoteIdentifier': 'ikev2.example.com',
          'encryption': 'AES-256',
          'integrity': 'SHA256',
          'dhGroup': '14',
          'natTraversal': true,
          'splitTunneling': false,
          'dnsServers': ['8.8.8.8', '8.8.4.4'],
        },
      ),
      VpnConfig.create(
        name: 'IKEv2 PSK (FlutterVPN)',
        protocol: VpnProtocol.ikev2,
        server: 'ikev2-psk.example.com',
        port: 500,
        username: 'user',
        password: 'password',
        config: {
          'authType': 'psk',
          'useFlutterVpn': true,
          'serverIdentifier': 'ikev2-psk.example.com',
          'clientIdentifier': 'user',
          'localIdentifier': 'user',
          'remoteIdentifier': 'ikev2-psk.example.com',
          'sharedSecret': 'your_pre_shared_key_here',
          'psk': 'your_pre_shared_key_here',
          'encryption': 'AES-256',
          'integrity': 'SHA256',
          'dhGroup': '14',
          'natTraversal': true,
          'splitTunneling': false,
          'dnsServers': ['8.8.8.8', '8.8.4.4'],
        },
      ),
    ];
  }
}
