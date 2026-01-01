import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'vpn_manager.dart';
import 'vpn_protocols/vpn_protocol_manager.dart';
import 'vpn_protocols/enhanced_protocol_service.dart';
// import 'vpn_protocols/openvpn_service.dart' as openvpn;  // Temporarily disabled
import 'secure_credentials_service.dart';

/// VPN State Event Listener Service
/// Provides centralized state management for all VPN connections across protocols
class VPNStateListener extends ChangeNotifier {
  static final VPNStateListener _instance = VPNStateListener._internal();
  factory VPNStateListener() => _instance;
  VPNStateListener._internal();

  // Current VPN state
  VpnStatus _currentStatus = VpnStatus.disconnected;
  VpnConnection? _currentConnection;
  VPNProtocol? _currentProtocol;
  String? _errorMessage;
  bool _isInitialized = false;

  // Connection timeout management
  Timer? _connectionTimeoutTimer;
  DateTime? _connectionStartTime;
  static const Duration _connectionTimeout = Duration(seconds: 30);

  // Stream controllers for real-time updates
  final StreamController<VpnStatus> _statusController =
      StreamController<VpnStatus>.broadcast();
  final StreamController<VpnConnection?> _connectionController =
      StreamController<VpnConnection?>.broadcast();
  final StreamController<VPNProtocol?> _protocolController =
      StreamController<VPNProtocol?>.broadcast();
  final StreamController<String?> _errorController =
      StreamController<String?>.broadcast();

  // Protocol manager instance
  final VPNProtocolManager _protocolManager = VPNProtocolManager();

  // Enhanced protocol service for advanced Android integration
  final EnhancedProtocolService _enhancedService = EnhancedProtocolService();

  // Secure credentials service
  final SecureCredentialsService _credentialsService =
      SecureCredentialsService();

  // Enhanced features tracking
  bool _useEnhancedFeatures = false;

  // Initialization flag - ignore status updates during initialization
  bool _isInitializingState = false;

  // Getters
  VpnStatus get currentStatus => _currentStatus;
  VpnConnection? get currentConnection => _currentConnection;
  VPNProtocol? get currentProtocol => _currentProtocol;
  String? get errorMessage => _errorMessage;
  bool get isInitialized => _isInitialized;
  bool get isConnected => _currentStatus == VpnStatus.connected;
  bool get isConnecting => _currentStatus == VpnStatus.connecting;
  bool get isDisconnecting => _currentStatus == VpnStatus.disconnecting;
  bool get isDisconnected => _currentStatus == VpnStatus.disconnected;
  VPNProtocolManager get protocolManager => _protocolManager;

  // Streams
  Stream<VpnStatus> get statusStream => _statusController.stream;
  Stream<VpnConnection?> get connectionStream => _connectionController.stream;
  Stream<VPNProtocol?> get protocolStream => _protocolController.stream;
  Stream<String?> get errorStream => _errorController.stream;

  // Initialize the state listener
  Future<void> initialize() async {
    try {
      // Initialize enhanced protocol service first
      try {
        await _enhancedService.initialize();
        _useEnhancedFeatures = _enhancedService.supportsAdvancedFeatures;

        // Listen to enhanced service updates
        _enhancedService.statusStream.listen(_onEnhancedStatusUpdate);
        _enhancedService.statisticsStream.listen(_onEnhancedStatisticsUpdate);
      } catch (e) {
        debugPrint('⚠️ Enhanced service initialization failed: $e');
        _useEnhancedFeatures = false;
      }

      // Initialize standard protocol manager as fallback
      await _protocolManager.initializeAll();

      // Listen to protocol manager status updates
      _protocolManager.statusStream.listen(_onProtocolStatusUpdate);
      _protocolManager.protocolStream.listen(_onProtocolUpdate);

      await _loadLastKnownState();

      _isInitialized = true;
      notifyListeners();

      // Wait for any async status updates to arrive before unblocking
      await Future.delayed(Duration(milliseconds: 500));
      _isInitializingState = false;
    } catch (e) {
      _errorMessage = 'Failed to initialize VPN State Listener: $e';
      notifyListeners();
      debugPrint('❌ Error initializing VPN State Listener: $e');
      _isInitializingState = false;
    }
  }

  Future<String> _downloadWireGuardConfig(String url) async {
    final response = await http.get(
      Uri.parse(url),
      headers: {
        'User-Agent': 'MyVPN/1.0',
        'Accept': '*/*',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Failed to download WireGuard config: HTTP ${response.statusCode}',
      );
    }

    final body = response.body;
    if (!_isValidWireGuardConfigContent(body)) {
      throw Exception('Downloaded content is not a valid WireGuard config');
    }

    return body;
  }

  bool _isValidWireGuardConfigContent(String content) {
    if (content.trim().isEmpty) return false;
    final lower = content.toLowerCase();
    if (lower.contains('<html') ||
        lower.contains('<!doctype') ||
        lower.contains('<body')) {
      return false;
    }

    return content.contains('[Interface]') && content.contains('[Peer]');
  }

  String? _extractWireGuardEndpoint(String config) {
    final match = RegExp(
      r'^\s*Endpoint\s*=\s*([^\s]+)\s*$',
      multiLine: true,
    ).firstMatch(config);
    return match?.group(1);
  }

  // Connect to VPN using server data
  Future<void> connectWithServerData(Map<String, dynamic> serverData) async {
    try {
      _updateStatus(VpnStatus.connecting);
      _clearError();

      // Start connection timeout timer
      _startConnectionTimeout();

      // Determine protocol from server data
      final protocol = _getProtocolFromServer(serverData);
      if (protocol == null) {
        throw Exception('Unable to determine VPN protocol from server data');
      }

      // Get stored credentials BEFORE building config
      String? username = serverData['username'];
      String? password = serverData['password'];

      // Check if credentials are missing or empty
      if (username == null ||
          password == null ||
          username.isEmpty ||
          password.isEmpty) {
        final storedCredentials = await _credentialsService.getCredentials();
        username = (username?.isNotEmpty == true)
            ? username
            : storedCredentials['username'];
        password = (password?.isNotEmpty == true)
            ? password
            : storedCredentials['password'];
      }

      // Add credentials to server data so they're available in config building
      final serverDataWithCredentials = Map<String, dynamic>.from(serverData);
      serverDataWithCredentials['username'] = username;
      serverDataWithCredentials['password'] = password;

      // Get configuration for the protocol (now with credentials)
      final config = await _getProtocolConfig(
        protocol,
        serverDataWithCredentials,
      );

      // Set connecting status BEFORE attempting connection
      _updateStatus(VpnStatus.connecting);

      // CRITICAL: Set protocol BEFORE connecting so status updates aren't blocked!
      _currentProtocol = protocol;
      _protocolController.add(protocol);

      // Connect using protocol manager (will wait until actually connected for V2Ray)
      await _protocolManager.connect(protocol: protocol, config: config);

      // Update connection info
      _currentConnection = VpnConnection(
        id: (serverData['RasID'] ?? serverData['id'])?.toString() ?? '',
        name: (serverData['RasTitle'] ?? serverData['hostname'] ?? serverData['name'])?.toString() ?? 'VPN Connection',
        server: (serverData['RasIP'] ?? serverData['ip'] ?? serverData['hostname'])?.toString() ?? '',
        port: int.tryParse((serverData['ServiceRemotePort'] ?? serverData['port'])?.toString() ?? '1194') ?? 1194,
        username: username ?? '',
        password: password ?? '',
        protocol: _convertProtocol(protocol),
        config: serverData,
        createdAt: DateTime.now(),
      );

      // Save state to persistent storage
      await _saveCurrentState();
    } catch (e) {
      _errorMessage = 'Connection failed: $e';
      _updateStatus(VpnStatus.error);
      debugPrint('Error connecting to VPN: $e');
      rethrow;
    }
  }

  // Connect using configuration
  Future<void> connect(Map<String, dynamic> config) async {
    try {
      _updateStatus(VpnStatus.connecting);
      _clearError();

      // Start connection timeout timer
      _startConnectionTimeout();

      // Determine protocol from config
      final protocol = _getProtocolFromConfig(config);
      if (protocol == null) {
        throw Exception('Unable to determine VPN protocol from config');
      }

      // CRITICAL: Set protocol BEFORE connecting so status updates aren't blocked!
      _currentProtocol = protocol;
      _protocolController.add(protocol);

      // Process config for protocols that need it
      Map<String, dynamic> processedConfig = config;
      if (protocol == VPNProtocol.openvpn || protocol == VPNProtocol.cisco) {
        processedConfig = await _getProtocolConfig(protocol, config);
      }

      // Choose connection method based on enhanced features availability
      if (_useEnhancedFeatures &&
          _shouldUseEnhancedService(protocol, processedConfig)) {
        await _enhancedService.connect(
          config: {
            ...processedConfig,
            'protocol': protocol.toString().split('.').last,
            'useAdvanced': true,
          },
        );
      } else {
        await _protocolManager.connect(
          protocol: protocol,
          config: processedConfig,
        );
      }

      // Get stored credentials if not provided in config
      String? username = config['username'];
      String? password = config['password'];

      if (username == null || password == null) {
        final storedCredentials = await _credentialsService.getCredentials();
        username = username ?? storedCredentials['username'];
        password = password ?? storedCredentials['password'];
      }

      // Update connection info
      _currentConnection = VpnConnection(
        id:
            config['id']?.toString() ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        name: config['name']?.toString() ?? 'VPN Connection',
        server: config['server']?.toString() ?? '',
        port: int.tryParse(config['port']?.toString() ?? '1194') ?? 1194,
        username: username ?? '',
        password: password ?? '',
        protocol: _convertProtocol(protocol),
        config: config,
        createdAt: DateTime.now(),
      );

      // Notify listeners
      notifyListeners();

      // Save state to persistent storage
      await _saveCurrentState();
    } catch (e) {
      _errorMessage = 'Connection failed: $e';
      _updateStatus(VpnStatus.error);
      debugPrint('Error connecting to VPN: $e');
      rethrow;
    }
  }

  // Disconnect from VPN
  Future<void> disconnect() async {
    try {
      _updateStatus(VpnStatus.disconnecting);

      // Cancel any active timeout timer
      _cancelConnectionTimeout();

      // Disconnect using appropriate service
      if (_useEnhancedFeatures && _enhancedService.isConnected) {
        await _enhancedService.disconnect();
      } else {
        await _protocolManager.disconnect();

        // System-level kill OpenVPN service
        try {
          // OpenVPN temporarily disabled
          // final openvpnService = _protocolManager.getService(
          //   VPNProtocol.openvpn,
          // );
          // if (openvpnService != null &&
          //     openvpnService is openvpn.OpenVPNService) {
          //   debugPrint(
          //     '💀 SYSTEM KILL: Calling system-level disconnect on OpenVPN',
          //   );
          //   await openvpnService.systemLevelDisconnect();
          // }
        } catch (e) {
          debugPrint('⚠️ System-level disconnect failed: $e');
        }
      }

      debugPrint(
        '🔌 disconnect(): Setting _currentProtocol to null (was: $_currentProtocol)',
      );
      _currentConnection = null;
      _currentProtocol = null;
      _updateStatus(VpnStatus.disconnected);

      // Save state to persistent storage
      await _saveCurrentState();
    } catch (e) {
      _errorMessage = 'Disconnection failed: $e';
      _updateStatus(VpnStatus.error);
      debugPrint('❌ Error disconnecting from VPN: $e');
      rethrow;
    }
  }

  // Get status color for UI
  Color getStatusColor() {
    switch (_currentStatus) {
      case VpnStatus.connected:
        return Colors.green;
      case VpnStatus.connecting:
        return Colors.orange;
      case VpnStatus.disconnecting:
        return Colors.orange;
      case VpnStatus.error:
        return Colors.red;
      case VpnStatus.disconnected:
      default:
        return Colors.grey;
    }
  }

  // Get status text for UI
  String getStatusText() {
    switch (_currentStatus) {
      case VpnStatus.connected:
        return 'Connected';
      case VpnStatus.connecting:
        return 'Connecting...';
      case VpnStatus.disconnecting:
        return 'Disconnecting...';
      case VpnStatus.error:
        return 'Error: $_errorMessage';
      case VpnStatus.disconnected:
      default:
        return 'Disconnected';
    }
  }

  // Get protocol name for UI
  String getProtocolName() {
    if (_currentProtocol == null) return 'None';

    switch (_currentProtocol!) {
      case VPNProtocol.openvpn:
        return 'OpenVPN';
      case VPNProtocol.wireguard:
        return 'WireGuard';
      case VPNProtocol.ikev2:
        return 'IKEv2';
      case VPNProtocol.sstp:
        return 'SSTP';
      case VPNProtocol.openconnect:
        return 'OpenConnect';
      case VPNProtocol.cisco:
        return 'Cisco VPN';
      case VPNProtocol.v2ray:
        return 'V2Ray';
    }
  }

  // Protocol determination methods
  VPNProtocol? _getProtocolFromServer(Map<String, dynamic> serverData) {
    final serviceName =
        serverData['ServiceName']?.toString().toLowerCase() ??
        serverData['ServiceTitle']?.toString().toLowerCase() ??
        '';
    final rasTitle = serverData['RasTitle']?.toString().toLowerCase() ?? '';
    final protocol = serverData['protocol']?.toString().toLowerCase() ?? '';
    final type = serverData['type']?.toString().toLowerCase() ?? '';

    // Priority 0: Check 'type' field from Server model
    if (type.contains('openvpn')) return VPNProtocol.openvpn;
    if (type.contains('wireguard')) return VPNProtocol.wireguard;
    if (type.contains('v2ray')) return VPNProtocol.v2ray;
    if (type.contains('ikev2')) return VPNProtocol.ikev2;
    if (type.contains('cisco')) return VPNProtocol.cisco;

    // Priority 1: Check server name/title first (most reliable)
    if (serviceName.contains('ikev2') ||
        rasTitle.contains('ikev2') ||
        serviceName.contains('ike') ||
        rasTitle.contains('ike') ||
        serviceName.contains('ipsec') ||
        rasTitle.contains('ipsec')) {
      return VPNProtocol.ikev2;
    }

    if (serviceName.contains('openvpn') || rasTitle.contains('openvpn')) {
      return VPNProtocol.openvpn;
    }

    if (serviceName.contains('wireguard') || rasTitle.contains('wireguard')) {
      return VPNProtocol.wireguard;
    }

    if (serviceName.contains('cisco') ||
        rasTitle.contains('cisco') ||
        serviceName.contains('anyconnect') ||
        rasTitle.contains('anyconnect') ||
        serviceName.contains('asa') ||
        rasTitle.contains('asa') ||
        serviceName.contains('adaptive security appliance') ||
        rasTitle.contains('adaptive security appliance')) {
      // Fallback to OpenVPN for Cisco since Cisco service may not be available
      return VPNProtocol.cisco;
    }

    if (serviceName.contains('sstp') || rasTitle.contains('sstp')) {
      return VPNProtocol.sstp;
    }

    if (serviceName.contains('openconnect') ||
        rasTitle.contains('openconnect')) {
      return VPNProtocol.openconnect;
    }

    if (serviceName.contains('v2ray') ||
        rasTitle.contains('v2ray') ||
        serviceName.contains('vmess') ||
        rasTitle.contains('vmess') ||
        serviceName.contains('vless') ||
        rasTitle.contains('vless')) {
      return VPNProtocol.v2ray;
    }

    // Priority 2: Check protocol field as fallback
    if (protocol.contains('ikev2') ||
        protocol.contains('ike') ||
        protocol.contains('ipsec')) {
      return VPNProtocol.ikev2;
    }

    if (protocol.contains('openvpn')) {
      return VPNProtocol.openvpn;
    }

    if (protocol.contains('wireguard')) {
      return VPNProtocol.wireguard;
    }

    if (protocol.contains('cisco') || protocol.contains('anyconnect')) {
      return VPNProtocol.cisco;
    }

    if (protocol.contains('sstp')) {
      return VPNProtocol.sstp;
    }

    if (protocol.contains('openconnect')) {
      return VPNProtocol.openconnect;
    }

    if (protocol.contains('v2ray') ||
        protocol.contains('vmess') ||
        protocol.contains('vless')) {
      return VPNProtocol.v2ray;
    }

    return null;
  }

  VPNProtocol? _getProtocolFromConfig(Map<String, dynamic> config) {
    // Use the same protocol detection logic as VPN Manager
    final serviceName = config['ServiceName']?.toString().toLowerCase() ?? '';
    final rasTitle = config['RasTitle']?.toString().toLowerCase() ?? '';
    final protocol = config['protocol']?.toString().toLowerCase() ?? '';

    // Check ServiceName first
    if (serviceName.contains('openvpn')) {
      return VPNProtocol.openvpn;
    } else if (serviceName.contains('wireguard')) {
      return VPNProtocol.wireguard;
    } else if (serviceName.contains('ikev2')) {
      return VPNProtocol.ikev2;
    } else if (serviceName.contains('sstp')) {
      return VPNProtocol.sstp;
    } else if (serviceName.contains('openconnect')) {
      return VPNProtocol.openconnect;
    } else if (serviceName.contains('v2ray') ||
        serviceName.contains('vmess') ||
        serviceName.contains('vless')) {
      return VPNProtocol.v2ray;
    }

    // Check RasTitle second
    if (rasTitle.contains('openvpn')) {
      return VPNProtocol.openvpn;
    } else if (rasTitle.contains('wireguard')) {
      return VPNProtocol.wireguard;
    } else if (rasTitle.contains('ikev2')) {
      return VPNProtocol.ikev2;
    } else if (rasTitle.contains('sstp')) {
      return VPNProtocol.sstp;
    } else if (rasTitle.contains('openconnect')) {
      return VPNProtocol.openconnect;
    } else if (rasTitle.contains('v2ray') ||
        rasTitle.contains('vmess') ||
        rasTitle.contains('vless')) {
      return VPNProtocol.v2ray;
    }

    // Check protocol field as fallback
    if (protocol.contains('openvpn')) {
      return VPNProtocol.openvpn;
    } else if (protocol.contains('wireguard')) {
      return VPNProtocol.wireguard;
    } else if (protocol.contains('ikev2')) {
      return VPNProtocol.ikev2;
    } else if (protocol.contains('sstp')) {
      return VPNProtocol.sstp;
    } else if (protocol.contains('openconnect')) {
      return VPNProtocol.openconnect;
    } else if (protocol.contains('cisco') || protocol.contains('anyconnect')) {
      // Fallback to OpenVPN for Cisco since Cisco service may not be available
      return VPNProtocol.cisco;
    } else if (protocol.contains('v2ray') ||
        protocol.contains('vmess') ||
        protocol.contains('vless')) {
      return VPNProtocol.v2ray;
    }

    return null;
  }

  // Get protocol configuration
  Future<Map<String, dynamic>> _getProtocolConfig(
    VPNProtocol protocol,
    Map<String, dynamic> serverData,
  ) async {
    debugPrint('🔍 _getProtocolConfig called for: ${serverData['hostname']} (ID: ${serverData['id']})');
    // Debug: Show server data for OpenVPN
    if (protocol == VPNProtocol.openvpn) {
      serverData.forEach((key, value) {
        if (value != null) {
          final valueStr = value.toString();
          if (valueStr.isNotEmpty) {
            final preview = valueStr.length > 100
                ? '${valueStr.substring(0, 100)}...'
                : valueStr;
          } else {
            debugPrint('  ❌ $key: [EMPTY]');
          }
        } else {
          debugPrint('  ❌ $key: [NULL]');
        }
      });
    }

    switch (protocol) {
      case VPNProtocol.openvpn:
        final serviceFile1 = serverData['ServiceFile1'] ?? '';
        final serviceFile2 = serverData['ServiceFile2'] ?? '';
        final configField = serverData['config'] ?? '';

        // If no config sources are available, use a default OpenVPN config
        String configSource = '';
        
        // Priority:
        // 1. ServiceFile1 (URL)
        // 2. configField (could be URL or content)
        // 3. ServiceFile2 (URL)
        
        String urlToDownload = '';
        
        if (serviceFile1.isNotEmpty && (serviceFile1.startsWith('http://') || serviceFile1.startsWith('https://'))) {
          urlToDownload = serviceFile1;
        } else if (configField.isNotEmpty && (configField.startsWith('http://') || configField.startsWith('https://'))) {
           urlToDownload = configField;
        } else if (serviceFile2.isNotEmpty && (serviceFile2.startsWith('http://') || serviceFile2.startsWith('https://'))) {
           urlToDownload = serviceFile2;
        }

        if (urlToDownload.isNotEmpty) {
           debugPrint('📥 Downloading OpenVPN config from: $urlToDownload');
           try {
              configSource = await _downloadOpenVPNConfig(urlToDownload);
              debugPrint('✅ OpenVPN config downloaded successfully, length: ${configSource.length}');
           } catch (e) {
              debugPrint('❌ Failed to download OpenVPN config: $e');
              // If download failed, check if we have fallback content in configField
              if (configField.isNotEmpty && !configField.startsWith('http')) {
                  configSource = configField;
                  debugPrint('⚠️ Falling back to static content in config field');
              }
           }
        } else if (configField.isNotEmpty) {
           // It's not a URL, so it must be the content itself
           configSource = configField;
        }

        if (configSource.isEmpty) {
          // Use a default OpenVPN config for servers without config files
          final serverIP =
              serverData['RasIP'] ??
              serverData['ip'] ??
              serverData['hostname'] ??
              serverData['RasDomain'] ??
              'server.example.com';
          final serverPort = serverData['ServiceRemotePort'] ?? serverData['port'] ?? 1194;
          configSource =
              '''client
remote $serverIP $serverPort
proto udp
dev tun
resolv-retry infinite
nobind
cipher AES-256-CBC
auth SHA256
verb 3''';
          debugPrint(
            '⚠️ No OpenVPN config found, using default config for $serverIP:$serverPort',
          );
        }

        final config = {
          'config': configSource,
          'ServiceFile1': serviceFile1,
          'ServiceFile2': serviceFile2,
          'name': serverData['RasTitle'] ?? serverData['hostname'] ?? 'OpenVPN Connection',
          'username': serverData['username'],
          'password': serverData['password'],
          'cipher': serverData['cipher'] ?? 'AES-256-CBC',
          'auth': serverData['auth'] ?? 'SHA256',
        };

        config.forEach((key, value) {
          if (value != null) {
            final valueStr = value.toString();
            if (valueStr.isNotEmpty) {
              final preview = valueStr.length > 100
                  ? '${valueStr.substring(0, 100)}...'
                  : valueStr;
            } else {
              debugPrint('  ❌ $key: [EMPTY]');
            }
          } else {
            debugPrint('  ❌ $key: [NULL]');
          }
        });

        // Additional debug: Check the specific config field that OpenVPN service will use
        final openvpnConfigField = config['config']?.toString() ?? '';

        if (openvpnConfigField.isEmpty) {
          debugPrint('  ❌ CONFIG FIELD IS EMPTY - THIS WILL CAUSE THE ERROR!');
        } else {
          debugPrint('  ✅ Config field has content');
        }

        return config;

      case VPNProtocol.wireguard:
        String configSource = (serverData['config'] ?? '').toString();

        // Some parts of the app pass Server.toJson() (hostname/id fields) instead of Ras* fields.
        final connectionName =
            (serverData['name'] ?? serverData['RasTitle'] ?? serverData['hostname'] ?? 'WireGuard')
                .toString();

        final interfaceName = 'wg_${(serverData['id'] ?? serverData['RasID'] ?? connectionName).toString()}';

        if (configSource.isNotEmpty &&
            (configSource.startsWith('http://') ||
                configSource.startsWith('https://'))) {
          debugPrint('📥 Downloading WireGuard config from URL: $configSource');
          configSource = await _downloadWireGuardConfig(configSource);
        }

        // If config is still empty, fail early with a clear error.
        if (configSource.trim().isEmpty) {
          throw Exception('WireGuard requires config content and name');
        }

        final serverAddress = _extractWireGuardEndpoint(configSource);

        return {
          'config': configSource,
          'name': interfaceName,
          'displayName': connectionName,
          'serverAddress': serverAddress,
        };

      case VPNProtocol.sstp:
        return {
          'server': serverData['RasIP'] ?? serverData['ip'] ?? serverData['hostname'] ?? serverData['server'] ?? '',
          'username': serverData['username'] ?? '',
          'password': serverData['password'] ?? '',
          'domain': serverData['RasDomain'] ?? serverData['hostname'] ?? '',
        };

      case VPNProtocol.ikev2:
        return {
          'server': serverData['RasDomain'] ?? serverData['hostname'] ?? serverData['RasIP'] ?? serverData['ip'] ?? serverData['server'] ?? '',
          'port': serverData['ServiceRemotePort'] ?? serverData['port'] ?? 500,
          'username': serverData['username'] ?? '',
          'password': serverData['password'] ?? '',
          'remoteId':
              serverData['remoteId'] ??
              serverData['RasDomain'] ??
              serverData['hostname'] ??
              serverData['RasIP'] ??
              serverData['ip'] ??
              '',
          'authType': serverData['authType'] ?? 'eap',
          'psk': serverData['psk'] ?? serverData['preSharedKey'] ?? '',
          'encryption': serverData['encryption'] ?? 'AES-256',
          'integrity': serverData['integrity'] ?? 'SHA256',
          'dhGroup': serverData['dhGroup'] ?? '14',
          'natTraversal': serverData['natTraversal'] ?? true,
          'splitTunneling': serverData['splitTunneling'] ?? false,
          'dnsServers': serverData['dnsServers'] ?? ['8.8.8.8', '8.8.4.4'],
          'serverIdentifier':
              serverData['serverIdentifier'] ??
              serverData['RasDomain'] ??
              serverData['RasIP'] ??
              '',
          'clientIdentifier':
              serverData['clientIdentifier'] ?? serverData['username'] ?? '',
        };

      case VPNProtocol.openconnect:
        return {
          'server': serverData['RasIP'] ?? serverData['ip'] ?? serverData['hostname'] ?? serverData['server'] ?? '',
          'username': serverData['username'] ?? '',
          'password': serverData['password'] ?? '',
          'group': serverData['group'],
          'cert': serverData['cert'],
        };

      case VPNProtocol.cisco:
        final server = serverData['RasIP'] ?? serverData['ip'] ?? serverData['hostname'] ?? serverData['server'] ?? '';
        final username = serverData['username'] ?? '';
        final password = serverData['password'] ?? '';
        final group = serverData['group'] ?? 'DefaultGroup';

        // Debug: Log server data for Cisco
        print('🔍 Cisco VPN server data: $serverData');
        print(
          '🔍 Cisco VPN extracted: server=$server, username=$username, group=$group',
        );

        return {
          'server': server,
          'username': username,
          'password': password,
          'group': group,
          'cert': serverData['cert'],
        };

      case VPNProtocol.v2ray:
        return {
          'config': serverData['config'] ?? serverData['v2ray_config'] ?? '',
          'v2ray_config':
              serverData['v2ray_config'] ?? serverData['config'] ?? '',
          'vmess_link': serverData['vmess_link'] ?? '',
          'server_name': serverData['RasTitle'] ?? serverData['hostname'] ?? 'V2Ray Connection',
          'host': serverData['RasIP'] ?? serverData['ip'] ?? serverData['RasDomain'] ?? serverData['hostname'] ?? '',
          'port': serverData['ServiceRemotePort'] ?? serverData['port'] ?? 443,
          'id': serverData['id'] ?? serverData['uuid'] ?? '',
          'alterId': serverData['alter_id'] ?? serverData['alterId'] ?? 0,
          'security': serverData['security'] ?? 'auto',
          'protocol': serverData['network'] ?? serverData['protocol'] ?? 'tcp',
          'network': serverData['network'] ?? 'tcp',
          'path': serverData['path'] ?? '',
          'tls': serverData['tls'] ?? '',
        };
    }
  }

  // Convert VPNProtocol to VpnProtocol enum
  VpnProtocol _convertProtocol(VPNProtocol protocol) {
    switch (protocol) {
      case VPNProtocol.openvpn:
        return VpnProtocol.openvpn;
      case VPNProtocol.wireguard:
        return VpnProtocol.wireguard;
      case VPNProtocol.ikev2:
        return VpnProtocol.ikev2;
      case VPNProtocol.sstp:
        return VpnProtocol.cisco; // Using cisco as closest match
      case VPNProtocol.openconnect:
        return VpnProtocol.cisco; // Using cisco as closest match
      case VPNProtocol.cisco:
        return VpnProtocol.cisco;
      case VPNProtocol.v2ray:
        return VpnProtocol.v2ray;
    }
  }

  // Protocol status update handler
  void _onProtocolStatusUpdate(Map<String, dynamic> statusData) {
    debugPrint('📡 VPN State Listener received status update: $statusData');
    debugPrint('   Current status: $_currentStatus');
    debugPrint('   Current protocol: $_currentProtocol');

    // Ignore status updates during initialization
    if (_isInitializingState) {
      debugPrint('🚫 BLOCKED: Status update ignored (still initializing)');
      return;
    }

    // CRITICAL: Reject "connected" status when no protocol is active
    if (_currentProtocol == null) {
      final status = statusData['status'];
      if (status != null) {
        final statusStr = status.toString().toLowerCase();
        if (statusStr.contains('connected') &&
            !statusStr.contains('disconnected')) {
          debugPrint(
            '🚫 BLOCKED: "Connected" status rejected - no active protocol!',
          );
          return;
        }
      }
    }

    // Check if this is a stage update (has 'stage' field) or status update (has 'status' field)
    if (statusData.containsKey('stage')) {
      // This is a stage update - log it and also check for status
      final stage = statusData['stage'];
      final message = statusData['message'];
      final rawStage = statusData['rawStage'];
      debugPrint('🎬 VPN Stage Update: $stage - $message (raw: $rawStage)');

      // Enhanced stage-based status handling
      if (rawStage != null && rawStage is String) {
        switch (rawStage.toLowerCase()) {
          case 'connected':
            debugPrint(
              '🎯 OpenVPN stage: connected - setting status to connected',
            );
            _updateStatus(VpnStatus.connected);
            return;
          case 'connecting':
          case 'tcp_connect':
          case 'wait_connection':
          case 'authenticating':
          case 'get_config':
          case 'assign_ip':
            debugPrint(
              '🎯 OpenVPN stage: $rawStage - keeping status as connecting',
            );
            _updateStatus(VpnStatus.connecting);
            return;
          case 'disconnected':
            // SIMPLE RULE: Only IGNORE disconnected during INITIAL connection phase
            // Allow ALL other disconnected statuses (user disconnect, unexpected disconnect, etc.)
            if (_currentStatus == VpnStatus.connecting) {
              // Ignore spurious disconnected during initial connection
              debugPrint(
                '🎯 OpenVPN stage: disconnected - IGNORING (status is connecting)',
              );
            } else {
              // Accept disconnected from ANY other state (disconnecting, connected, etc.)
              debugPrint(
                '🎯 OpenVPN stage: disconnected - ACCEPTING (status is $_currentStatus)',
              );
              _updateStatus(VpnStatus.disconnected);
            }
            return;
          default:
            debugPrint('🎯 OpenVPN stage: $rawStage - processing normally');
            break;
        }
      }

      // Check if there's also a status field in stage updates
      if (statusData.containsKey('status')) {
        final status = statusData['status'];

        // Convert string status to VpnStatus enum if needed
        VpnStatus vpnStatus;
        if (status is VpnStatus) {
          vpnStatus = status;
        } else if (status is String) {
          vpnStatus = _convertStringToVpnStatus(status);
        } else {
          debugPrint(
            '❌ Unknown status type in stage update: ${status.runtimeType}',
          );
          return;
        }

        // SIMPLE RULE: Only block disconnected during INITIAL connection
        if (vpnStatus == VpnStatus.disconnected &&
            _currentStatus == VpnStatus.connecting) {
          debugPrint(
            '🚫 Stage update: Ignoring disconnected (status is connecting)',
          );
          return;
        }

        _updateStatus(vpnStatus);
      }
      return;
    }

    // This is a status update - process the status
    final status = statusData['status'];
    if (status != null) {
      // Convert string status to VpnStatus enum if needed
      VpnStatus vpnStatus;
      if (status is VpnStatus) {
        vpnStatus = status;
      } else if (status is String) {
        vpnStatus = _convertStringToVpnStatus(status);
      } else {
        debugPrint('❌ Unknown status type: ${status.runtimeType}');
        return;
      }

      // SIMPLE RULE: Only block disconnected during INITIAL connection
      debugPrint('🔍 Status update check:');
      debugPrint('   Incoming vpnStatus: $vpnStatus');
      debugPrint('   Current _currentStatus: $_currentStatus');

      if (vpnStatus == VpnStatus.disconnected &&
          _currentStatus == VpnStatus.connecting) {
        debugPrint(
          '🚫 Status update: Ignoring disconnected (status is connecting)',
        );
        return;
      }

      debugPrint('✅ Updating VPN status to: $vpnStatus');
      _updateStatus(vpnStatus);
    } else {
      debugPrint('❌ No status found in status data: $statusData');
    }
  }

  // Convert string status to VpnStatus enum
  VpnStatus _convertStringToVpnStatus(String status) {
    final statusLower = status.toLowerCase().trim();

    // Handle enum names like "VpnStatus.connected"
    if (statusLower.startsWith('vpnstatus.')) {
      final enumValue = statusLower.substring('vpnstatus.'.length);
      switch (enumValue) {
        case 'connected':
          return VpnStatus.connected;
        case 'connecting':
          return VpnStatus.connecting;
        case 'disconnected':
          return VpnStatus.disconnected;
        case 'disconnecting':
          return VpnStatus.disconnecting;
        case 'error':
          return VpnStatus.error;
        default:
          debugPrint(
            '⚠️ Unknown VpnStatus enum value: $enumValue, defaulting to disconnected',
          );
          return VpnStatus.disconnected;
      }
    }

    // Handle direct status strings
    switch (statusLower) {
      case 'connected':
        return VpnStatus.connected;
      case 'connecting':
        return VpnStatus.connecting;
      case 'disconnected':
        return VpnStatus.disconnected;
      case 'disconnecting':
        return VpnStatus.disconnecting;
      case 'error':
        return VpnStatus.error;
      default:
        return VpnStatus.disconnected;
    }
  }

  // Protocol update handler
  void _onProtocolUpdate(VPNProtocol? protocol) {
    debugPrint(
      '📡 _onProtocolUpdate called: $protocol (was: $_currentProtocol)',
    );
    _currentProtocol = protocol;
    _protocolController.add(protocol);
    notifyListeners();
  }

  // Enhanced status update handler
  void _onEnhancedStatusUpdate(Map<String, dynamic> statusData) {
    // Ignore status updates during initialization
    if (_isInitializingState) {
      return;
    }

    final status = statusData['status'] as String?;
    if (status != null) {
      final vpnStatus = _convertStringToVpnStatus(status);
      _updateStatus(vpnStatus);

      // Update protocol if provided
      final protocol = statusData['protocol'] as String?;
      if (protocol != null) {
        debugPrint('🔄 Protocol from enhanced service: $protocol');
      }
    }

    // Handle error messages
    final error = statusData['error'] as String?;
    if (error != null) {
      _errorMessage = 'Enhanced service error: $error';
      _errorController.add(_errorMessage);
      notifyListeners();
    }
  }

  // Enhanced statistics update handler
  void _onEnhancedStatisticsUpdate(Map<String, dynamic> statsData) {
    debugPrint('📊 Enhanced statistics update: ${statsData.keys.toList()}');

    // Statistics are handled by the UI components that listen to the enhanced service
    // This is just for logging and potential future processing
    if (statsData.isNotEmpty) {
      final bytesReceived = statsData['bytesReceived'] as int? ?? 0;
      final bytesSent = statsData['bytesSent'] as int? ?? 0;
      final speed = statsData['currentSpeed'] as double? ?? 0.0;

      debugPrint(
        '📈 Stats: ↓${_formatBytes(bytesReceived)} ↑${_formatBytes(bytesSent)} @${speed.toStringAsFixed(1)}Mbps',
      );
    }
  }

  // Helper method to determine if enhanced service should be used
  bool _shouldUseEnhancedService(
    VPNProtocol protocol,
    Map<String, dynamic> config,
  ) {
    if (!_useEnhancedFeatures) return false;

    // Check if protocol is supported by enhanced service
    final protocolName = protocol.toString().split('.').last;
    if (!_enhancedService.availableProtocols.contains(protocolName)) {
      return false;
    }

    // Check if config explicitly requests advanced features
    final useAdvanced = config['useAdvanced'] as bool?;
    if (useAdvanced != null) {
      return useAdvanced;
    }

    // Default to enhanced for supported protocols
    return true;
  }

  // Helper method to format bytes for display
  String _formatBytes(int bytes) {
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)}KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB';
  }

  // Start connection timeout timer
  void _startConnectionTimeout() {
    // Cancel any existing timer
    _cancelConnectionTimeout();

    _connectionStartTime = DateTime.now();
    debugPrint(
      '⏰ Starting ${_connectionTimeout.inSeconds}-second connection timeout at $_connectionStartTime',
    );

    _connectionTimeoutTimer = Timer(_connectionTimeout, () {
      debugPrint(
        '⏰ Connection timeout reached after ${_connectionTimeout.inSeconds} seconds - stopping connection attempt',
      );
      _onConnectionTimeout();
    });

    // Add debug timer to check if timer is working
    Timer.periodic(Duration(seconds: 5), (timer) {
      if (_connectionTimeoutTimer == null) {
        timer.cancel();
        return;
      }
      debugPrint(
        '⏰ Connection timeout check: ${_connectionTimeout.inSeconds - timer.tick * 5} seconds remaining, current status: $_currentStatus',
      );
      if (timer.tick >= (_connectionTimeout.inSeconds / 5).ceil()) {
        // Stop after timeout reached
        timer.cancel();
      }
    });
  }

  // Cancel connection timeout timer
  void _cancelConnectionTimeout() {
    if (_connectionTimeoutTimer != null) {
      _connectionTimeoutTimer!.cancel();
      _connectionTimeoutTimer = null;
    }
  }

  // Handle connection timeout
  void _onConnectionTimeout() {
    if (_currentStatus == VpnStatus.connecting) {
      debugPrint('❌ Connection timeout - automatically stopping connection');
      _errorMessage = 'Connection timeout: Unable to connect within 15 seconds';

      // Force disconnect using appropriate service
      try {
        if (_useEnhancedFeatures && _enhancedService.isConnected) {
          debugPrint('🚀 Force disconnecting enhanced service...');
          _enhancedService.disconnect().catchError((e) {
            debugPrint('Error during enhanced service disconnect: $e');
          });
        } else {
          debugPrint('📱 Force disconnecting protocol manager...');
          _protocolManager.disconnect().catchError((e) {
            debugPrint('Error during protocol manager disconnect: $e');
          });
        }
      } catch (e) {
        debugPrint('Error calling disconnect during timeout: $e');
      }

      // Update status to error
      debugPrint(
        '⚠️ Connection timeout: Setting _currentProtocol to null (was: $_currentProtocol)',
      );
      _currentConnection = null;
      _currentProtocol = null;
      _updateStatus(VpnStatus.error);

      debugPrint('✅ Connection timeout handled - status set to error');
    } else {
      debugPrint(
        '⚠️ Connection timeout triggered but status is not connecting: $_currentStatus',
      );
    }
  }

  // Update VPN status
  void _updateStatus(VpnStatus status) {
    // Check for timeout before updating status
    if (status == VpnStatus.connecting && _connectionStartTime != null) {
      final elapsed = DateTime.now().difference(_connectionStartTime!);
      if (elapsed >= _connectionTimeout) {
        _onConnectionTimeout();
        return; // Don't update to connecting if we're timing out
      }
    }

    _currentStatus = status;
    _statusController.add(status);
    notifyListeners();

    // Save state to persistent storage (NON-INTRUSIVE)
    _saveCurrentState();

    // Cancel timeout if we reach connected or error state
    if (status == VpnStatus.connected ||
        status == VpnStatus.error ||
        status == VpnStatus.disconnected) {
      _cancelConnectionTimeout();
      _connectionStartTime = null;
    }
  }

  // Save current VPN state to SharedPreferences (NEW METHOD)
  Future<void> _saveCurrentState() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(
        'last_vpn_status',
        _currentStatus.toString().split('.').last,
      );
      await prefs.setString(
        'last_vpn_protocol',
        _currentProtocol?.toString().split('.').last ?? '',
      );
      await prefs.setString(
        'last_vpn_server',
        _currentConnection?.server ?? '',
      );
      await prefs.setString('last_vpn_name', _currentConnection?.name ?? '');
      await prefs.setString('last_vpn_id', _currentConnection?.id ?? '');
      await prefs.setInt('last_vpn_port', _currentConnection?.port ?? 0);
      await prefs.setString(
        'last_vpn_username',
        _currentConnection?.username ?? '',
      );

      debugPrint('💾 VPN state saved: $_currentStatus - $_currentProtocol');
    } catch (e) {
      debugPrint('❌ Error saving VPN state: $e');
    }
  }

  // Clear error message
  void _clearError() {
    _errorMessage = null;
    _errorController.add(null);
    notifyListeners();
  }

  // Public method to clear error
  void clearError() {
    _clearError();
  }

  // Force reset state (for debugging stuck states)
  void forceResetState() {
    _currentStatus = VpnStatus.disconnected;
    _currentConnection = null;
    _currentProtocol = null;
    _clearError();

    // Notify all streams
    _statusController.add(_currentStatus);
    _connectionController.add(_currentConnection);
    _protocolController.add(_currentProtocol);

    // Save the reset state
    _saveCurrentState();

    notifyListeners();
  }

  // Manual status check and update (for UI synchronization issues)
  Future<void> checkAndUpdateStatus() async {
    try {
      // Don't interfere with manual disconnection process
      if (_currentStatus == VpnStatus.disconnecting) {
        return;
      }

      // Force V2Ray status check if V2Ray is the current protocol
      if (_currentProtocol == VPNProtocol.v2ray) {
        await _protocolManager.forceStatusCheck();
        // Wait a moment for the status to propagate
        await Future.delayed(Duration(milliseconds: 500));
      }

      // Check if we have an active connection but status is not connected
      if (_currentProtocol != null && _currentStatus != VpnStatus.connected) {
        // Get status from protocol manager
        final protocolStatus = await _protocolManager.getProtocolStatus(
          _currentProtocol!,
        );

        // Parse the nested status object
        final statusData = protocolStatus['status'];
        bool isConnected = false;

        if (statusData is Map<String, dynamic>) {
          isConnected =
              statusData['connected'] == true ||
              statusData['isConnected'] == true;
        } else {
          // Fallback to top-level keys
          isConnected =
              protocolStatus['connected'] == true ||
              protocolStatus['isConnected'] == true;
        }

        // Check if protocol manager shows connected but our status doesn't
        if (isConnected && _currentStatus != VpnStatus.connected) {
          debugPrint('🔧 Status sync issue detected - updating to connected');
          _updateStatus(VpnStatus.connected);
        }
      }
    } catch (e) {
      debugPrint('❌ Error during manual status check: $e');
    }
  }

  // Load last known state from persistent storage
  Future<void> _loadLastKnownState() async {
    try {
      // Block status updates during initialization
      _isInitializingState = true;

      debugPrint('🔍 Checking actual VPN state on app restart...');

      // STEP 1: Check Android system level VPN status
      final vpnManager = VpnManager();
      final systemStatus = await vpnManager.checkSystemVpnStatus();
      final isSystemVpnActive = systemStatus['isSystemVpnActive'] == true;

      debugPrint('🔍 System VPN Active: $isSystemVpnActive');

      // STEP 2: Load saved connection state from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final savedProtocol = prefs.getString('last_vpn_protocol');
      final savedServer = prefs.getString('last_vpn_server');
      final savedStatus = prefs.getString('last_vpn_status');

      debugPrint(
        '🔍 Saved State: protocol=$savedProtocol, status=$savedStatus, server=$savedServer',
      );

      // STEP 3: Determine actual state
      if (isSystemVpnActive &&
          savedProtocol != null &&
          savedStatus == 'connected') {
        // VPN is actually running! Restore the state
        debugPrint('✅ VPN is still connected - restoring state');

        _currentStatus = VpnStatus.connected;
        _currentProtocol = _parseProtocol(savedProtocol);

        // IMPORTANT: Tell protocol manager which protocol is active
        // This allows disconnect to work properly
        _protocolManager.setCurrentProtocol(_currentProtocol);
        debugPrint('✅ Protocol manager notified: $_currentProtocol is active');

        // Restore connection info if available
        if (savedServer != null) {
          _currentConnection = VpnConnection(
            id: prefs.getString('last_vpn_id') ?? 'restored',
            name: prefs.getString('last_vpn_name') ?? 'Restored Connection',
            protocol: _parseVpnProtocol(savedProtocol),
            server: savedServer,
            port: prefs.getInt('last_vpn_port') ?? 0,
            username: prefs.getString('last_vpn_username') ?? '',
            password: '', // Don't restore password for security
            config: {},
            createdAt: DateTime.now(),
          );
        }

        debugPrint(
          '✅ State restored: $_currentProtocol connected to $savedServer',
        );
      } else {
        // No active VPN or saved state doesn't match - clean up
        debugPrint('🧹 No active VPN found or state mismatch - cleaning up');

        // Only force disconnect if system says VPN is NOT active
        if (!isSystemVpnActive) {
          debugPrint(
            '🧹 FORCE CLEANING: Disconnecting all zombie VPN connections...',
          );
          await _forceDisconnectAllProtocols();
        } else {
          debugPrint(
            '⚠️ System VPN active but no saved state - starting fresh',
          );
        }

        _currentStatus = VpnStatus.disconnected;
        _currentConnection = null;
        _currentProtocol = null;

        debugPrint('✅ Clean slate: All protocols disconnected, app ready');
      }
    } catch (e) {
      debugPrint('❌ Error during state check: $e');
      // On error, default to disconnected for safety
      _currentStatus = VpnStatus.disconnected;
      _currentConnection = null;
      _currentProtocol = null;
    }
  }

  // Helper to parse protocol string to VPNProtocol enum
  VPNProtocol _parseProtocol(String protocolString) {
    switch (protocolString.toLowerCase()) {
      case 'cisco':
      case 'openconnect':
        return VPNProtocol.openconnect;
      case 'openvpn':
        return VPNProtocol.openvpn;
      case 'v2ray':
        return VPNProtocol.v2ray;
      case 'wireguard':
        return VPNProtocol.wireguard;
      case 'ikev2':
        return VPNProtocol.ikev2;
      case 'sstp':
        return VPNProtocol.sstp;
      default:
        return VPNProtocol.openvpn;
    }
  }

  // Helper to parse protocol string to VpnProtocol enum (for VpnConnection)
  VpnProtocol _parseVpnProtocol(String protocolString) {
    switch (protocolString.toLowerCase()) {
      case 'cisco':
        return VpnProtocol.cisco;
      case 'openvpn':
        return VpnProtocol.openvpn;
      case 'v2ray':
        return VpnProtocol.v2ray;
      case 'wireguard':
        return VpnProtocol.wireguard;
      case 'ikev2':
        return VpnProtocol.ikev2;
      case 'system':
        return VpnProtocol.system;
      default:
        return VpnProtocol.openvpn;
    }
  }

  // Force disconnect all protocols (kill zombie connections)
  Future<void> _forceDisconnectAllProtocols() async {
    try {
      final protocols = [
        VPNProtocol.openvpn,
        VPNProtocol.wireguard,
        VPNProtocol.ikev2,
        VPNProtocol.sstp,
        VPNProtocol.openconnect,
        VPNProtocol.cisco,
        VPNProtocol.v2ray,
      ];

      for (final protocol in protocols) {
        try {
          final service = _protocolManager.getService(protocol);
          if (service != null && service.isInitialized) {
            bool isConnected = false;

            // Special handling for OpenVPN to avoid native code issues
            if (protocol == VPNProtocol.openvpn) {
              // Access internal status directly to avoid triggering native code
              try {
                final openvpnService = service as dynamic;
                if (openvpnService.currentStatus?.toString().contains(
                      'connected',
                    ) ==
                    true) {
                  isConnected = true;
                }
              } catch (e) {
                // Fallback to disconnected
                isConnected = false;
              }
            } else {
              // For other protocols, use getStatus()
              final status = await service.getStatus();
              if (status is Map) {
                final statusStr =
                    status['status']?.toString().toLowerCase() ?? '';
                isConnected =
                    statusStr.contains('connected') &&
                    !statusStr.contains('disconnected');
              }
            }

            if (isConnected) {
              debugPrint('  🔌 Disconnecting ${protocol.toString()}...');
              await service.disconnect();
              debugPrint('  ✅ ${protocol.toString()} disconnected');
            } else {
              debugPrint('  ⏭️ ${protocol.toString()} already disconnected');
            }
          }
        } catch (e) {
          // Silently ignore errors - service might not be initialized
          debugPrint(
            '  ⚠️ ${protocol.toString()} check/disconnect skipped: $e',
          );
        }
      }

      // Wait for disconnections to complete
      await Future.delayed(Duration(milliseconds: 300));
    } catch (e) {
      debugPrint('❌ Force disconnect failed: $e');
    }
  }

  // Save current state to persistent storage
  // Clear persistent state
  Future<void> clearPersistentState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('vpn_last_status');
      await prefs.remove('vpn_last_connection');
      await prefs.remove('vpn_last_protocol');
      debugPrint('Cleared persistent VPN state');
    } catch (e) {
      debugPrint('Error clearing persistent VPN state: $e');
    }
  }

  // Download OpenVPN config from URL
  Future<String> _downloadOpenVPNConfig(String url) async {
    const browserUA =
        'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Mobile Safari/537.36';

    try {
      debugPrint('📥 Downloading OpenVPN config from: $url');

      // Get auth token if available
      String? token;
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('token'); // Matches AuthProvider storage key
      } catch (e) {
        debugPrint('⚠️ Could not get token for config download: $e');
      }

      // Prepare headers
      final headers = {'User-Agent': browserUA, 'Accept': '*/*'};
      if (token != null && token.isNotEmpty) {
      //  headers['Authorization'] = 'Bearer $token'; // Standard
      //  headers['session'] = token; // API Interceptor style
        debugPrint('🔑 Added Auth tokens (Bearer & session) to config download request');
      }

      // Attempt 1: Standard http.get
      try {
        final response = await http.get(
          Uri.parse(url),
          headers: headers,
        ).timeout(const Duration(seconds: 10));

        debugPrint('📡 Method 1 Status: ${response.statusCode}');
        if (response.statusCode == 200) {
          String content = response.body;
          debugPrint('📄 Method 1 Body Length: ${content.length}');
          debugPrint('📄 Method 1 Headers: ${response.headers}');
          
          content = _unwrapJsonConfig(content);

          debugPrint(
            '🔍 Method 1: Content length: ${content.length}, preview: ${content.length > 100 ? content.substring(0, 100) : content}',
          );

          if (content.trim().isNotEmpty && _isValidOpenVPNConfigContent(content)) {
            debugPrint('✅ Method 1 successful');
            return content;
          }
          debugPrint('⚠️ Method 1: Content didn\'t pass validation');
        } else {
          debugPrint('⚠️ Method 1 response body: ${response.body.length > 200 ? response.body.substring(0, 200) : response.body}');
        }
      } catch (e) {
        debugPrint('⚠️ Method 1 Exception: $e');
      }

      // Attempt 2: More robust http.Client approach (Alternative Streamed Download)
      debugPrint('🚀 Trying Method 2 (Alternative Streamed Download)...');
      try {
        final client = http.Client();
        final request = http.Request('GET', Uri.parse(url));
        request.headers.addAll(headers);
        request.followRedirects = true;

        final streamedResponse = await client
            .send(request)
            .timeout(const Duration(seconds: 10));
        
        debugPrint('📡 Method 2 Status: ${streamedResponse.statusCode}');
        final responseBody = await streamedResponse.stream.bytesToString();

        if (streamedResponse.statusCode == 200) {
          String content = _unwrapJsonConfig(responseBody);
          debugPrint(
            '🔍 Method 2: Content length: ${content.length}, preview: ${content.length > 100 ? content.substring(0, 100) : content}',
          );

          if (content.trim().isNotEmpty && _isValidOpenVPNConfigContent(content)) {
            debugPrint('✅ Method 2 successful');
            return content;
          }
          debugPrint('⚠️ Method 2: Content didn\'t pass validation');
        } else {
          debugPrint('⚠️ Method 2 response body: ${responseBody.length > 200 ? responseBody.substring(0, 200) : responseBody}');
        }
      } catch (e) {
        debugPrint('⚠️ Method 2 Exception: $e');
      }

      // Attempt 3: HttpClient approach (like VpnManager)
      debugPrint('🚀 Trying Method 3 (Direct HttpClient)...');
      try {
        final httpClient = HttpClient();
        httpClient.connectionTimeout = const Duration(seconds: 10);
        final request = await httpClient.getUrl(Uri.parse(url));
        // Add headers manually to HttpClientRequest
        headers.forEach((key, value) {
          request.headers.set(key, value);
        });

        final response = await request.close();
        debugPrint('📡 Method 3 Status: ${response.statusCode}');
        if (response.statusCode == 200) {
          final content = await response.transform(utf8.decoder).join();
          String unwrapped = _unwrapJsonConfig(content);

          debugPrint(
            '🔍 Method 3: Content length: ${unwrapped.length}, preview: ${unwrapped.length > 100 ? unwrapped.substring(0, 100) : unwrapped}',
          );

          if (unwrapped.trim().isNotEmpty &&
              _isValidOpenVPNConfigContent(unwrapped)) {
            debugPrint('✅ Method 3 successful');
            return unwrapped;
          }
          debugPrint('⚠️ Method 3: Content didn\'t pass validation');
        } else {
          debugPrint('⚠️ Method 3 failed - Status code: ${response.statusCode}');
        }
      } catch (e) {
        debugPrint('⚠️ Method 3 Exception: $e');
      }

      throw Exception(
        'Failed to download a valid OpenVPN config from all available methods',
      );
    } catch (e) {
      debugPrint('❌ Total failure in _downloadOpenVPNConfig: $e');
      rethrow;
    }
  }

  // Helper to unwrap JSON-encoded configs
  String _unwrapJsonConfig(String content) {
    if (content.trim().startsWith('{') && content.trim().endsWith('}')) {
      try {
        final decoded = json.decode(content);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('config')) return decoded['config'].toString();
          if (decoded.containsKey('content')) return decoded['content'].toString();
          if (decoded.containsKey('file')) return decoded['file'].toString();
          if (decoded.containsKey('data')) return decoded['data'].toString();
          if (decoded.containsKey('ovpn')) return decoded['ovpn'].toString();
        }
      } catch (e) {
        debugPrint('⚠️ Failed to decode JSON config: $e');
      }
    }
    return content;
  }

  // Check if downloaded content is a valid OpenVPN config
  bool _isValidOpenVPNConfigContent(String content) {
    if (content.trim().isEmpty) return false;

    // Remove any trailing whitespace and common binary noise if any
    final sanitizedContent = content.trim();

    // Check for common OpenVPN tags anywhere in the file (most reliable indicators)
    bool hasTags = content.contains('<ca>') ||
                   content.contains('<cert>') ||
                   content.contains('<key>') ||
                   content.contains('<tls-auth>') ||
                   content.contains('-----BEGIN CERTIFICATE-----');

    // Check for directives by scanning more lines (some configs have long comments)
    final lines = sanitizedContent.split('\n');
    bool hasClient = false;
    bool hasRemote = false;
    bool hasDev = false;
    bool hasProto = false;

    // Scan up to 50 lines to find directives
    for (final line in lines.take(50)) {
      final trimmedLine = line.trim().toLowerCase();
      if (trimmedLine.isEmpty || trimmedLine.startsWith('#') || trimmedLine.startsWith(';')) continue;

      if (trimmedLine.startsWith('client')) hasClient = true;
      if (trimmedLine.startsWith('remote ')) hasRemote = true;
      if (trimmedLine.startsWith('dev ')) hasDev = true;
      if (trimmedLine.startsWith('proto ')) hasProto = true;
    }

    // A valid config should at least have 'client' and 'remote', or tags, or enough directives
    final isValid = hasTags || (hasClient && (hasRemote || hasDev || hasProto));
    
    if (!isValid) {
      final preview = sanitizedContent.length > 200 ? sanitizedContent.substring(0, 200) : sanitizedContent;
      debugPrint('❌ OpenVPN Validation Failed. Indicators: tags=$hasTags, client=$hasClient, remote=$hasRemote, dev=$hasDev, proto=$hasProto');
      debugPrint('   Content preview: $preview');
    }

    // CRITICAL: Check for HTML content (very common when panel errors out but returns 200)
    final lowerContent = sanitizedContent.toLowerCase();
    if (lowerContent.contains('<html') ||
        lowerContent.contains('<!doctype') ||
        lowerContent.contains('<body') ||
        lowerContent.contains('<head')) {
      debugPrint('❌ Downloaded content appears to be HTML, not OpenVPN config');
      return false;
    }

    // Check for error messages
    if (lowerContent.contains('error') && (lowerContent.contains('not found') || lowerContent.contains('forbidden') || lowerContent.contains('unauthorized'))) {
       debugPrint('❌ Downloaded content appears to be an error page or message');
       return false;
    }

    return isValid;
  }

  @override
  void dispose() {
    _statusController.close();
    _connectionController.close();
    _protocolController.close();
    _errorController.close();
    super.dispose();
  }
}
