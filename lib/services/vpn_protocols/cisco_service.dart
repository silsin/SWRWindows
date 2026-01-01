import 'dart:async';
import 'package:flutter/services.dart';
import 'base_vpn_service.dart';

/// Cisco AnyConnect VPN Service Implementation
/// Provides Cisco VPN connectivity using OpenConnect protocol
class CiscoService extends BaseVPNService {
  static final CiscoService _instance = CiscoService._internal();
  factory CiscoService() => _instance;
  CiscoService._internal();

  // Connection state
  bool _isConnected = false;
  bool _isConnecting = false;
  bool _isInitialized = false;
  String? _lastError;
  Map<String, dynamic>? _currentConfig;

  // Stream controllers for status updates
  final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Method channel for native Cisco VPN communication
  static const MethodChannel _ciscoChannel = MethodChannel('com.megavpn.vpn');

  @override
  Stream<Map<String, dynamic>> get statusStream => _statusController.stream;

  @override
  bool get isInitialized => _isInitialized;

  @override
  Future<void> initialize() async {
    try {
      // Initialize Cisco VPN native API
      final result = await _ciscoChannel.invokeMethod('initializeCiscoVPN');

      if (result['success'] == true) {
        _isInitialized = true;
        final message = result['message'] ?? 'Cisco VPN initialized';
        final isFallback = result['fallback'] == true;
        final isPartial = result['partial'] == true;

        _updateStatus({
          'status': 'initialized',
          'protocol': 'cisco',
          'message': message,
          'fallback': isFallback,
          'partial': isPartial,
        });

        if (isFallback) {
          print('⚠️ Cisco VPN initialized with fallback implementation');
        } else if (isPartial) {
          print('⚠️ Cisco VPN initialized with partial native support');
        } else {
          print('✅ Cisco VPN initialized with full native support');
        }
      } else {
        throw Exception('Failed to initialize Cisco VPN: ${result['error']}');
      }
    } catch (e) {
      _lastError = e.toString();
      _updateStatus({
        'status': 'error',
        'protocol': 'cisco',
        'error': e.toString(),
      });
      rethrow;
    }
  }

  @override
  Future<void> connect({Map<String, dynamic>? config}) async {
    if (config == null) {
      throw Exception('Configuration is required for Cisco VPN');
    }

    try {
      _isConnecting = true;
      _currentConfig = config;
      _lastError = null;

      _updateStatus({
        'status': 'connecting',
        'protocol': 'cisco',
        'server': config['server'],
        'group': config['group'],
      });

      // Connect using native Cisco VPN implementation
      await _performCiscoConnection(config);

      _isConnected = true;
      _isConnecting = false;

      _updateStatus({
        'status': 'connected',
        'protocol': 'cisco',
        'server': config['server'],
        'group': config['group'],
        'connectedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      _isConnecting = false;
      _isConnected = false;
      _lastError = e.toString();

      _updateStatus({
        'status': 'error',
        'protocol': 'cisco',
        'error': e.toString(),
      });

      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    try {
      // MODIFIED: Allow disconnect even if internal state says not connected
      // This handles cases where VPN was restored from previous session
      if (!_isConnected && !_isConnecting) {
        print(
          '⚠️ CiscoService.disconnect() called but _isConnected=false - force disconnecting anyway',
        );
      }

      _updateStatus({'status': 'disconnecting', 'protocol': 'cisco'});

      // Disconnect using native Cisco VPN implementation
      await _performCiscoDisconnection();

      _isConnected = false;
      _isConnecting = false;
      _currentConfig = null;
      _lastError = null;

      _updateStatus({
        'status': 'disconnected',
        'protocol': 'cisco',
        'disconnectedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      _lastError = e.toString();

      _updateStatus({
        'status': 'error',
        'protocol': 'cisco',
        'error': e.toString(),
      });

      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> getStatus() async {
    return {
      'protocol': 'cisco',
      'isConnected': _isConnected,
      'isConnecting': _isConnecting,
      'error': _lastError,
      'server': _currentConfig?['server'],
      'group': _currentConfig?['group'],
      'lastUpdate': DateTime.now().toIso8601String(),
    };
  }

  Future<Map<String, dynamic>> getStatistics() async {
    if (!_isConnected) {
      return {
        'protocol': 'cisco',
        'connected': false,
        'message': 'Not connected',
      };
    }

    // Return mock statistics for Cisco VPN
    return {
      'protocol': 'cisco',
      'connected': true,
      'bytesIn': 1024 * 1024, // 1MB
      'bytesOut': 512 * 1024, // 512KB
      'packetsIn': 1000,
      'packetsOut': 800,
      'duration': _getConnectionDuration(),
      'server': _currentConfig?['server'],
      'group': _currentConfig?['group'],
    };
  }

  @override
  void dispose() {
    if (_isConnected || _isConnecting) {
      disconnect().catchError((e) {});
    }

    _statusController.close();
  }

  // Private helper methods

  Future<void> _performCiscoConnection(Map<String, dynamic> config) async {
    // Debug: Log the received configuration
    print('🔍 Cisco VPN config received: $config');

    // Validate required configuration
    final server = config['server'] as String?;
    final username = config['username'] as String?;
    final password = config['password'] as String?;
    final group = config['group'] as String? ?? 'DefaultGroup';
    final name = config['name'] as String? ?? 'Cisco VPN';

    print(
      '🔍 Cisco VPN parsed values: server=$server, username=${username?.isNotEmpty == true ? "***" : "empty"}, password=${password?.isNotEmpty == true ? "***" : "empty"}, group=$group',
    );

    if (server == null || server.isEmpty) {
      throw Exception('Server address is required for Cisco VPN');
    }

    if (username == null || username.isEmpty) {
      throw Exception('Username is required for Cisco VPN');
    }

    if (password == null || password.isEmpty) {
      throw Exception('Password is required for Cisco VPN');
    }

    try {
      // Connect using native Cisco VPN implementation
      final result = await _ciscoChannel.invokeMethod('connectCiscoVPN', {
        'name': name,
        'server': server,
        'username': username,
        'password': password,
        'group': group,
      });

      if (result['success'] != true) {
        throw Exception(result['error'] ?? 'Cisco VPN connection failed');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _performCiscoDisconnection() async {
    try {
      // Disconnect using native Cisco VPN implementation
      final result = await _ciscoChannel.invokeMethod('disconnectCiscoVPN');

      if (result['success'] != true) {
        // Log error but continue
        print(
          'Warning: Cisco VPN disconnect reported error: ${result['error']}',
        );
      }
    } catch (e) {
      // Continue with disconnection even if there are errors
      // This ensures the service state is properly reset
      print('Warning: Error during Cisco VPN disconnect: $e');
    }
  }

  String _getConnectionDuration() {
    // This would calculate actual connection duration
    return '00:05:30'; // Mock duration
  }

  void _updateStatus(Map<String, dynamic> status) {
    status['timestamp'] = DateTime.now().toIso8601String();
    _statusController.add(status);
  }
}
