import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/ivpn_api_service.dart';

/// Repository for handling favorites
class FavoritesRepository {
  final IvpnApiService _apiService;
  final FlutterSecureStorage _storage;

  FavoritesRepository(this._apiService, this._storage);

  Future<void> addFavorite(String serverId) async {
    final token = await _storage.read(key: 'session_token');
    if (token == null) throw Exception('Not authenticated');

    await _apiService.addFavorite(serverId: serverId, token: token);
  }

  Future<void> removeFavorite(String serverId) async {
    final token = await _storage.read(key: 'session_token');
    if (token == null) throw Exception('Not authenticated');

    await _apiService.removeFavorite(serverId: serverId, token: token);
  }
}
