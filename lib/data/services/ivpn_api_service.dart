import 'dart:convert';

import '../../core/api/ivpn_api_client.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/models/session/session_new_request.dart';
import '../../core/models/session/session_new_response.dart';
import '../../core/models/session/delete_session_request.dart';
import '../../core/models/server/servers_list_response.dart';
import '../../core/models/common/general_response.dart';
import '../../core/models/common/general_body.dart';
import '../../core/models/favorites/add_server_body.dart';
import '../../core/models/favorites/remove_server_body.dart';
import '../../core/models/favorites/favorite_list_response.dart';
import '../../core/models/session/session_account_info.dart';
import '../../core/models/location/location_response.dart';
import '../../core/models/wireguard/add_wireguard_key_request.dart';
import '../../core/models/wireguard/add_wireguard_key_response.dart';

/// Main API service containing all endpoints
class IvpnApiService {
  final IvpnApiClient _client;

  IvpnApiService(this._client);

  // ============ SESSION MANAGEMENT ============

  /// POST /api/app/login
  Future<SessionNewResponse> newSession(SessionNewRequest request) async {
    final response = await _client.post(
      ApiEndpoints.login,
      data: request.toJson(),
    );
    return SessionNewResponse.fromJson(response.data);
  }

  /// POST /api/app/info
  Future<SessionNewResponse> sessionStatus(String sessionToken) async {
    // Retrofit/Kotlin: sessionStatus(@Body SessionStatusRequestBody) -> POST api/app/info
    // Our ApiInterceptor attaches the session token in the 'session' header and injects API key.
    final response = await _client.post(
      ApiEndpoints.sessionInfo,
      data: <String, dynamic>{},
    );

    final dynamic data = response.data;
    if (data is Map<String, dynamic>) {
      return SessionNewResponse.fromJson(data);
    }
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) {
        return SessionNewResponse.fromJson(decoded);
      }
    }
    throw StateError('Unexpected response type for sessionStatus: ${data.runtimeType}');
  }

  /// POST /api/app/logout
  Future<GeneralResponse> deleteSession(String sessionToken) async {
    final response = await _client.post(
      ApiEndpoints.logout,
      data: DeleteSessionRequest(sessionToken: sessionToken).toJson(),
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/delete/all
  Future<GeneralResponse> deleteAllSessions({required String deviceId}) async {
    final response = await _client.post(
      ApiEndpoints.deleteAllSessions,
      // Kotlin sends {key, deviceId}. Our ApiInterceptor injects the API key; we send device id.
      data: {'deviceid': deviceId},
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/changepassword
  Future<GeneralResponse> changePassword({
    required String sessionToken,
    required String oldPassword,
    required String newPassword,
  }) async {
    final response = await _client.post(
      ApiEndpoints.changePassword,
      data: {
        'token': sessionToken,
        'old_password': oldPassword,
        'new_password': newPassword,
      },
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/deleteaccount
  Future<GeneralResponse> deleteAccount(String sessionToken) async {
    final response = await _client.post(
      ApiEndpoints.deleteAccount,
      data: DeleteSessionRequest(sessionToken: sessionToken).toJson(),
    );
    return GeneralResponse.fromJson(response.data);
  }

  // ============ SERVER MANAGEMENT ============

  /// POST /api/app/allserver/id
  Future<ServersListResponse> getServers() async {
    
    
    final response = await _client.post(
      ApiEndpoints.allServers,
      data: GeneralBody(key: ApiEndpoints.apiKey).toJson(),
    );
    
    print('✅ [API Service] Server response received');
    print('📦 Response data type: ${response.data.runtimeType}');
    
    final serversResponse = ServersListResponse.fromJson(response.data);
     
    print("ima: ${response.data}");
    
    // Print WireGuard servers details
    print('\n🔷 ========== WIREGUARD SERVERS DETAILS ==========');
    print('📊 Total WireGuard Servers: ${serversResponse.servers.wireguard.length}');
    
    if (serversResponse.servers.openvpn.isEmpty) {
      print('⚠️  No WireGuard servers found in response');
    } else {
      for (int i = 0; i < serversResponse.servers.openvpn.length; i++) {
        final server = serversResponse.servers.openvpn[i];
        print('\n--- WireGuard Server #${i + 1} ---');
        print('  🆔 ID: ${server.id}');
        print('  🏷️  Hostname: ${server.hostname}');
        print('  🌍 Country: ${server.country} (${server.countryCode})');
        print('  🏙️  City: ${server.city}');
        print('  📍 Location: ${server.latitude}, ${server.longitude}');
        print('  🌐 IP Address: ${server.ipAddresses}');
        print('  🚪 Gateway: ${server.gateway}');
        print('  🔧 Tunnel: ${server.tunnel}');
        print('  ⭐ Rate: ${server.rate}');
        print('  ❤️  Is Favourite: ${server.isFavourite}');
        print('  📶 Latency: ${server.latency}ms');
        print('  📏 Distance: ${server.distance}km');
        print('  📄 Config: ${server.config ?? "N/A"}');
        print('  🖥️  Host Info:');
        print('     - Hostname: ${server.hosts.hostname}');
        print('     - Host: ${server.hosts.host}');
      }
    }
    print('🔷 ===============================================\n');
     
    return serversResponse;
  }

  /// POST /api/app/points
  Future<GeneralResponse> sendServerRating({
    required String serverId,
    required int rating,
  }) async {
    final response = await _client.post(
      ApiEndpoints.sendPoints,
      data: {
        'server_id': serverId,
        'rating': rating,
      },
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/lastconnection
  Future<GeneralResponse> saveLastConnection(Map<String, dynamic> data) async {
    final response = await _client.post(
      ApiEndpoints.lastConnection,
      data: data,
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/changecountry/{id}/{server}
  Future<GeneralResponse> changeCountry({
    required String countryId,
    required String serverId,
    required String token,
  }) async {
    // Construct dynamic URL
    final url = '${ApiEndpoints.changeCountry}/$countryId/$serverId';
    
    final response = await _client.post(
      url,
      data: {'token': token},
    );
    return GeneralResponse.fromJson(response.data);
  }

  // ============ FAVORITES MANAGEMENT ============

  /// POST /api/app/favorite/add
  Future<GeneralResponse> addFavorite({
    required String serverId,
    required String token,
  }) async {
    final response = await _client.post(
      ApiEndpoints.addFavorite,
      data: AddServerBody(serverId: serverId, token: token).toJson(),
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/favorite/remove
  Future<GeneralResponse> removeFavorite({
    required String serverId,
    required String token,
  }) async {
    final response = await _client.post(
      ApiEndpoints.removeFavorite,
      data: RemoveServerBody(serverId: serverId, token: token).toJson(),
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/favorite/view
  Future<FavoriteListResponse> listFavorites() async {
    final response = await _client.post(
      ApiEndpoints.viewFavorites,
      data: GeneralBody(key: ApiEndpoints.apiKey).toJson(),
    );
    return FavoriteListResponse.fromJson(response.data);
  }

  // ============ PROTOCOL & SETTINGS ============

  /// POST /api/app/changeprotocol
  Future<GeneralResponse> changeProtocol({
    required String token,
    required String protocol,
  }) async {
    final response = await _client.post(
      ApiEndpoints.changeProtocol,
      data: {
        'token': token,
        'protocol': protocol,
      },
    );
    return GeneralResponse.fromJson(response.data);
  }

  /// POST /api/app/data
  /// Returns raw data as dynamic for now, can be mapped to a model later
  Future<dynamic> getAppData(String token) async {
    final response = await _client.post(
      ApiEndpoints.appData,
      data: {'token': token},
    );
    return response.data;
  }

  // ============ ACCOUNT INFORMATION ============

  /// POST /api/app/viewtraffic
  Future<SessionAccountInfo> getUserTraffic() async {
    final response = await _client.post(
      ApiEndpoints.viewTraffic,
      data: GeneralBody(key: ApiEndpoints.apiKey).toJson(),
    );
    return SessionAccountInfo.fromJson(response.data);
  }

  /// POST /api/app/pushid
  Future<GeneralResponse> setPushId({
    required String token,
    required String pushId,
  }) async {
    final response = await _client.post(
      ApiEndpoints.setPushId,
      data: {
        'token': token,
        'push_id': pushId,
      },
    );
    return GeneralResponse.fromJson(response.data);
  }

  // ============ LOCATION ============

  /// POST /api/app/lookup
  Future<LocationResponse> getLocation() async {
    final response = await _client.post(ApiEndpoints.lookup);
    return LocationResponse.fromJson(response.data);
  }

  // ============ WIREGUARD ============

  /// POST /v4/session/wg/set
  Future<AddWireGuardKeyResponse> setWireGuardPublicKey(
    AddWireGuardKeyRequest request,
  ) async {
    final response = await _client.post(
      ApiEndpoints.setWireGuardKey,
      data: request.toJson(),
    );
    return AddWireGuardKeyResponse.fromJson(response.data);
  }
}
