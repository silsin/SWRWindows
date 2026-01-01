/// VPN Protocols
enum Protocol {
  openvpn,
  wireguard,
  v2ray,
  unknown;

  static Protocol fromString(String value) {
    switch (value.toLowerCase()) {
      case 'openvpn':
        return Protocol.openvpn;
      case 'wireguard':
        return Protocol.wireguard;
      case 'v2ray':
        return Protocol.v2ray;
      default:
        return Protocol.unknown;
    }
  }

  @override
  String toString() {
    switch (this) {
      case Protocol.openvpn:
        return 'openvpn';
      case Protocol.wireguard:
        return 'wireguard';
      case Protocol.v2ray:
        return 'v2ray';
      default:
        return 'unknown';
    }
  }
}
