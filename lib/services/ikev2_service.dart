import 'dart:async';
import 'vpn_manager.dart';
import 'flutter_vpn_service.dart';

enum IKEv2State { disconnected, connecting, connected, disconnecting, error }

/// IKEv2 Statistics model
class IKEv2Statistics {
  final String state;
  final Duration? duration;
  final int bytesReceived;
  final int bytesSent;
  final String serverAddress;
  final String localAddress;
  final String authType;
  final String? charonState;
  final String? error;
  final int packetsReceived;
  final int packetsSent;
  final DateTime? connectionTime;
  final String? encryption;
  final String? integrity;

  const IKEv2Statistics({
    required this.state,
    this.duration,
    required this.bytesReceived,
    required this.bytesSent,
    required this.serverAddress,
    required this.localAddress,
    required this.authType,
    this.charonState,
    this.error,
    this.packetsReceived = 0,
    this.packetsSent = 0,
    this.connectionTime,
    this.encryption,
    this.integrity,
  });

  int get totalBytes => bytesReceived + bytesSent;
  int get totalPackets => packetsReceived + packetsSent;

  String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

/// Advanced IKEv2 VPN Service using flutter_vpn package
/// Provides comprehensive IKEv2 VPN functionality with strongSwan implementation
class IKEv2Service {
  static final IKEv2Service _instance = IKEv2Service._internal();
  factory IKEv2Service() => _instance;
  IKEv2Service._internal();

  final FlutterVpnService _flutterVpnService = FlutterVpnService();
  final StreamController<IKEv2State> _stateController =
      StreamController<IKEv2State>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<IKEv2Statistics> _statisticsController =
      StreamController<IKEv2Statistics>.broadcast();

  IKEv2State _currentState = IKEv2State.disconnected;
  VpnConnection? _currentConnection;
  Timer? _statisticsTimer;
  DateTime? _connectionStartTime;

  StreamSubscription? _flutterVpnStateSubscription;
  StreamSubscription? _flutterVpnErrorSubscription;
  StreamSubscription? _flutterVpnStatsSubscription;

  // Public streams
  Stream<IKEv2State> get stateStream => _stateController.stream;
  Stream<String> get errorStream => _errorController.stream;
  Stream<IKEv2Statistics> get statisticsStream => _statisticsController.stream;

  // Public getters
  IKEv2State get currentState => _currentState;
  bool get isConnected => _currentState == IKEv2State.connected;
  bool get isConnecting => _currentState == IKEv2State.connecting;
  bool get isDisconnecting => _currentState == IKEv2State.disconnecting;
  Duration? get connectionDuration => _connectionStartTime != null
      ? DateTime.now().difference(_connectionStartTime!)
      : null;

  /// Initialize the IKEv2 service
  Future<void> initialize() async {
    try {
      // Initialize flutter_vpn service
      await _flutterVpnService.initialize();

      // Listen to flutter_vpn state changes
      _flutterVpnStateSubscription = _flutterVpnService.stateStream.listen((
        flutterState,
      ) {
        final ikev2State = _convertFlutterVpnState(flutterState);
        _updateState(ikev2State);
      });

      // Listen to flutter_vpn errors
      _flutterVpnErrorSubscription = _flutterVpnService.errorStream.listen((
        error,
      ) {
        _errorController.add(error);
      });

      // Listen to flutter_vpn statistics
      _flutterVpnStatsSubscription = _flutterVpnService.statisticsStream.listen(
        (stats) {
          final ikev2Stats = _convertFlutterVpnStatistics(stats);
          _statisticsController.add(ikev2Stats);
        },
      );
    } catch (e) {
      _errorController.add('Initialization failed: $e');
      rethrow;
    }
  }

  /// Connect to IKEv2 VPN using EAP authentication
  Future<bool> connect(VpnConnection connection) async {
    try {
      _currentConnection = connection;
      _connectionStartTime = DateTime.now();
      _updateState(IKEv2State.connecting);

      final success = await _flutterVpnService.connect(connection);

      if (success) {
        return true;
      } else {
        throw Exception('IKEv2 connection failed');
      }
    } catch (e) {
      _errorController.add('IKEv2 connection failed: $e');
      _updateState(IKEv2State.error);
      return false;
    }
  }

  /// Connect using PSK authentication
  Future<bool> connectWithPSK(VpnConnection connection) async {
    try {
      _currentConnection = connection;
      _connectionStartTime = DateTime.now();
      _updateState(IKEv2State.connecting);

      final psk =
          connection.config['psk'] ?? connection.config['sharedSecret'] ?? '';
      final remoteId =
          connection.config['serverIdentifier'] ??
          connection.config['remoteId'] ??
          connection.server;
      final localId =
          connection.config['clientIdentifier'] ?? connection.username;

      final success = await _flutterVpnService.connectPSK(
        server: connection.server,
        psk: psk,
        remoteId: remoteId,
        localId: localId,
      );

      if (success) {
        return true;
      } else {
        throw Exception('IKEv2 PSK connection failed');
      }
    } catch (e) {
      _errorController.add('IKEv2 PSK connection failed: $e');
      _updateState(IKEv2State.error);
      return false;
    }
  }

  /// Connect using certificate authentication
  Future<bool> connectWithCertificate(VpnConnection connection) async {
    try {
      _currentConnection = connection;
      _connectionStartTime = DateTime.now();
      _updateState(IKEv2State.connecting);

      final certificate = connection.config['clientCertificate'] ?? '';
      final privateKey = connection.config['clientKey'] ?? '';
      final remoteId =
          connection.config['serverIdentifier'] ??
          connection.config['remoteId'] ??
          connection.server;
      final localId =
          connection.config['clientIdentifier'] ?? connection.username;

      final success = await _flutterVpnService.connectCertificate(
        server: connection.server,
        certificate: certificate,
        privateKey: privateKey,
        remoteId: remoteId,
        localId: localId,
      );

      if (success) {
        return true;
      } else {
        throw Exception('IKEv2 Certificate connection failed');
      }
    } catch (e) {
      _errorController.add('IKEv2 Certificate connection failed: $e');
      _updateState(IKEv2State.error);
      return false;
    }
  }

  /// Disconnect from IKEv2 VPN
  Future<bool> disconnect() async {
    try {
      _updateState(IKEv2State.disconnecting);

      final success = await _flutterVpnService.disconnect();

      if (success) {
        _connectionStartTime = null;
        _currentConnection = null;
        _updateState(IKEv2State.disconnected);
        return true;
      } else {
        throw Exception('Disconnect failed');
      }
    } catch (e) {
      _errorController.add('Disconnect failed: $e');
      return false;
    }
  }

  /// Get connection statistics
  Future<IKEv2Statistics> getStatistics() async {
    try {
      final stats = await _flutterVpnService.getStatistics();
      return _convertFlutterVpnStatistics(stats);
    } catch (e) {
      return IKEv2Statistics(
        state: _currentState.name,
        duration: connectionDuration,
        bytesReceived: 0,
        bytesSent: 0,
        serverAddress: _currentConnection?.server ?? '',
        localAddress: '',
        authType: _currentConnection?.config['authType'] ?? 'eap',
        error: e.toString(),
      );
    }
  }

  /// Test connection to server
  Future<bool> testConnection(String server) async {
    try {
      return await _flutterVpnService.testConnection(server);
    } catch (e) {
      return false;
    }
  }

  /// Check if IKEv2 is supported
  Future<bool> isSupported() async {
    try {
      return await _flutterVpnService.isSupported();
    } catch (e) {
      return false;
    }
  }

  /// Convert FlutterVpnState to IKEv2State
  IKEv2State _convertFlutterVpnState(FlutterVpnState flutterState) {
    switch (flutterState) {
      case FlutterVpnState.disconnected:
        return IKEv2State.disconnected;
      case FlutterVpnState.connecting:
        return IKEv2State.connecting;
      case FlutterVpnState.connected:
        return IKEv2State.connected;
      case FlutterVpnState.disconnecting:
        return IKEv2State.disconnecting;
      default:
        return IKEv2State.error;
    }
  }

  /// Convert flutter_vpn statistics to IKEv2Statistics
  IKEv2Statistics _convertFlutterVpnStatistics(Map<String, dynamic> stats) {
    return IKEv2Statistics(
      state: stats['state']?.toString() ?? _currentState.name,
      duration: connectionDuration,
      bytesReceived: stats['bytesReceived']?.toInt() ?? 0,
      bytesSent: stats['bytesSent']?.toInt() ?? 0,
      serverAddress:
          stats['server']?.toString() ?? _currentConnection?.server ?? '',
      localAddress: '', // flutter_vpn doesn't provide local IP
      authType:
          stats['authType']?.toString() ??
          _currentConnection?.config['authType'] ??
          'eap',
      charonState: stats['charonState']?.toString(),
      packetsReceived: 0, // flutter_vpn doesn't provide packet stats
      packetsSent: 0,
      connectionTime: _connectionStartTime,
      encryption: _currentConnection?.config['encryption']?.toString(),
      integrity: _currentConnection?.config['integrity']?.toString(),
    );
  }

  /// Update internal state and notify listeners
  void _updateState(IKEv2State newState) {
    if (_currentState != newState) {
      _currentState = newState;
      _stateController.add(newState);

      // Handle state-specific actions
      if (newState == IKEv2State.connected) {
        _startStatisticsTimer();
      } else if (newState == IKEv2State.disconnected) {
        _stopStatisticsTimer();
      }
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
    _flutterVpnStateSubscription?.cancel();
    _flutterVpnErrorSubscription?.cancel();
    _flutterVpnStatsSubscription?.cancel();
    _stopStatisticsTimer();
    _stateController.close();
    _errorController.close();
    _statisticsController.close();
    _flutterVpnService.dispose();
  }
}

/// Extension for IKEv2State display names
extension IKEv2StateExtension on IKEv2State {
  String get displayName {
    switch (this) {
      case IKEv2State.disconnected:
        return 'Disconnected';
      case IKEv2State.connecting:
        return 'Connecting';
      case IKEv2State.connected:
        return 'Connected';
      case IKEv2State.disconnecting:
        return 'Disconnecting';
      case IKEv2State.error:
        return 'Error';
    }
  }

  bool get isActive {
    switch (this) {
      case IKEv2State.connected:
      case IKEv2State.connecting:
      case IKEv2State.disconnecting:
        return true;
      case IKEv2State.disconnected:
      case IKEv2State.error:
        return false;
    }
  }
}
