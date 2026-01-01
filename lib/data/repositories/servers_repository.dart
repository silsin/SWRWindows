import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/models/server/server.dart';
import '../services/ivpn_api_service.dart';

/// Repository for handling servers
class ServersRepository {
  final IvpnApiService _apiService;
  final String _apiKey; // Global API Key
  final FlutterSecureStorage _storage;

  ServersRepository(this._apiService, this._apiKey, this._storage);

  /// Get all servers
  Future<List<Server>> getServers() async {
    final response = await _apiService.getServers();

    if (!response.success) {
      throw Exception('Failed to fetch servers: ${response.code}');
    }

    // Combine all server types
    final allServers = <Server>[];
    allServers.addAll(response.servers.openvpn);
    allServers.addAll(response.servers.wireguard);
    allServers.addAll(response.servers.v2ray);

 
    for (var server in allServers) {
      String configPreview = 'N/A';
      if (server.config != null) {
        configPreview = server.config!.length > 50 
          ? '${server.config!.substring(0, 50)}...' 
          : server.config!;
      }
 
    }
 
    return allServers;
  }

  /// Get favorite servers
  Future<List<Server>> getFavoriteServers() async {
    final response = await _apiService.listFavorites();

    if (!response.success) {
      throw Exception('Failed to fetch favorites');
    }

    final favorites = <Server>[];
    favorites.addAll(response.favorites.openvpn);
    favorites.addAll(response.favorites.wireguard);
    favorites.addAll(response.favorites.v2ray);

    return favorites;
  }

  /// Send server rating
  Future<void> rateServer(String serverId, int rating) async {
    await _apiService.sendServerRating(serverId: serverId, rating: rating);
  }

  /// Save last connection
  Future<void> saveLastConnection(String serverId, String protocol) async {
    // Implementation depends on what fields are required for last connection
    // For now simple wrapper
    await _apiService.saveLastConnection({
      'server_id': serverId,
      'protocol': protocol,
    });
  }
}
