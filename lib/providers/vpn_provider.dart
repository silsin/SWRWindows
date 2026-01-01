import 'dart:async';
import 'package:flutter/material.dart';
import '../services/vpn_manager.dart';
import '../services/vpn_protocols/vpn_protocol_manager.dart';
import '../services/vpn_state_listener.dart';
import '../services/secure_credentials_service.dart';
import '../core/models/server/server.dart';
import '../core/models/server/protocol.dart';
import '../providers/auth_provider.dart';

class VPNProvider extends ChangeNotifier {
  // VPN State Listener Service
  final VPNStateListener _stateListener = VPNStateListener();

  // Auth Provider
  AuthProvider? _authProvider;

  // Secure Credentials Service
  final SecureCredentialsService _credentialsService =
      SecureCredentialsService();

  // Initialization flag
  bool _isInitializing = false;

  // Previous status for tracking changes
  VpnStatus? _previousStatus;

  // Periodic status check timer
  Timer? _statusCheckTimer;

  // VPN Status (delegated to state listener)
  VpnStatus get _status => _stateListener.currentStatus;
  VpnConnection? get _currentConnection => _stateListener.currentConnection;
  String? get _errorMessage => _stateListener.errorMessage;
  bool get _isInitialized => _stateListener.isInitialized;

  // Constructor - auto-initialize
  VPNProvider() {
    // Auto-initialize in background to restore state
    Future.delayed(Duration.zero, () async {
      await initialize();
    });
  }

  // Getters
  VpnStatus get status => _status;
  VpnConnection? get currentConnection => _currentConnection;
  String? get errorMessage => _errorMessage;
  bool get isInitialized => _isInitialized;
  bool get isConnected => _status == VpnStatus.connected;
  bool get isConnecting => _status == VpnStatus.connecting;
  bool get isDisconnecting => _status == VpnStatus.disconnecting;

  // Protocol Manager Getters (delegated to state listener)
  VPNProtocolManager get protocolManager => _stateListener.protocolManager;
  VPNProtocol? get currentProtocol => _stateListener.currentProtocol;
  bool get isProtocolConnected => _stateListener.isConnected;

  // Stream getters (delegated to state listener)
  Stream<VpnStatus> get statusStream => _stateListener.statusStream;
  Stream<VpnConnection?> get connectionStream =>
      _stateListener.connectionStream;
  Stream<VPNProtocol?> get protocolStream => _stateListener.protocolStream;
  Stream<String?> get errorStream => _stateListener.errorStream;

  // Initialize VPN Provider
  Future<void> initialize() async {

    if (_isInitializing || _isInitialized) {
      return;
    }

    _isInitializing = true;
    try {
      await _stateListener.initialize();

      // Listen to state changes and notify listeners
      _stateListener.addListener(() {
        _handleVpnStatusChange();
        notifyListeners();
      });
    } catch (e) {
      debugPrint('❌ Error initializing VPN Provider: $e');
      rethrow;
    } finally {
      _isInitializing = false;
    }
  }

  // Auto-initialize when first accessed
  Future<void> _ensureInitialized() async {
    if (!_isInitialized && !_isInitializing) {
      await initialize();
    }
  }

  // Set Auth Provider
  void setAuthProvider(AuthProvider authProvider) {
    _authProvider = authProvider;
  }

  // Connect using server data
  Future<void> connectWithServerData(Map<String, dynamic> serverData) async {
    try {
      await _ensureInitialized(); // Auto-initialize if needed
      await _stateListener.connectWithServerData(serverData);
    } catch (e) {
      debugPrint('Error connecting to VPN: $e');
      rethrow;
    }
  }

  // Connect using server data with automatic credential injection
  Future<void> connectWithServerDataAndCredentials(
    Map<String, dynamic> serverData,
  ) async {
    try {
      await _ensureInitialized(); // Auto-initialize if needed

      // Check if we have stored credentials
      if (await hasCredentials()) {
        final credentials = await getCredentials();
        final username = credentials['username'];
        final password = credentials['password'];

        if (username != null && password != null) {
          // Inject credentials into server data
          serverData['username'] = username;
          serverData['password'] = password;
        }
      }

      await _stateListener.connectWithServerData(serverData);
    } catch (e) {
      debugPrint('Error connecting to VPN: $e');
      rethrow;
    }
  }

  // Connect using server data with user's selected protocol
  Future<void> connectWithServerDataAndProtocol(
    Map<String, dynamic> serverData,
    String selectedProtocol,
  ) async {
    try {
      await _ensureInitialized(); // Auto-initialize if needed

      // Create config with user's selected protocol
      final config = Map<String, dynamic>.from(serverData);
      config['protocol'] = selectedProtocol.toLowerCase();

      // Debug: Log the initial server data
      print(
        '🔍 connectWithServerDataAndProtocol called with serverData: $serverData',
      );
      print('🔍 Selected protocol: $selectedProtocol');

      // Always inject stored login credentials into config
      final hasCreds = await hasCredentials();
      print('🔍 connectWithServerDataAndProtocol - hasCredentials: $hasCreds');

      if (hasCreds) {
        final credentials = await getCredentials();
        final username = credentials['username'];
        final password = credentials['password'];

        print(
          '🔍 connectWithServerDataAndProtocol - Retrieved credentials: username=${username?.isNotEmpty == true ? "***" : "empty"}, password=${password?.isNotEmpty == true ? "***" : "empty"}',
        );

        if (username != null &&
            password != null &&
            username.isNotEmpty &&
            password.isNotEmpty) {
          config['username'] = username;
          config['password'] = password;
          print(
            '🔍 connectWithServerDataAndProtocol - Credentials injected into config',
          );
        } else {
          print(
            '🔍 connectWithServerDataAndProtocol - Credentials are null or empty, not injecting',
          );
        }
      } else {
        print(
          '🔍 connectWithServerDataAndProtocol - No credentials found in storage',
        );
      }

      await _stateListener.connect(config);
    } catch (e) {
      debugPrint('❌ Error connecting to VPN with server data and protocol: $e');
      rethrow;
    }
  }

  Future<void> connectWithServer(
    Server server,
    Protocol protocol,
  ) async {
    // Convert Server and Protocol to the format expected by connectWithServerDataAndProtocol
    print('VPN Provider: Connecting to server ${server.hostname} (ID: ${server.id}) with protocol: ${protocol.toString()}');
    final serverData = server.toJson();
    final protocolString = protocol.toString();

    await connectWithServerDataAndProtocol(serverData, protocolString);
  }
  Future<void> connect(Map<String, dynamic> config) async {
    try {
      await _ensureInitialized(); // Auto-initialize if needed

      // Debug: Log the initial config
      print('🔍 VPNProvider.connect called with config: $config');

      // Always inject stored login credentials into config
      final hasCreds = await hasCredentials();
      print('🔍 VPNProvider - hasCredentials: $hasCreds');

      if (hasCreds) {
        final credentials = await getCredentials();
        final username = credentials['username'];
        final password = credentials['password'];

        print(
          '🔍 VPNProvider - Retrieved credentials: username=${username?.isNotEmpty == true ? "***" : "empty"}, password=${password?.isNotEmpty == true ? "***" : "empty"}',
        );

        if (username != null &&
            password != null &&
            username.isNotEmpty &&
            password.isNotEmpty) {
          config['username'] = username;
          config['password'] = password;
          print('🔍 VPNProvider - Credentials injected into config');
        } else {
          print(
            '🔍 VPNProvider - Credentials are null or empty, not injecting',
          );
        }
      } else {
        print('🔍 VPNProvider - No credentials found in storage');
      }

      print('🔍 VPNProvider - Final config before connecting: $config');
      await _stateListener.connect(config);
    } catch (e) {
      debugPrint('❌ Error connecting to VPN: $e');
      rethrow;
    }
  }

  // Disconnect from VPN
  Future<void> disconnect() async {
    try {
      await _stateListener.disconnect();
    } catch (e) {
      debugPrint('Error disconnecting from VPN: $e');
      rethrow;
    }
  }

  // Get status color for UI (delegated to state listener)
  Color getStatusColor() => _stateListener.getStatusColor();

  // Get status text for UI (delegated to state listener)
  String getStatusText() => _stateListener.getStatusText();

  // Debug method to manually test credential storage and retrieval
  Future<void> debugCredentials() async {
    try {
 
      // Test storing credentials
      await _credentialsService.storeCredentials('testuser', 'testpass123');
 
      // Test retrieving credentials
      final hasCreds = await hasCredentials();
 
      final credentials = await getCredentials();
 
      // Test individual methods
      final username = await _credentialsService.getUsername();
      final password = await _credentialsService.getPassword();
   
    } catch (e) {
      print('🔍 DEBUG: Error testing credentials: $e');
    }
  }

  // Get protocol name for UI (delegated to state listener)
  String getProtocolName() => _stateListener.getProtocolName();

  // Clear error message (delegated to state listener)
  void clearError() => _stateListener.clearError();

  // Force reset VPN state (for debugging stuck states)
  void forceResetState() {
    _previousStatus = null;
    _stateListener.forceResetState();
    notifyListeners();
  }

  // Credentials management
  Future<Map<String, String?>> getCredentials() async {
    return await _credentialsService.getCredentials();
  }

  Future<String?> getUsername() async {
    return await _credentialsService.getUsername();
  }

  Future<String?> getPassword() async {
    return await _credentialsService.getPassword();
  }

  Future<bool> hasCredentials() async {
    return await _credentialsService.hasCredentials();
  }

  Future<bool> areCredentialsValid() async {
    return await _credentialsService.areCredentialsValid();
  }

  // Update credentials
  Future<void> updateCredentials(String username, String password) async {
    await _credentialsService.updateCredentials(username, password);
  }

  // Credentials service getter
  SecureCredentialsService get credentialsService => _credentialsService;

  /// Start periodic status check to ensure UI synchronization
  void _startStatusCheck() {
    _statusCheckTimer?.cancel();
    _statusCheckTimer = Timer.periodic(Duration(seconds: 2), (timer) {
      if (isConnected || _status == VpnStatus.connecting) {
        _stateListener.checkAndUpdateStatus();
      }
    });
  }

  /// Stop periodic status check
  void _stopStatusCheck() {
    _statusCheckTimer?.cancel();
    _statusCheckTimer = null;
  }

  /// Handle VPN status changes and notify AuthProvider
  void _handleVpnStatusChange() {
    final currentStatus = _status;

    // Check if status changed
    if (_previousStatus != currentStatus) {
      // Notify AuthProvider of connection changes
      if (_authProvider != null) {
        // Extract server and protocol info from current connection
        String? serverName;
        String? protocol;
        if (_currentConnection != null) {
          serverName = _currentConnection!.name;
          protocol = _currentConnection!.protocol
              .toString()
              .split('.')
              .last
              .toUpperCase();
        }

        if (currentStatus == VpnStatus.connecting &&
            _previousStatus != VpnStatus.connecting) {
          // VPN connection attempt started

          _startStatusCheck(); // Start periodic status check
          _authProvider!.onVpnConnectionAttempt(
            serverName: serverName,
            protocol: protocol,
          );
        } else if (currentStatus == VpnStatus.connected &&
            _previousStatus != VpnStatus.connected) {
          // VPN just connected successfully

          _startStatusCheck(); // Continue periodic status check
          _authProvider!.onVpnConnected(
            serverName: serverName,
            protocol: protocol,
          );
        } else if (currentStatus == VpnStatus.disconnecting &&
            _previousStatus == VpnStatus.connected) {
          // VPN is being manually disconnected

          _stopStatusCheck(); // Stop periodic status check immediately
        } else if (currentStatus == VpnStatus.error &&
            _previousStatus == VpnStatus.connecting) {
          // VPN connection failed

          _stopStatusCheck(); // Stop periodic status check
          _authProvider!.onVpnConnectionFailed(
            serverName: serverName,
            protocol: protocol,
            error: _errorMessage,
          );
        } else if (currentStatus != VpnStatus.connected &&
            _previousStatus == VpnStatus.connected) {
          // VPN just disconnected

          _stopStatusCheck(); // Stop periodic status check
          _authProvider!.onVpnDisconnected();
        }
      }

      _previousStatus = currentStatus;
    }
  }

  @override
  void dispose() {
    // Stop periodic status check
    _stopStatusCheck();

    // Dispose VPN state listener to prevent memory leaks
    try {
      _stateListener.dispose();
    } catch (e) {
      debugPrint('Error disposing VPN state listener: $e');
    }

    super.dispose();
  }
}
