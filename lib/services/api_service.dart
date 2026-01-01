import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/environment_config.dart';
import '../core/constants/api_endpoints.dart';
import '../core/models/common/general_body.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final http.Client _client = http.Client();

  String _joinBaseUrl(String baseUrl, String path) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return '$normalizedBase$path';
  }

  // Global CloudIOS auth token to be attached automatically
  static String? _cloudAuthToken;
  static void setCloudAuthToken(String? token) {
    _cloudAuthToken = token;
  }

  // Generic API call method
  Future<Map<String, dynamic>> _makeApiCall({
    required String endpoint,
    String method = 'GET',
    Map<String, dynamic>? body,
    Map<String, String>? additionalHeaders,
  }) async {
    try {
      final url = Uri.parse(endpoint);
      final headers = Map<String, String>.from(EnvironmentConfig.headers);

      if (additionalHeaders != null) {
        headers.addAll(additionalHeaders);
      }
      // Ensure CloudIOS token is present on all requests if available
      if (EnvironmentConfig.currentEnvironment == Environment.cloudios &&
          _cloudAuthToken != null) {
        headers['authorization'] =
            'Bearer ${_cloudAuthToken!}'; // force-set with Bearer prefix
        headers['Accept'] = 'application/json';
      }

      // Enhanced API call logging
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      print('📡 API CALL: $method');
      print('🔗 Endpoint: $endpoint');
      print('📋 Headers:');
      headers.forEach((key, value) {
        // Mask sensitive data in logs
        if (key.toLowerCase() == 'authorization') {
          print('  - $key: ${value.substring(0, 20)}...');
        } else {
          print('  - $key: $value');
        }
      });
      if (body != null && body.isNotEmpty) {
        print('📦 Request Body:');
        body.forEach((key, value) {
          // Mask sensitive data
          if (key.toLowerCase().contains('password') ||
              key.toLowerCase().contains('token')) {
            print('  - $key: ***');
          } else {
            print('  - $key: $value');
          }
        });
      }
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

      http.Response response;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await _client
              .get(url, headers: headers)
              .timeout(Duration(seconds: EnvironmentConfig.timeoutSeconds));
          break;
        case 'POST':
          response = await _client
              .post(
                url,
                headers: headers,
                body: body != null ? jsonEncode(body) : null,
              )
              .timeout(Duration(seconds: EnvironmentConfig.timeoutSeconds));
          break;
        case 'PUT':
          response = await _client
              .put(
                url,
                headers: headers,
                body: body != null ? jsonEncode(body) : null,
              )
              .timeout(Duration(seconds: EnvironmentConfig.timeoutSeconds));
          break;
        case 'DELETE':
          response = await _client
              .delete(url, headers: headers)
              .timeout(Duration(seconds: EnvironmentConfig.timeoutSeconds));
          break;
        default:
          throw Exception('Unsupported HTTP method: $method');
      }

      // Enhanced response logging
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      print('📨 API RESPONSE');
      print('📊 Status: ${response.statusCode}');
      if (response.statusCode >= 200 && response.statusCode < 300) {
        print('✅ Success');
      } else {
        print('❌ Error');
      }
      print('📄 Response Body:');
      try {
        final responseData = jsonDecode(response.body);
        print(jsonEncode(responseData));

        // Log specific fields for CloudIOS responses
        if (responseData is Map) {
          if (responseData.containsKey('Status')) {
            print('  Status Code: ${responseData['Status']}');
          }
          if (responseData.containsKey('Message')) {
            print('  Message: ${responseData['Message']}');
          }
          if (responseData.containsKey('Data')) {
            final data = responseData['Data'];
            if (data is List) {
              print('  Data Count: ${data.length}');
            } else if (data is Map) {
              print('  Data Fields: ${data.keys.join(', ')}');
            }
          }
        }
      } catch (e) {
        print(response.body);
      }
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonDecode(response.body);
      } else {
        throw ApiException(
          'API call failed with status ${response.statusCode}',
          response.statusCode,
          response.body,
        );
      }
    } catch (e) {
      // Enhanced error logging
   
      if (e is ApiException) {
        print('📊 Status Code: ${e.statusCode}');
        print('📄 Response Body: ${e.responseBody}');
      }
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      rethrow;
    }
  }

  // Authentication API calls
  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
    String? deviceId,
  }) async {
    // CloudIOS (Bahar) expects a specific JSON structure (SendLoginRequest)
    final isCloudIOS =
        EnvironmentConfig.currentEnvironment == Environment.cloudios;
    final Map<String, dynamic> body = isCloudIOS
        ? {
            // SendLoginRequest.java (Type is in the URL, NOT body)
            'UserName': username,
            'Password': password,
            // Optional extras present in SendLoginRequest
            'DeviceID': deviceId ?? '',
            'Info': 'android',
          }
        : {
            'username': username,
            'password': password,
            'platform': 'android',
            'app_version': '1.0.0',
          };

    return await _makeApiCall(
      endpoint: EnvironmentConfig.authEndpoint,
      method: 'POST',
      body: body,
    );
  }

  // -----------------------------
  // CloudIOS (Bahar) specific APIs
  // These mirror the Retrofit interface in VPNService.java
  // All require 'authorization' header with the raw token
  // -----------------------------

  Map<String, String> _cloudAuthHeader(String token) => {
    'authorization': 'Bearer $token',
  };

  String get _cloudBase => EnvironmentConfig.baseUrl;

  Future<Map<String, dynamic>> cloudCheckUser({
    required String token,
    required Map<String, dynamic> payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Smart/User/Check?Type=User',
      method: 'POST',
      body: payload,
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudAccessRequest({
    required String token,
    required Map<String, dynamic> payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Smart/AccessRequest?Type=User',
      method: 'POST',
      body: payload,
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudAccountRequest({
    required String token,
    required Map<String, dynamic> payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/AccountRequest?Type=User',
      method: 'POST',
      body: payload,
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudAdminProfile({
    required String token,
    Map<String, dynamic>? payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Smart/AdminProfile?Type=User',
      method: 'POST',
      body: payload ?? {'Type': 'User'},
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudFetchNotifications({
    required String token,
    Map<String, dynamic>? payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Notification/Fetch?Type=User',
      method: 'POST',
      body:
          payload ??
          {
            'Type': '',
            'Query': '',
            'Operand': '%',
            'PageNo': '0',
            'RowPerPage': '0',
            'SortIndex': '0',
          },
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudReadNotification({
    required String token,
    required String notificationId,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Notification/Read?Type=User',
      method: 'POST',
      body: {'NotificationID': notificationId},
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudFetchOs({
    required String token,
    Map<String, dynamic>? payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Smart/OS/Fetch?Type=User',
      method: 'POST',
      body: payload ?? {'Type': 'User'},
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> cloudChangePassword({
    required String token,
    required Map<String, dynamic> payload,
  }) async {
    return await _makeApiCall(
      endpoint: '$_cloudBase/Smart/User/ChangePassword?Type=User',
      method: 'POST',
      body: payload,
      additionalHeaders:
          EnvironmentConfig.currentEnvironment == Environment.cloudios
          ? _cloudAuthHeader(token)
          : null,
    );
  }

  Future<Map<String, dynamic>> loginWithQR({
    required String token,
    required String username,
  }) async {
    return await _makeApiCall(
      endpoint: EnvironmentConfig.authEndpoint,
      method: 'POST',
      body: {'qr_token': token, 'username': username, 'auth_method': 'qr'},
    );
  }

  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
  }) async {
    return await _makeApiCall(
      endpoint: EnvironmentConfig.authEndpoint.replaceAll(
        '/login',
        '/register',
      ),
      method: 'POST',
      body: {
        'username': username,
        'email': email,
        'password': password,
        'platform': 'android',
      },
    );
  }

  // VPN Servers API calls
  Future<List<Map<String, dynamic>>> getVpnServers({String? authToken}) async {
    final isCloudIOS =
        EnvironmentConfig.currentEnvironment == Environment.cloudios;
    final response = await _makeApiCall(
      endpoint: EnvironmentConfig.vpnServersEndpoint,
      method: isCloudIOS ? 'POST' : 'GET',
      body: isCloudIOS
          ? {
              // RequestConnections.java common fields (Type is in URL, not body)
              'Query': '',
              'Operand': '%',
              'PageNo': '0',
              'RowPerPage': '0',
              'SortIndex': '0',
            }
          : null,
      additionalHeaders: isCloudIOS && authToken != null
          ? {
              // CloudIOS now uses Bearer token format
              'session': authToken,
            }
          : null,
    );

    // Handle different response formats for different environments
    List<Map<String, dynamic>> servers;
    switch (EnvironmentConfig.currentEnvironment) {
      case Environment.cloudios:
        // ResponseConnections: likely { Status, Message, Data: [...] }
        final data = response['Data'] ?? response['servers'] ?? [];
        servers = List<Map<String, dynamic>>.from(data);
        break;
      case Environment.ibsng:
        servers = List<Map<String, dynamic>>.from(response['data'] ?? []);
        break;
      case Environment.swr:
        servers = List<Map<String, dynamic>>.from(
          response['vpn_servers'] ?? [],
        );
        break;
      case Environment.custom:
        servers = List<Map<String, dynamic>>.from(response['servers'] ?? []);
        break;
    }

    // Add sample servers only if no servers found (not for demonstration)
    if (servers.isEmpty) {
      servers.addAll(_getSampleIKEv2Servers());
      servers.addAll(_getSampleOpenVPNServers());
    }

    return servers;
  }

  Future<Map<String, dynamic>> getServerDetails(String serverId) async {
    return await _makeApiCall(
      endpoint: '${EnvironmentConfig.vpnServersEndpoint}/$serverId',
      method: 'GET',
    );
  }

  // User Profile API calls
  Future<Map<String, dynamic>> getUserProfile(String token) async {
    final isCloudIOS =
        EnvironmentConfig.currentEnvironment == Environment.cloudios;
    return await _makeApiCall(
      endpoint: EnvironmentConfig.userProfileEndpoint,
      method: isCloudIOS ? 'POST' : 'GET',
      body: isCloudIOS ? {'Type': 'User'} : null,
      additionalHeaders: isCloudIOS
          ? {'session': token}
          : {'Authorization': 'Bearer $token'},
    );
  }

  Future<Map<String, dynamic>> updateUserProfile({
    required String token,
    required Map<String, dynamic> profileData,
  }) async {
    return await _makeApiCall(
      endpoint: EnvironmentConfig.userProfileEndpoint,
      method: 'PUT',
      body: profileData,
      additionalHeaders: {'session': token},
    );
  }

  Future<Map<String, dynamic>> swrSessionInfo({
    required String sessionToken,
  }) async {
    final endpoint = _joinBaseUrl(EnvironmentConfig.baseUrl, ApiEndpoints.sessionInfo);
    return await _makeApiCall(
      endpoint: endpoint,
      method: 'POST',
      // Retrofit: sessionStatus(@Body SessionStatusRequestBody) where body contains API key.
      // Session itself is supplied via header.
      body: GeneralBody(key: ApiEndpoints.apiKey).toJson(),
      additionalHeaders: {'session': sessionToken},
    );
  }

  // Subscription API calls
  // Sample IKEv2 servers for demonstration
  List<Map<String, dynamic>> _getSampleIKEv2Servers() {
    return [
      {
        'RasID': 1205,
        'RasTitle': 'IKEv2 Germany',
        'RasIP': 'ikev2.de-baharvpn.l',
        'RasLocation': 'Germany',
        'ServiceName': 'IKEv2',
        'ServiceRemotePort': 500,
        'RasDomain': 'ikev2.de-baharvpn.click',
        'remoteId': 'ikev2.de-baharvpn.click',
        'encryption': 'AES-256',
        'integrity': 'SHA256',
        'dhGroup': '14',
        'natTraversal': true,
        'splitTunneling': false,
        'dnsServers': ['8.8.8.8', '8.8.4.4'],
        'RasUsage': 'Low',
      },
      {
        'RasID': 1206,
        'RasTitle': 'IKEv2 Netherlands',
        'RasIP': 'ikev2.nl-baharvpn.l',
        'RasLocation': 'Netherlands',
        'ServiceName': 'IKEv2',
        'ServiceRemotePort': 500,
        'RasDomain': 'ikev2.nl-baharvpn.click',
        'remoteId': 'ikev2.nl-baharvpn.click',
        'encryption': 'AES-256',
        'integrity': 'SHA256',
        'dhGroup': '14',
        'natTraversal': true,
        'splitTunneling': false,
        'dnsServers': ['8.8.8.8', '8.8.4.4'],
        'RasUsage': 'Medium',
      },
      {
        'RasID': 1207,
        'RasTitle': 'IKEv2 USA',
        'RasIP': 'ikev2.us-baharvpn.l',
        'RasLocation': 'United States',
        'ServiceName': 'IKEv2',
        'ServiceRemotePort': 500,
        'RasDomain': 'ikev2.us-baharvpn.click',
        'remoteId': 'ikev2.us-baharvpn.click',
        'encryption': 'AES-256',
        'integrity': 'SHA256',
        'dhGroup': '14',
        'natTraversal': true,
        'splitTunneling': false,
        'dnsServers': ['8.8.8.8', '8.8.4.4'],
        'RasUsage': 'High',
      },
      {
        'RasID': 1208,
        'RasTitle': 'IKEv2 Japan',
        'RasIP': 'ikev2.jp-baharvpn.l',
        'RasLocation': 'Japan',
        'ServiceName': 'IKEv2',
        'ServiceRemotePort': 500,
        'RasDomain': 'ikev2.jp-baharvpn.click',
        'remoteId': 'ikev2.jp-baharvpn.click',
        'encryption': 'AES-256',
        'integrity': 'SHA256',
        'dhGroup': '14',
        'natTraversal': true,
        'splitTunneling': false,
        'dnsServers': ['8.8.8.8', '8.8.4.4'],
        'RasUsage': 'Medium',
      },
    ];
  }

  // Sample OpenVPN servers for demonstration
  List<Map<String, dynamic>> _getSampleOpenVPNServers() {
    return [
      {
        'RasID': 2001,
        'RasTitle': 'OpenVPN Germany',
        'RasIP': 'openvpn.de-baharvpn.l',
        'RasLocation': 'Germany',
        'ServiceName': 'OpenVPN',
        'ServiceRemotePort': 1194,
        'RasDomain': 'openvpn.de-baharvpn.click',
        'RasUsage': 'Low',
        'ServiceFile1':
            'https://raw.githubusercontent.com/OpenVPN/openvpn/master/sample/sample-config-files/client.conf',
        'ServiceFile2':
            'https://raw.githubusercontent.com/OpenVPN/openvpn/master/sample/sample-config-files/client-tcp.conf',
        'cipher': 'AES-256-CBC',
        'auth': 'SHA256',
        'config':
            'client\nremote openvpn.de-baharvpn.click 1194\nproto udp\ndev tun\nresolv-retry infinite\nnobind\npersist-key\npersist-tun\ncipher AES-256-CBC\nauth SHA256\nverb 3',
      },
      {
        'RasID': 2002,
        'RasTitle': 'OpenVPN Netherlands',
        'RasIP': 'openvpn.nl-baharvpn.l',
        'RasLocation': 'Netherlands',
        'ServiceName': 'OpenVPN',
        'ServiceRemotePort': 1194,
        'RasDomain': 'openvpn.nl-baharvpn.click',
        'RasUsage': 'Medium',
        'ServiceFile1':
            'https://raw.githubusercontent.com/OpenVPN/openvpn/master/sample/sample-config-files/client-tcp.conf',
        'ServiceFile2':
            'https://raw.githubusercontent.com/OpenVPN/openvpn/master/sample/sample-config-files/client.conf',
        'cipher': 'AES-256-GCM',
        'auth': 'SHA512',
        'config':
            'client\nremote openvpn.nl-baharvpn.click 1194\nproto tcp\ndev tun\nresolv-retry infinite\nnobind\npersist-key\npersist-tun\ncipher AES-256-GCM\nauth SHA512\nverb 3',
      },
      {
        'RasID': 2003,
        'RasTitle': 'OpenVPN USA',
        'RasIP': 'openvpn.us-baharvpn.l',
        'RasLocation': 'United States',
        'ServiceName': 'OpenVPN',
        'ServiceRemotePort': 1194,
        'RasDomain': 'openvpn.us-baharvpn.click',
        'RasUsage': 'High',
        'ServiceFile1':
            'https://raw.githubusercontent.com/OpenVPN/openvpn/master/sample/sample-config-files/client.conf',
        'ServiceFile2':
            'https://raw.githubusercontent.com/OpenVPN/openvpn/master/sample/sample-config-files/client-tcp.conf',
        'cipher': 'AES-256-CBC',
        'auth': 'SHA256',
        'config':
            'client\nremote openvpn.us-baharvpn.click 1194\nproto udp\ndev tun\nresolv-retry infinite\nnobind\npersist-key\npersist-tun\ncipher AES-256-CBC\nauth SHA256\nverb 3',
      },
    ];
  }

  Future<List<Map<String, dynamic>>> getSubscriptionPlans() async {
    final response = await _makeApiCall(
      endpoint: EnvironmentConfig.subscriptionEndpoint,
      method: 'GET',
    );

    // Handle different response formats
    switch (EnvironmentConfig.currentEnvironment) {
      case Environment.cloudios:
        return List<Map<String, dynamic>>.from(response['plans'] ?? []);
      case Environment.ibsng:
        return List<Map<String, dynamic>>.from(
          response['subscription_plans'] ?? [],
        );
      case Environment.swr:
        return List<Map<String, dynamic>>.from(response['packages'] ?? []);
      case Environment.custom:
        return List<Map<String, dynamic>>.from(response['plans'] ?? []);
    }
  }

  Future<Map<String, dynamic>> purchaseSubscription({
    required String token,
    required String planId,
    required Map<String, dynamic> paymentData,
  }) async {
    return await _makeApiCall(
      endpoint: EnvironmentConfig.subscriptionEndpoint,
      method: 'POST',
      body: {'plan_id': planId, 'payment_data': paymentData},
      additionalHeaders: {'session': token},
    );
  }

  // QR Code API calls
  Future<Map<String, dynamic>> generateQRCode({
    required String token,
    required String username,
  }) async {
    return await _makeApiCall(
      endpoint: EnvironmentConfig.qrCodeEndpoint,
      method: 'POST',
      body: {
        'username': username,
        'expires_in': 300, // 5 minutes
      },
      additionalHeaders: {'session': token},
    );
  }

  Future<Map<String, dynamic>> validateQRCode({required String qrToken}) async {
    return await _makeApiCall(
      endpoint: '${EnvironmentConfig.qrCodeEndpoint}/validate',
      method: 'POST',
      body: {'qr_token': qrToken},
    );
  }

  // Utility methods
  void dispose() {
    _client.close();
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final String responseBody;

  ApiException(this.message, this.statusCode, this.responseBody);

  @override
  String toString() => 'ApiException: $message (Status: $statusCode)';
}
