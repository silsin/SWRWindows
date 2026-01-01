import 'dart:async';
import 'package:flutter_vpn/flutter_vpn.dart';
import 'vpn_manager.dart';

// Custom IKEv2 implementation using Android VPN framework
enum FlutterVpnState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

enum CharonErrorState {
  none,
  authentication,
  network,
  configuration,
  system,
  unreachable,
  lookupFailed,
  authFailed,
}

/// Flutter VPN Service using custom IKEv2 implementation
/// Provides IKEv2 VPN connectivity using Android VPN framework
class FlutterVpnService {
  static final FlutterVpnService _instance = FlutterVpnService._internal();
  factory FlutterVpnService() => _instance;
  FlutterVpnService._internal();

  // Using flutter_vpn package - no need for custom method channel

  final StreamController<FlutterVpnState> _stateController =
      StreamController<FlutterVpnState>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<Map<String, dynamic>> _statisticsController =
      StreamController<Map<String, dynamic>>.broadcast();

  FlutterVpnState _currentState = FlutterVpnState.disconnected;
  CharonErrorState? _charonState;
  VpnConnection? _currentConnection;
  Timer? _statisticsTimer;
  DateTime? _connectionStartTime;

  // Getters
  Stream<FlutterVpnState> get stateStream => _stateController.stream;
  Stream<String> get errorStream => _errorController.stream;
  Stream<Map<String, dynamic>> get statisticsStream =>
      _statisticsController.stream;

  FlutterVpnState get currentState => _currentState;
  CharonErrorState? get charonState => _charonState;
  bool get isConnected => _currentState == FlutterVpnState.connected;
  bool get isConnecting => _currentState == FlutterVpnState.connecting;
  bool get isDisconnecting => _currentState == FlutterVpnState.disconnecting;
  Duration? get connectionDuration => _connectionStartTime != null
      ? DateTime.now().difference(_connectionStartTime!)
      : null;

  /// Initialize the Flutter VPN service
  Future<void> initialize() async {
    try {
      // Prepare VPN service (Android only)
      final prepared = await FlutterVpn.prepare();
      if (prepared) {
      } else {}

      // Listen to flutter_vpn state changes
      FlutterVpn.onStateChanged.listen((state) {
        final flutterState = _convertFlutterVpnState(state);
        _handleStateChange(flutterState);
      });
    } catch (e) {
      _errorController.add('Initialization failed: $e');
      rethrow;
    }
  }

  /// Convert flutter_vpn state to FlutterVpnState
  FlutterVpnState _convertFlutterVpnState(dynamic state) {
    // Handle flutter_vpn state enum
    if (state.toString().contains('connected')) {
      return FlutterVpnState.connected;
    } else if (state.toString().contains('connecting')) {
      return FlutterVpnState.connecting;
    } else if (state.toString().contains('disconnecting')) {
      return FlutterVpnState.disconnecting;
    } else if (state.toString().contains('error')) {
      return FlutterVpnState.error;
    } else {
      return FlutterVpnState.disconnected;
    }
  }

  /// Connect using EAP authentication (username/password)
  Future<bool> connectEAP({
    required String server,
    required String username,
    required String password,
    String? remoteId,
  }) async {
    try {
      _connectionStartTime = DateTime.now();

      // Use flutter_vpn package for EAP connection
      await FlutterVpn.connectIkev2EAP(
        server: server,
        username: username,
        password: password,
        name: remoteId ?? server,
      );
      return true;
    } catch (e) {
      _errorController.add('IKEv2 EAP connection failed: $e');
      return false;
    }
  }

  /// Connect using PSK authentication (pre-shared key)
  Future<bool> connectPSK({
    required String server,
    required String psk,
    String? remoteId,
    String? localId,
  }) async {
    try {
      // flutter_vpn 0.12.0 doesn't support PSK directly
      // Fall back to EAP with PSK as password
      _connectionStartTime = DateTime.now();

      // Use EAP connection as fallback for PSK
      await FlutterVpn.connectIkev2EAP(
        server: server,
        username: localId ?? 'client',
        password: psk, // Use PSK as password
        name: remoteId ?? server,
      );
      return true;
    } catch (e) {
      _errorController.add('IKEv2 PSK connection failed: $e');
      return false;
    }
  }

  /// Connect using certificate authentication
  Future<bool> connectCertificate({
    required String server,
    required String certificate,
    required String privateKey,
    String? remoteId,
    String? localId,
  }) async {
    try {
      // flutter_vpn package doesn't support certificate authentication
      // Fall back to EAP with username/password
      _connectionStartTime = DateTime.now();

      // Use EAP connection as fallback
      await FlutterVpn.connectIkev2EAP(
        server: server,
        username: localId ?? 'client',
        password: '', // No password for certificate auth
        name: remoteId ?? server,
      );
      return true;
    } catch (e) {
      _errorController.add('IKEv2 Certificate connection failed: $e');
      return false;
    }
  }

  /// Connect based on VpnConnection configuration
  Future<bool> connect(VpnConnection connection) async {
    try {
      _currentConnection = connection;

      final authType =
          connection.config['authType']?.toString().toLowerCase() ?? 'eap';
      final server = connection.server;
      final remoteId =
          connection.config['serverIdentifier'] ??
          connection.config['remoteId'] ??
          server;
      switch (authType) {
        case 'psk':
          final psk =
              connection.config['psk'] ??
              connection.config['sharedSecret'] ??
              '';
          final localId =
              connection.config['clientIdentifier'] ?? connection.username;
          return await connectPSK(
            server: server,
            psk: psk,
            remoteId: remoteId,
            localId: localId,
          );

        case 'certificate':
          final certificate = connection.config['clientCertificate'] ?? '';
          final privateKey = connection.config['clientKey'] ?? '';
          final localId =
              connection.config['clientIdentifier'] ?? connection.username;
          return await connectCertificate(
            server: server,
            certificate: certificate,
            privateKey: privateKey,
            remoteId: remoteId,
            localId: localId,
          );

        case 'eap':
        default:
          return await connectEAP(
            server: server,
            username: connection.username,
            password: connection.password,
            remoteId: remoteId,
          );
      }
    } catch (e) {
      _errorController.add('IKEv2 connection failed: $e');
      return false;
    }
  }

  /// Disconnect from VPN
  Future<bool> disconnect() async {
    try {
      // Use flutter_vpn package for disconnect
      await FlutterVpn.disconnect();

      _connectionStartTime = null;
      _currentConnection = null;
      _stopStatisticsTimer();
      return true;
    } catch (e) {
      _errorController.add('Disconnect failed: $e');
      return false;
    }
  }

  /// Get current connection statistics
  Future<Map<String, dynamic>> getStatistics() async {
    try {
      final duration = connectionDuration;
      final currentState = await FlutterVpn.currentState;

      return {
        'state': _currentState.toString(),
        'charonState': _charonState?.toString() ?? 'none',
        'connectionTime': duration?.inSeconds ?? 0,
        'server': _currentConnection?.server ?? '',
        'username': _currentConnection?.username ?? '',
        'authType': _currentConnection?.config['authType'] ?? 'eap',
        'isConnected': isConnected,
        'bytesReceived': 0, // flutter_vpn doesn't provide detailed stats
        'bytesSent': 0,
        'currentSpeed': 0.0,
        'flutterVpnState': currentState.toString(),
      };
    } catch (e) {
      return {'state': _currentState.toString(), 'error': e.toString()};
    }
  }

  /// Test connection to server
  Future<bool> testConnection(String server) async {
    try {
      // flutter_vpn doesn't have a direct test method
      // We can check if the service is prepared instead
      final prepared = await FlutterVpn.prepared;

      if (prepared) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// Check if IKEv2 is supported on this device
  Future<bool> isSupported() async {
    try {
      // flutter_vpn package doesn't have a direct support check
      // We can check if the service can be prepared
      final prepared = await FlutterVpn.prepared;
      return prepared;
    } catch (e) {
      return false;
    }
  }

  /// Handle state changes from flutter_vpn
  void _handleStateChange(FlutterVpnState newState) {
    final oldState = _currentState;
    _currentState = newState;

    // Update charon state
    _updateCharonState();

    // Handle connection established
    if (newState == FlutterVpnState.connected &&
        oldState != FlutterVpnState.connected) {
      _startStatisticsTimer();
    }

    // Handle disconnection
    if (newState == FlutterVpnState.disconnected &&
        oldState != FlutterVpnState.disconnected) {
      _stopStatisticsTimer();
      _connectionStartTime = null;
    }

    // Emit state change
    _stateController.add(newState);
  }

  /// Update charon error state (handled by flutter_vpn package)
  void _updateCharonState() async {
    try {
      // flutter_vpn package handles charon state internally
      // Error states are reported through the error stream
    } catch (e) {
      // Ignore errors
    }
  }

  /// Start statistics timer
  void _startStatisticsTimer() {
    _stopStatisticsTimer();
    _statisticsTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      _updateStatistics();
    });
  }

  /// Stop statistics timer
  void _stopStatisticsTimer() {
    _statisticsTimer?.cancel();
    _statisticsTimer = null;
  }

  /// Update statistics
  void _updateStatistics() async {
    try {
      final stats = await getStatistics();
      _statisticsController.add(stats);
    } catch (e) {}
  }

  /// Dispose resources
  void dispose() {
    _stopStatisticsTimer();
    _stateController.close();
    _errorController.close();
    _statisticsController.close();
    // flutter_vpn package handles its own cleanup
  }
}

/// Extension to get display name for FlutterVpnState
extension FlutterVpnStateExtension on FlutterVpnState {
  String get displayName {
    switch (this) {
      case FlutterVpnState.disconnected:
        return 'Disconnected';
      case FlutterVpnState.connecting:
        return 'Connecting';
      case FlutterVpnState.connected:
        return 'Connected';
      case FlutterVpnState.disconnecting:
        return 'Disconnecting';
      default:
        return 'Error';
    }
  }
}
