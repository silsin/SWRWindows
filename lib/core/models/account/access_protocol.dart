/// Available access protocols for the account
class AccessProtocol {
  final bool openvpn;
  final bool wireguard;
  final bool v2ray;
  final bool ikev2;
  final bool cisco;

  AccessProtocol({
    required this.openvpn,
    required this.wireguard,
    required this.v2ray,
    required this.ikev2,
    required this.cisco,
  });

  factory AccessProtocol.fromJson(Map<String, dynamic> json) {
    return AccessProtocol(
      openvpn: json['openvpn'] ?? false,
      wireguard: json['wireguard'] ?? false,
      v2ray: json['v2ray'] ?? false,
      ikev2: json['ikev2'] ?? false,
      cisco: json['cisco'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'openvpn': openvpn,
      'wireguard': wireguard,
      'v2ray': v2ray,
      'ikev2': ikev2,
      'cisco': cisco,
    };
  }
}
