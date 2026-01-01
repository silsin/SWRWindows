import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/models/wireguard/add_wireguard_key_request.dart';
import '../../core/models/wireguard/add_wireguard_key_response.dart';
import '../services/ivpn_api_service.dart';

/// Repository for WireGuard key management
class WireGuardRepository {
  final IvpnApiService _apiService;
  final FlutterSecureStorage _storage;

  WireGuardRepository(this._apiService, this._storage);

  Future<AddWireGuardKeyResponse> setPublicKey({
    required String publicKey,
    String? connectedPublicKey,
    String? kemPublicKey1,
  }) async {
    final token = await _storage.read(key: 'session_token');
    if (token == null) throw Exception('Not authenticated');

    final request = AddWireGuardKeyRequest(
      sessionToken: token,
      publicKey: publicKey,
      connectedPublicKey: connectedPublicKey,
      kemPublicKey1: kemPublicKey1,
      // Handle kemLibraryVersion if needed
    );

    return await _apiService.setWireGuardPublicKey(request);
  }
}
