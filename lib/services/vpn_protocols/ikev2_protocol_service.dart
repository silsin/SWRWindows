import 'dart:async';
import 'base_vpn_service.dart';
import '../ikev2_service.dart';
import '../secure_credentials_service.dart';
import '../vpn_manager.dart' show VpnConnection, VpnProtocol;

/// IKEv2 Protocol Service for VPN Protocol Manager
/// Bridges the protocol manager with the enhanced IKEv2 service
class IKEv2ProtocolService extends BaseVPNServiceImpl {
  final IKEv2Service _ikev2Service = IKEv2Service();

  StreamSubscription? _stateSubscription;
  StreamSubscription? _errorSubscription;
  StreamSubscription? _statisticsSubscription;

  @override
  Future<void> performInitialize() async {
    try {
      await _ikev2Service.initialize();

      // Listen to IKEv2 service streams and forward to base class
      _stateSubscription = _ikev2Service.stateStream.listen((state) {
        // Status updates handled by getStatus() method
      });

      _errorSubscription = _ikev2Service.errorStream.listen((error) {
        // Handle error - base class doesn't have updateError method
      });

      _statisticsSubscription = _ikev2Service.statisticsStream.listen((stats) {
        // Statistics updates handled by getStatus() method
      });
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> connect({Map<String, dynamic>? config}) async {
    try {
      if (config == null) {
        throw Exception('IKEv2 configuration is required');
      }

      // Convert config to VpnConnection format expected by IKEv2Service
      final connection = await _createVpnConnectionFromConfig(config);

      // Determine authentication method and connect accordingly
      final authType = config['authType']?.toString().toLowerCase() ?? 'eap';
    
      bool success = false;
      if (authType == 'psk') {
        success = await _ikev2Service.connectWithPSK(connection);
      } else if (authType == 'certificate') {
        success = await _ikev2Service.connectWithCertificate(connection);
      } else {
        success = await _ikev2Service.connect(connection);
      }

      if (!success) {
        throw Exception('IKEv2 connection failed');
      }
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    try {
      await _ikev2Service.disconnect();
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<dynamic> getStatus() async {
    try {
      final stats = await _ikev2Service.getStatistics();

      return {
        'isConnected': _ikev2Service.isConnected,
        'isConnecting': _ikev2Service.isConnecting,
        'isDisconnecting': _ikev2Service.isDisconnecting,
        'currentState': _ikev2Service.currentState.name,
        'bytesReceived': stats.bytesReceived,
        'bytesSent': stats.bytesSent,
        'packetsReceived': stats.packetsReceived,
        'packetsSent': stats.packetsSent,
        'connectionTime': stats.connectionTime?.millisecondsSinceEpoch,
        'serverAddress': stats.serverAddress,
        'localAddress': stats.localAddress,
        'encryption': stats.encryption,
        'integrity': stats.integrity,
        'authType': stats.authType,
        'connectionDuration': _ikev2Service.connectionDuration?.inSeconds,
      };
    } catch (e) {
      return {
        'isConnected': false,
        'isConnecting': false,
        'isDisconnecting': false,
        'currentState': 'error',
        'error': e.toString(),
      };
    }
  }

  /// Check if IKEv2 is supported on this device
  Future<bool> isSupported() async {
    return await _ikev2Service.isSupported();
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _errorSubscription?.cancel();
    _statisticsSubscription?.cancel();
    _ikev2Service.dispose();
    super.dispose();
  }

  /// Convert IKEv2State to status map for base class
  Map<String, dynamic> _convertIKEv2StateToStatus(IKEv2State state) {
    return {
      'status': state.name,
      'isConnected': state == IKEv2State.connected,
      'isConnecting': state == IKEv2State.connecting,
      'isDisconnecting': state == IKEv2State.disconnecting,
      'displayName': state.displayName,
      'isActive': state.isActive,
    };
  }

  /// Create VpnConnection from config map
  Future<VpnConnection> _createVpnConnectionFromConfig(
    Map<String, dynamic> config,
  ) async {
    // Get stored credentials if not provided in config
    String username = config['username']?.toString() ?? '';
    String password = config['password']?.toString() ?? '';

    if (username.isEmpty || password.isEmpty) {
      try {
        final credentialsService = SecureCredentialsService();
        final credentials = await credentialsService.getCredentials();

        username = username.isEmpty
            ? (credentials['username'] ?? '')
            : username;
        password = password.isEmpty
            ? (credentials['password'] ?? '')
            : password;
      } catch (e) {
        // Use empty strings if credentials can't be retrieved
      }
    }

    return VpnConnection(
      id:
          config['id']?.toString() ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: config['name']?.toString() ?? 'IKEv2 Connection',
      server: config['server']?.toString() ?? '',
      port: int.tryParse(config['port']?.toString() ?? '500') ?? 500,
      username: username,
      password: password,
      protocol: VpnProtocol.ikev2,
      createdAt: DateTime.now(),
      config: config,
    );
  }

  @override
  Stream<dynamic> get statusStream => _ikev2Service.stateStream.map(
    (state) => _convertIKEv2StateToStatus(state),
  );
}
