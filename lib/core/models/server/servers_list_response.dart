import 'server.dart';
import 'protocol.dart';

/// Response containing lists of servers grouped by protocol
class ServersListResponse {
  final bool success;
  final int code;
  final ServerLists servers;
  final List<int> favorites;

  ServersListResponse({
    required this.success,
    required this.code,
    required this.servers,
    required this.favorites,
  });

  factory ServersListResponse.fromJson(Map<String, dynamic> json) {
    return ServersListResponse(
      success: json['success'] ?? false,
      code: json['code'] ?? 0,
      servers: ServerLists.fromJson(json['servers'] ?? {}),
      favorites: json['favorite'] != null
          ? (json['favorite'] as List).map((e) => e as int).toList()
          : [],
    );
  }
}

class ServerLists {
  final List<Server> openvpn;
  final List<Server> wireguard;
  final List<Server> v2ray;

  ServerLists({
    required this.openvpn,
    required this.wireguard,
    required this.v2ray,
  });

  factory ServerLists.fromJson(Map<String, dynamic> json) {
    return ServerLists(
      openvpn: (json['openvpn'] as List?)
              ?.map((e) => Server.fromJson(e, type: Protocol.openvpn))
              .toList() ??
          [],
      wireguard: (json['wireguard'] as List?)
              ?.map((e) => Server.fromJson(e, type: Protocol.wireguard))
              .toList() ??
          [],
      v2ray: (json['v2ray'] as List?)
              ?.map((e) => Server.fromJson(e, type: Protocol.v2ray))
              .toList() ??
          [],
    );
  }
}
