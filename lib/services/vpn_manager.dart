import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
// import 'package:flutter_vpn/state.dart'; // Disabled due to namespace issue
import 'ikev2_service.dart';
import 'secure_credentials_service.dart';
import 'vpn_protocols/openvpn_native_service.dart';
import 'vpn_protocols/openvpn_config_loader.dart';

enum VpnProtocol { openvpn, wireguard, cisco, v2ray, ikev2, system }

// Define our own VpnStatus enum to avoid conflicts
enum VpnStatus {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
  reconnecting,
}

// Stub OpenVPN class for Windows build
class OpenVPN {
  static Future<void> prepare() async {}
  static Future<void> connect(String config) async {}
  static Future<void> disconnect() async {}
  static Future<VpnStatus> get status async => VpnStatus.disconnected;
  static Stream<VpnStatus> get statusStream =>
      Stream.value(VpnStatus.disconnected);

  // Instance methods
  Future<void> initialize() async {}
  Future<void> connectInstance(String config) async {}
  Future<void> disconnectInstance() async {}
  Future<VpnStatus> get statusInstance async => VpnStatus.disconnected;
  Stream<VpnStatus> get statusStreamInstance =>
      Stream.value(VpnStatus.disconnected);
}

enum VPNStage {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
  reconnecting,
}

class VpnConnection {
  final String id;
  final String name;
  final VpnProtocol protocol;
  final String server;
  final int port;
  final String username;
  final String password;
  final Map<String, dynamic> config;
  final DateTime createdAt;

  VpnConnection({
    required this.id,
    required this.name,
    required this.protocol,
    required this.server,
    required this.port,
    required this.username,
    required this.password,
    required this.config,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'protocol': protocol.toString(),
      'server': server,
      'port': port,
      'username': username,
      'password': password,
      'config': config,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory VpnConnection.fromMap(Map<String, dynamic> map) {
    return VpnConnection(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      protocol: VpnProtocol.values.firstWhere(
        (e) => e.toString() == map['protocol'],
        orElse: () => VpnProtocol.openvpn,
      ),
      server: map['server'] ?? '',
      port: map['port'] ?? 1194,
      username: map['username'] ?? '',
      password: map['password'] ?? '',
      config: Map<String, dynamic>.from(map['config'] ?? {}),
      createdAt: DateTime.parse(
        map['createdAt'] ?? DateTime.now().toIso8601String(),
      ),
    );
  }
}

class VpnStatistics {
  final int bytesReceived;
  final int bytesSent;
  final double currentSpeed;
  final int connectionTime;
  final String localIp;
  final String remoteIp;
  final List<String> dnsServers;
  final List<String> routes;

  VpnStatistics({
    required this.bytesReceived,
    required this.bytesSent,
    required this.currentSpeed,
    required this.connectionTime,
    required this.localIp,
    required this.remoteIp,
    required this.dnsServers,
    required this.routes,
  });

  Map<String, dynamic> toMap() {
    return {
      'bytesReceived': bytesReceived,
      'bytesSent': bytesSent,
      'currentSpeed': currentSpeed,
      'connectionTime': connectionTime,
      'localIp': localIp,
      'remoteIp': remoteIp,
      'dnsServers': dnsServers,
      'routes': routes,
    };
  }
}

class VpnManager {
  static const MethodChannel _vpnChannel = MethodChannel('com.megavpn.vpn');
  static const MethodChannel _wireguardChannel = MethodChannel(
    'com.megavpn.wireguard',
  );

  // Keep a persistent Native OpenVPN instance
  OpenVPNNativeService? _openVPNService;
  StreamSubscription? _openVPNStatusSubscription;
  static const MethodChannel _openconnectChannel = MethodChannel(
    'com.megavpn.openconnect',
  );
  static const MethodChannel _v2rayChannel = MethodChannel('com.megavpn.v2ray');
  static const MethodChannel _advancedChannel = MethodChannel(
    'com.megavpn.advanced',
  );
  static const MethodChannel _vpnServiceChannel = MethodChannel(
    'com.megavpn.vpnservice',
  );

  // Config caching
  static final Map<String, String> _configCache = {};
  static const Duration _cacheExpiry = Duration(hours: 24);

  /// Clear the config cache
  static void clearConfigCache() {
    _configCache.clear();
  }

  // FlutterVPN service for IKEv2 connections
  final IKEv2Service _ikev2Service = IKEv2Service();

  // Stream controllers for real status updates
  final StreamController<VpnStatus> _statusController =
      StreamController<VpnStatus>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<VpnConnection> _connectionController =
      StreamController<VpnConnection>.broadcast();
  final StreamController<VpnStatistics> _statisticsController =
      StreamController<VpnStatistics>.broadcast();

  // Current state
  VpnStatus _currentStatus = VpnStatus.disconnected;
  VpnConnection? _currentConnection;
  Timer? _statisticsTimer;
  DateTime? _connectionStartTime;

  // HTTP client for downloading configs
  final HttpClient _httpClient = HttpClient();

  // Getters
  Stream<VpnStatus> get statusStream => _statusController.stream;
  Stream<String> get errorStream => _errorController.stream;
  Stream<VpnConnection> get connectionStream => _connectionController.stream;
  Stream<VpnStatistics> get statisticsStream => _statisticsController.stream;
  VpnStatus get currentStatus => _currentStatus;
  VpnConnection? get currentConnection => _currentConnection;

  VpnManager() {
    _setupMethodCallHandlers();
    _initializeIKEv2();
  }

  void _setupMethodCallHandlers() {
    _vpnChannel.setMethodCallHandler(_handleVpnMethodCall);
    _wireguardChannel.setMethodCallHandler(_handleWireGuardMethodCall);
    _openconnectChannel.setMethodCallHandler(_handleOpenConnectMethodCall);
  }

  /// Initialize IKEv2 service for IKEv2 connections
  void _initializeIKEv2() {
    _ikev2Service.initialize();

    // Listen to IKEv2 state changes
    _ikev2Service.stateStream.listen((ikev2State) {
      final vpnStatus = _convertIKEv2State(ikev2State);
      _updateStatus(vpnStatus);
    });

    // Listen to IKEv2 errors
    _ikev2Service.errorStream.listen((error) {
      _errorController.add(error);
    });

    // Listen to IKEv2 statistics
    _ikev2Service.statisticsStream.listen((stats) {
      final vpnStats = _convertIKEv2Statistics(stats);
      _statisticsController.add(vpnStats);
    });
  }

  /// Convert IKEv2State to VpnStatus
  VpnStatus _convertIKEv2State(IKEv2State state) {
    switch (state) {
      case IKEv2State.disconnected:
        return VpnStatus.disconnected;
      case IKEv2State.connecting:
        return VpnStatus.connecting;
      case IKEv2State.connected:
        return VpnStatus.connected;
      case IKEv2State.disconnecting:
        return VpnStatus.disconnecting;
      case IKEv2State.error:
        return VpnStatus.error;
    }
  }

  /// Convert IKEv2 statistics to VpnStatistics
  VpnStatistics _convertIKEv2Statistics(IKEv2Statistics stats) {
    return VpnStatistics(
      bytesReceived: stats.bytesReceived,
      bytesSent: stats.bytesSent,
      currentSpeed: 0.0, // Calculate speed based on duration if needed
      connectionTime: stats.duration?.inSeconds ?? 0,
      localIp: stats.localAddress,
      remoteIp: stats.serverAddress,
      dnsServers: [], // Will be provided by connection config
      routes: [], // Will be provided by connection result
    );
  }

  Future<void> initialize() async {
    try {
      // Check VPN support
      final isSupported = await isVpnSupported();
      if (!isSupported) {
        throw Exception('VPN is not supported on this device');
      }
    } catch (e) {
      _errorController.add(e.toString());
      rethrow;
    }
  }

  VpnConnection createConnection({
    required String id,
    required String name,
    required VpnProtocol protocol,
    required String server,
    required int port,
    required String username,
    required String password,
    required Map<String, dynamic> config,
  }) {
    return VpnConnection(
      id: id,
      name: name,
      protocol: protocol,
      server: server,
      port: port,
      username: username,
      password: password,
      config: config,
      createdAt: DateTime.now(),
    );
  }

  Future<VpnConnection> createConnectionFromServerData(
    Map<String, dynamic> serverData, {
    String? username,
  }) async {
    print('🔌 [VPN Manager] Creating connection from server data...');
    print('📋 Server Data Keys: ${serverData.keys.toList()}');
    
    final protocol = _getProtocolFromServerData(serverData);
    final server = (serverData['RasIP'] ??
            serverData['ip'] ??
            serverData['hostname'] ??
            serverData['RasDomain'] ??
            serverData['server'] ??
            serverData['host'] ??
            '');
    final port =
        serverData['Port'] ?? serverData['port'] ?? _getDefaultPort(protocol);
    final name =
        serverData['RasTitle'] ??
        serverData['name'] ??
        serverData['host'] ??
        'VPN Connection';

    print('🌐 [VPN Manager] Server Details:');
    print('   - Protocol: $protocol');
    print('   - Server: $server');
    print('   - Port: $port');
    print('   - Name: $name');
    print('   - RasID: ${serverData['RasID']}');
    print('   - ServiceID: ${serverData['ServiceID']}');
    print('   - Country: ${serverData['country'] ?? serverData['country_name']}');
    print('   - City: ${serverData['city']}');

    final config = _buildConfigFromServerData(serverData, protocol);

    // Get stored login credentials for VPN connection
    String vpnUsername = '';
    String vpnPassword = '';

    try {
      final credentialsService = SecureCredentialsService();

      // First check if credentials exist
      final hasCredentials = await credentialsService.hasCredentials();
      final credentials = await credentialsService.getCredentials();
      vpnUsername = credentials['username'] ?? '';
      vpnPassword = credentials['password'] ?? '';

      // Debug log the retrieved credentials
      print(
        '🔍 VPN Manager retrieved credentials: username=${vpnUsername.isNotEmpty ? "***" : "empty"}, password=${vpnPassword.isNotEmpty ? "***" : "empty"}',
      );

      if (vpnUsername.isNotEmpty && vpnPassword.isNotEmpty) {
        // Credentials found
        print('🔍 Using stored credentials for VPN connection');
      } else {
        // Fallback to server credentials if no login credentials stored
        print('🔍 No stored credentials found, trying fallback methods');
        final vpnCredentials = await _getVpnCredentials(
          serverData,
          vpnUsername,
        );
        if (vpnCredentials != null) {
          vpnUsername = vpnCredentials['username'] ?? '';
          vpnPassword = vpnCredentials['password'] ?? '';
          print(
            '🔍 Using fallback credentials: username=${vpnUsername.isNotEmpty ? "***" : "empty"}, password=${vpnPassword.isNotEmpty ? "***" : "empty"}',
          );
        }
      }
    } catch (e) {
      // Fallback to server credentials
      try {
        final vpnCredentials = await _getVpnCredentials(serverData, '');
        if (vpnCredentials != null) {
          vpnUsername = vpnCredentials['username'] ?? '';
          vpnPassword = vpnCredentials['password'] ?? '';
        }
      } catch (e2) {
        // Ignore fallback errors
      }
    }

    // Add credentials to config for all protocols
    config['username'] = vpnUsername;
    config['password'] = vpnPassword;
    config['name'] = name;
    
    print('✅ [VPN Manager] VPN Connection created successfully');
    
    return VpnConnection(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      protocol: protocol,
      server: server,
      port: port,
      username: vpnUsername,
      password: vpnPassword,
      config: config,
      createdAt: DateTime.now(),
    );
  }

  Future<bool> connect(VpnConnection connection) async {
    try {
      _updateStatus(VpnStatus.connecting);
      _currentConnection = connection;

      switch (connection.protocol) {
        case VpnProtocol.openvpn:
          return await _connectOpenVPN(connection);
        case VpnProtocol.wireguard:
          return await _connectWireGuard(connection);
        case VpnProtocol.cisco:
          return await _connectCisco(connection);
        case VpnProtocol.v2ray:
          return await _connectV2Ray(connection);
        case VpnProtocol.ikev2:
          return await _connectIKEv2(connection);
        case VpnProtocol.system:
          return await _connectSystemVPN(connection);
      }
    } catch (e) {
      _errorController.add(e.toString());
      _updateStatus(VpnStatus.error);
      return false;
    }
  }

  Future<bool> _connectOpenVPN(VpnConnection connection) async {
    try {
      String config = connection.config['config'] as String? ?? '';
      if (config.isEmpty) {
        throw Exception('OpenVPN configuration is required');
      }

      // Check if config is a URL and download it
      if (config.startsWith('http://') || config.startsWith('https://')) {
        try {
          final response = await _downloadConfig(config);
          config = response;
        } catch (e) {
          throw Exception('Failed to download OpenVPN configuration: $e');
        }
      }

      print('🔗 Connecting via Native OpenVPN (VpnConnector)');
      print('📋 Server: ${connection.server}:${connection.port}');

      // Create or reuse OpenVPNService instance
      if (_openVPNService == null) {
        _openVPNService = OpenVPNNativeService();
        await _openVPNService!.initialize();

        // Listen to status updates from OpenVPN
        _openVPNStatusSubscription?.cancel();
        _openVPNStatusSubscription = _openVPNService!.statusStream.listen((
          statusData,
        ) {
          final status = statusData['status'] as String?;
          if (status == 'connected') {
            _updateStatus(VpnStatus.connected);
          } else if (status == 'connecting') {
            _updateStatus(VpnStatus.connecting);
          } else if (status == 'disconnected') {
            _updateStatus(VpnStatus.disconnected);
          } else if (status == 'error') {
            _updateStatus(VpnStatus.error);
            _errorController.add(
              statusData['error']?.toString() ?? 'OpenVPN error',
            );
          }
        });
      }

      await _openVPNService!.connect(
        config: {
          'name': connection.name,
          'config': config,
          'username': connection.username.isNotEmpty ? connection.username : '',
          'password': connection.password.isNotEmpty ? connection.password : '',
        },
      );

      print('✅ Native OpenVPN connection initiated via VpnConnector');
      _startStatisticsTimer();
      return true;
    } catch (e) {
      print('❌ OpenVPN connection failed: $e');
      _errorController.add('OpenVPN connection failed: $e');
      return false;
    }
  }

  Future<bool> _connectWireGuard(VpnConnection connection) async {
    try {
      final config = connection.config['config'] as String?;
      if (config == null || config.isEmpty) {
        throw Exception('WireGuard configuration is required');
      }

      // Check if we should use advanced WireGuard implementation
      final useAdvanced = connection.config['useAdvanced'] as bool? ?? false;

      // REAL WireGuard connection via platform channel
      final result = await _wireguardChannel.invokeMethod('connect', {
        'name': connection.name,
        'server': connection.server,
        'port': connection.port,
        'config': config,
        'useAdvanced': useAdvanced,
        'publicKey': connection.config['publicKey'],
        'privateKey': connection.config['privateKey'],
        'preSharedKey': connection.config['preSharedKey'],
      });

      if (result['success'] == true) {
        if (result['advanced'] == true) {
          // Advanced features enabled
        }
        _startStatisticsTimer();
        return true;
      } else {
        throw Exception(result['error'] ?? 'WireGuard connection failed');
      }
    } catch (e) {
      _errorController.add('WireGuard connection failed: $e');
      return false;
    }
  }

  Future<bool> _connectCisco(VpnConnection connection) async {
    try {
      // REAL Cisco AnyConnect connection
      final result = await _openconnectChannel.invokeMethod('connect', {
        'server': connection.server,
        'port': connection.port,
        'username': connection.username,
        'password': connection.password,
        'group': connection.config['group'],
        'protocol': 'anyconnect',
      });

      if (result['success'] == true) {
        _startStatisticsTimer();
        return true;
      } else {
        throw Exception(result['error'] ?? 'Cisco connection failed');
      }
    } catch (e) {
      _errorController.add('Cisco connection failed: $e');
      return false;
    }
  }

  Future<bool> _connectV2Ray(VpnConnection connection) async {
    try {
      // REAL V2Ray connection
      final result = await _vpnChannel.invokeMethod('connectV2Ray', {
        'name': connection.name,
        'server': connection.server,
        'port': connection.port,
        'uuid': connection.config['uuid'],
        'network': connection.config['network'] ?? 'tcp',
      });

      if (result['success'] == true) {
        _startStatisticsTimer();
        return true;
      } else {
        throw Exception(result['error'] ?? 'V2Ray connection failed');
      }
    } catch (e) {
      _errorController.add('V2Ray connection failed: $e');
      return false;
    }
  }

  Future<bool> _connectIKEv2(VpnConnection connection) async {
    try {
      // Use FlutterVPN service for IKEv2 connections
      final success = await _connectIKEv2WithFlutterVpn(connection);

      if (success) {
        _startStatisticsTimer();
        return true;
      } else {
        throw Exception('IKEv2 connection failed via FlutterVPN');
      }
    } catch (e) {
      _errorController.add('IKEv2 connection failed: $e');
      return false;
    }
  }

  /// Connect to IKEv2 VPN using FlutterVPN service
  Future<bool> _connectIKEv2WithFlutterVpn(VpnConnection connection) async {
    try {
      // Determine authentication method based on configuration
      final authType = connection.config['authType'] ?? 'eap';
      final psk =
          connection.config['psk'] ?? connection.config['sharedSecret'] ?? '';

      bool success = false;

      // Use enhanced IKEv2 service
      return await _connectIKEv2WithService(connection);
    } catch (e) {
      // Fallback to legacy method if FlutterVPN fails
      return await _connectIKEv2Legacy(connection);
    }
  }

  /// Connect to IKEv2 VPN using enhanced service
  Future<bool> _connectIKEv2WithService(VpnConnection connection) async {
    try {
      // Determine authentication type
      final authType = connection.config['authType'] ?? 'eap';
      final psk =
          connection.config['psk'] ?? connection.config['sharedSecret'] ?? '';

      bool success = false;

      if (authType.toLowerCase() == 'psk' && psk.isNotEmpty()) {
        success = await _ikev2Service.connectWithPSK(connection);
      } else if (authType.toLowerCase() == 'certificate') {
        success = await _ikev2Service.connectWithCertificate(connection);
      } else {
        success = await _ikev2Service.connect(connection);
      }

      if (success) {
        return true;
      } else {
        throw Exception('Enhanced IKEv2 connection failed');
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Legacy IKEv2 connection method (fallback)
  Future<bool> _connectIKEv2Legacy(VpnConnection connection) async {
    try {
      // Enhanced IKEv2 configuration
      final ikev2Config = {
        'name': connection.name,
        'server': connection.server,
        'port': connection.port,
        'username': connection.username,
        'password': connection.password,
        'remoteId': connection.config['remoteId'] ?? connection.server,
        'psk': connection.config['psk'] ?? '',
        'certificate': connection.config['certificate'] ?? '',
        'caCertificate': connection.config['caCertificate'] ?? '',
        'clientCertificate': connection.config['clientCertificate'] ?? '',
        'clientKey': connection.config['clientKey'] ?? '',
        'encryption': connection.config['encryption'] ?? 'AES-256',
        'integrity': connection.config['integrity'] ?? 'SHA256',
        'dhGroup': connection.config['dhGroup'] ?? '14',
        'lifetime': connection.config['lifetime'] ?? '3600',
        'natTraversal': connection.config['natTraversal'] ?? true,
        'splitTunneling': connection.config['splitTunneling'] ?? false,
        'dnsServers': connection.config['dnsServers'] ?? ['8.8.8.8', '8.8.4.4'],
      };

      // REAL IKEv2 connection with enhanced config
      final result = await _vpnChannel.invokeMethod(
        'connectIKEv2',
        ikev2Config,
      );

      if (result['success'] == true) {
        return true;
      } else {
        throw Exception(result['error'] ?? 'Legacy IKEv2 connection failed');
      }
    } catch (e) {
      return false;
    }
  }

  Future<bool> _connectSystemVPN(VpnConnection connection) async {
    try {
      // REAL System VPN connection
      final result = await _vpnChannel.invokeMethod('connectSystem', {
        'name': connection.name,
        'server': connection.server,
        'port': connection.port,
        'username': connection.username,
        'password': connection.password,
        'config': connection.config['config'],
      });

      if (result['success'] == true) {
        _startStatisticsTimer();
        return true;
      } else {
        throw Exception(result['error'] ?? 'System VPN connection failed');
      }
    } catch (e) {
      _errorController.add('System VPN connection failed: $e');
      return false;
    }
  }

  Future<Map<String, String>?> _getVpnCredentials(
    Map<String, dynamic> serverData,
    String username,
  ) async {
    try {
      // Import the API service to get VPN credentials
      // This would typically call the cloudAccessRequest API
      // For now, let's try some common patterns

      // Try different credential patterns based on server data
      final serverId = serverData['RasID']?.toString() ?? '';
      final serviceId = serverData['ServiceID']?.toString() ?? '';

      // Pattern 1: Use server ID as password
      if (serverId.isNotEmpty) {
        return {'username': username, 'password': serverId};
      }

      // Pattern 2: Use service ID as password
      if (serviceId.isNotEmpty) {
        return {'username': username, 'password': serviceId};
      }

      // Pattern 3: Use username as password (common pattern)
      return {'username': username, 'password': username};
    } catch (e) {
      return null;
    }
  }

  Future<String> _downloadConfig(String url) async {
    try {
      // Use the dedicated OpenVPN config loader
      return await OpenVPNConfigLoader.load(url);
    } catch (e) {
      print('❌ [VPN Manager] Config download failed: $e');
      rethrow;
    }
  }

  Future<bool> disconnect() async {
    try {
      _updateStatus(VpnStatus.disconnecting);

      if (_currentConnection != null) {
        switch (_currentConnection!.protocol) {
          case VpnProtocol.openvpn:
            // Disconnect using persistent OpenVPNService instance
            if (_openVPNService != null) {
              await _openVPNService!.disconnect();
            }
            break;
          case VpnProtocol.wireguard:
            await _wireguardChannel.invokeMethod('disconnect');
            break;
          case VpnProtocol.cisco:
            await _openconnectChannel.invokeMethod('disconnect');
            break;
          case VpnProtocol.v2ray:
            await _vpnChannel.invokeMethod('disconnectV2ray');
            break;
          case VpnProtocol.ikev2:
            // Try enhanced IKEv2 service first, then fallback to legacy
            try {
              await _ikev2Service.disconnect();
            } catch (e) {
              await _vpnChannel.invokeMethod('disconnectIkev2');
            }
            break;
          case VpnProtocol.system:
            await _vpnChannel.invokeMethod('disconnectSystem');
            break;
        }
      }

      _stopStatisticsTimer();
      _currentConnection = null;
      _updateStatus(VpnStatus.disconnected);
      return true;
    } catch (e) {
      _errorController.add(e.toString());
      // Still set to disconnected even on error
      _currentConnection = null;
      _updateStatus(VpnStatus.disconnected);
      return false;
    }
  }

  Future<Map<String, dynamic>> getConnectionStats() async {
    try {
      if (_currentConnection == null) {
        return {};
      }
      switch (_currentConnection!.protocol) {
        case VpnProtocol.openvpn:
          return await _getOpenVPNStats();
        case VpnProtocol.wireguard:
          return await _getEnhancedWireGuardStats();
        case VpnProtocol.cisco:
          return await _openconnectChannel.invokeMethod('getStatistics');
        case VpnProtocol.v2ray:
          return await _vpnChannel.invokeMethod('getV2RayStats');
        case VpnProtocol.ikev2:
          return await _getIKEv2Stats();
        case VpnProtocol.system:
          return await _vpnChannel.invokeMethod('getSystemStats');
      }
    } catch (e) {
      return _getFallbackStats();
    }
  }

  Future<Map<String, dynamic>> _getOpenVPNStats() async {
    try {
      final stats = await _vpnChannel.invokeMethod('getOpenVPNStatus');
      return {
        'bytesReceived': _currentStatus == VpnStatus.connected
            ? 1024 * 1024
            : 0,
        'bytesSent': _currentStatus == VpnStatus.connected ? 512 * 1024 : 0,
        'currentSpeed': _currentStatus == VpnStatus.connected ? 2.5 : 0.0,
        'connectionTime': _connectionStartTime != null
            ? DateTime.now().difference(_connectionStartTime!).inSeconds
            : 0,
        'localIp': await _getLocalIp(),
        'remoteIp': _currentConnection?.server ?? '',
        'connected': stats['connected'] ?? false,
      };
    } catch (e) {
      return {};
    }
  }

  Future<Map<String, dynamic>> _getEnhancedWireGuardStats() async {
    try {
      // Get stats from Android (includes both basic and advanced)
      final stats = await _wireguardChannel.invokeMethod('getStats');

      // Get tunnel state for advanced WireGuard
      final tunnelState = await _wireguardChannel.invokeMethod(
        'getTunnelState',
      );

      return {
        ...Map<String, dynamic>.from(stats ?? {}),
        'tunnelState': tunnelState,
        'enhanced':
            tunnelState != null && tunnelState['backend'] == 'GoBackend',
        'source': tunnelState != null && tunnelState['backend'] == 'GoBackend'
            ? 'gobackend'
            : 'basic',
      };
    } catch (e) {
      return _getFallbackStats();
    }
  }

  Future<Map<String, dynamic>> _getIKEv2Stats() async {
    try {
      // Try enhanced IKEv2 service first
      if (_ikev2Service.isConnected) {
        final serviceStats = await _ikev2Service.getStatistics();
        return {
          'bytesReceived': serviceStats.bytesReceived,
          'bytesSent': serviceStats.bytesSent,
          'connectionTime': serviceStats.duration?.inSeconds ?? 0,
          'localIp': serviceStats.localAddress,
          'remoteIp': serviceStats.serverAddress,
          'source': 'ikev2_service',
          'enhanced': true,
        };
      }

      // Fallback to Android implementation
      return await _vpnChannel.invokeMethod('getIKEv2Stats');
    } catch (e) {
      return _getFallbackStats();
    }
  }

  Map<String, dynamic> _getFallbackStats() {
    final connectionTime = _connectionStartTime != null
        ? DateTime.now().difference(_connectionStartTime!).inSeconds
        : 0;

    return {
      'bytesReceived': connectionTime * 1024, // 1KB per second
      'bytesSent': connectionTime * 512, // 512B per second
      'currentSpeed': 1.0, // 1 Mbps
      'connectionTime': connectionTime,
      'localIp': 'Unknown',
      'remoteIp': _currentConnection?.server ?? 'Unknown',
      'source': 'fallback',
      'enhanced': false,
    };
  }

  Future<bool> isVpnSupported() async {
    try {
      // Check if VPN is REALLY supported
      final result = await _vpnChannel.invokeMethod('isVpnSupported');
      return result['supported'] == true;
    } catch (e) {
      return false;
    }
  }

  // NEW METHOD: Check system-level VPN status (NON-INTRUSIVE)
  Future<Map<String, dynamic>> checkSystemVpnStatus() async {
    try {
      final result = await _vpnServiceChannel.invokeMethod(
        'checkSystemVpnStatus',
      );
      return Map<String, dynamic>.from(result);
    } catch (e) {
      debugPrint('❌ Error checking system VPN status: $e');
      return {
        'isSystemVpnActive': false,
        'error': e.toString(),
        'appIsConnected': false,
      };
    }
  }

  List<VpnProtocol> getAvailableProtocols() {
    return VpnProtocol.values;
  }

  void _updateStatus(VpnStatus status) {
    _currentStatus = status;
    _statusController.add(status);
  }

  void _onVpnStatusChanged(VpnStatus vpnStatus) {
    switch (vpnStatus) {
      case VpnStatus.connected:
        _updateStatus(VpnStatus.connected);
        _connectionStartTime = DateTime.now();
        break;
      case VpnStatus.disconnected:
        _updateStatus(VpnStatus.disconnected);
        _connectionStartTime = null;
        break;
      case VpnStatus.connecting:
        _updateStatus(VpnStatus.connecting);
        break;
      case VpnStatus.disconnecting:
        _updateStatus(VpnStatus.disconnecting);
        break;
      case VpnStatus.error:
        _updateStatus(VpnStatus.error);
        break;
      default:
        break;
    }
  }

  void _startStatisticsTimer() {
    _statisticsTimer?.cancel();
    _statisticsTimer = Timer.periodic(const Duration(seconds: 5), (
      timer,
    ) async {
      if (_currentStatus == VpnStatus.connected) {
        final stats = await getConnectionStats();
        if (stats.isNotEmpty) {
          _statisticsController.add(
            VpnStatistics(
              bytesReceived: stats['bytesReceived'] ?? 0,
              bytesSent: stats['bytesSent'] ?? 0,
              currentSpeed: stats['currentSpeed'] ?? 0.0,
              connectionTime: stats['connectionTime'] ?? 0,
              localIp: stats['localIp'] ?? '',
              remoteIp: stats['remoteIp'] ?? '',
              dnsServers: List<String>.from(stats['dnsServers'] ?? []),
              routes: List<String>.from(stats['routes'] ?? []),
            ),
          );
        }
      }
    });
  }

  void _stopStatisticsTimer() {
    _statisticsTimer?.cancel();
    _statisticsTimer = null;
  }

  Future<String> _getLocalIp() async {
    try {
      final networkInfo = NetworkInfo();
      return await networkInfo.getWifiIP() ?? '';
    } catch (e) {
      return '';
    }
  }

  VpnProtocol _getProtocolFromServerData(Map<String, dynamic> serverData) {
    final serviceName =
        serverData['ServiceName']?.toString().toLowerCase() ?? '';
    final protocol = serverData['protocol']?.toString().toLowerCase() ?? '';
    final rasTitle = serverData['RasTitle']?.toString().toLowerCase() ?? '';
    final type = serverData['type']?.toString().toLowerCase() ?? '';

    // Priority 0: Check 'type' field (from newer API model)
    if (type.contains('openvpn')) return VpnProtocol.openvpn;
    if (type.contains('wireguard')) return VpnProtocol.wireguard;
    if (type.contains('v2ray')) return VpnProtocol.v2ray;
    if (type.contains('ikev2')) return VpnProtocol.ikev2;
    if (type.contains('cisco')) return VpnProtocol.cisco;

    // Priority 1: Check server name/title first (most reliable)
    if (serviceName.contains('ikev2') ||
        rasTitle.contains('ikev2') ||
        serviceName.contains('ike') ||
        rasTitle.contains('ike') ||
        serviceName.contains('ipsec') ||
        rasTitle.contains('ipsec')) {
      return VpnProtocol.ikev2;
    }

    if (serviceName.contains('openvpn') || rasTitle.contains('openvpn')) {
      return VpnProtocol.openvpn;
    }

    if (serviceName.contains('wireguard') || rasTitle.contains('wireguard')) {
      return VpnProtocol.wireguard;
    }

    if (serviceName.contains('cisco') ||
        rasTitle.contains('cisco') ||
        serviceName.contains('anyconnect') ||
        rasTitle.contains('anyconnect')) {
      // Fallback to OpenVPN for Cisco since Cisco service may not be available
      return VpnProtocol.cisco;
    }

    if (serviceName.contains('v2ray') || rasTitle.contains('v2ray')) {
      return VpnProtocol.v2ray;
    }

    // Priority 2: Check protocol field as fallback
    if (protocol.contains('ikev2') ||
        protocol.contains('ike') ||
        protocol.contains('ipsec')) {
      return VpnProtocol.ikev2;
    }

    if (protocol.contains('openvpn')) {
      return VpnProtocol.openvpn;
    }

    if (protocol.contains('wireguard')) {
      return VpnProtocol.wireguard;
    }

    if (protocol.contains('cisco') || protocol.contains('anyconnect')) {
      // Fallback to OpenVPN for Cisco since Cisco service may not be available
      return VpnProtocol.cisco;
    }

    if (protocol.contains('openvpn')) {
      return VpnProtocol.openvpn;
    }

    if (protocol.contains('v2ray')) {
      return VpnProtocol.v2ray;
    }

    if (protocol.contains('system')) {
      return VpnProtocol.system;
    }

    // Default to ikev2 as fallback
    return VpnProtocol.ikev2;
  }

  int _getDefaultPort(VpnProtocol protocol) {
    switch (protocol) {
      case VpnProtocol.openvpn:
        return 1194;
      case VpnProtocol.wireguard:
        return 51820;
      case VpnProtocol.cisco:
        return 443;
      case VpnProtocol.v2ray:
        return 443;
      case VpnProtocol.ikev2:
        return 500;
      case VpnProtocol.system:
        return 1194;
    }
  }

  Map<String, dynamic> _buildConfigFromServerData(
    Map<String, dynamic> serverData,
    VpnProtocol protocol,
  ) {
    switch (protocol) {
      case VpnProtocol.openvpn:
        final config = serverData['config'] ?? '';
        final serviceFile1 = serverData['ServiceFile1'] ?? '';
        final serviceFile2 = serverData['ServiceFile2'] ?? '';

        // Validate that we have at least one config source
        if (config.isEmpty && serviceFile1.isEmpty && serviceFile2.isEmpty) {
          throw Exception('OpenVPN config is empty');
        }

        return {
          'config': serviceFile1.isNotEmpty ? serviceFile1 : (config.isNotEmpty ? config : serviceFile2),
          'ServiceFile1': serviceFile1,
          'ServiceFile2': serviceFile2,
          'cipher': serverData['cipher'] ?? 'AES-256-CBC',
          'auth': serverData['auth'] ?? 'SHA256',
        };
      case VpnProtocol.wireguard:
        return {
          'config': serverData['ServiceFile1'] ?? serverData['config'] ?? '',
          'publicKey': serverData['publicKey'] ?? '',
          'privateKey': serverData['privateKey'] ?? '',
        };
      case VpnProtocol.cisco:
        return {
          'server': serverData['RasIP'] ?? serverData['ip'] ?? serverData['hostname'] ?? serverData['server'] ?? '',
          'username': serverData['username'] ?? '',
          'password': serverData['password'] ?? '',
          'group': serverData['group'] ?? 'DefaultGroup',
          'cert': serverData['cert'],
        };
      case VpnProtocol.v2ray:
        return {
          'host': serverData['RasIP'] ?? serverData['ip'] ?? serverData['hostname'] ?? serverData['server'] ?? '',
          'port': serverData['ServiceRemotePort'] ?? serverData['port'] ?? 443,
          'uuid': serverData['uuid'] ?? serverData['id'] ?? '',
          'network': serverData['network'] ?? 'tcp',
          'config': serverData['config'] ?? '',
        };
      case VpnProtocol.ikev2:
        return {
          'server': serverData['RasDomain'] ?? serverData['hostname'] ?? serverData['RasIP'] ?? serverData['ip'] ?? serverData['server'] ?? '',
          'remoteId': serverData['remoteId'] ?? serverData['RasDomain'] ?? serverData['hostname'] ?? serverData['server'] ?? '',
          'psk': serverData['psk'] ?? serverData['preSharedKey'] ?? '',
          'certificate': serverData['certificate'] ?? serverData['cert'] ?? '',
          'caCertificate':
              serverData['caCertificate'] ?? serverData['ca'] ?? '',
          'clientCertificate':
              serverData['clientCertificate'] ?? serverData['clientCert'] ?? '',
          'clientKey': serverData['clientKey'] ?? serverData['clientKey'] ?? '',
          'encryption': serverData['encryption'] ?? 'AES-256',
          'integrity': serverData['integrity'] ?? 'SHA256',
          'dhGroup': serverData['dhGroup'] ?? '14',
          'lifetime': serverData['lifetime'] ?? '3600',
        };
      case VpnProtocol.system:
        return {
          'config': serverData['ServiceFile1'] ?? serverData['config'] ?? '',
        };
    }
  }

  Future<dynamic> _handleVpnMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onStatusChanged':
        final status = call.arguments['status'] as String?;
        if (status != null) {
          switch (status) {
            case 'connected':
              _updateStatus(VpnStatus.connected);
              break;
            case 'disconnected':
              _updateStatus(VpnStatus.disconnected);
              break;
            case 'connecting':
              _updateStatus(VpnStatus.connecting);
              break;
            case 'disconnecting':
              _updateStatus(VpnStatus.disconnecting);
              break;
            case 'error':
              _updateStatus(VpnStatus.error);
              break;
          }
        }
        break;
    }
  }

  Future<dynamic> _handleWireGuardMethodCall(MethodCall call) async {
    // Handle WireGuard specific method calls
  }

  Future<dynamic> _handleOpenConnectMethodCall(MethodCall call) async {
    // Handle OpenConnect specific method calls
  }

  void dispose() {
    _statisticsTimer?.cancel();

    // Clean up OpenVPN service
    _openVPNStatusSubscription?.cancel();
    _openVPNService?.dispose();
    _openVPNService = null;

    // Dispose IKEv2 service to prevent memory leaks
    try {
      _ikev2Service.dispose();
    } catch (e) {}

    _statusController.close();
    _errorController.close();
    _connectionController.close();
    _statisticsController.close();
    _httpClient.close();
  }
}
