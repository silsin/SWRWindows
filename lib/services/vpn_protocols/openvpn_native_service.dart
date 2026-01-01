import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'base_vpn_service.dart';

/// Native OpenVPN Service using MethodChannel to communicate with VpnConnector (Java)
/// This implementation matches the pattern from the Android Java code you showed
class OpenVPNNativeService extends BaseVPNServiceImpl {
  static const MethodChannel _channel = MethodChannel(
    'com.megavpn.openvpn_native',
  );

  final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();

  bool _isInitialized = false;
  String? _currentConfig;
  String? _currentName;
  String? _currentUsername;
  String? _currentPassword;

  OpenVPNNativeService() {
    // Set up the status listener from native side
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  /// Handle callbacks from native Android code
  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onStatusChanged') {
      final Map<dynamic, dynamic> data =
          call.arguments as Map<dynamic, dynamic>;
      final status = data['status'] as String?;

      debugPrint('📊 Native OpenVPN Status Changed: $status');

      if (status != null) {
        Map<String, dynamic> statusData = {
          'status': status,
          'timestamp': DateTime.now().toIso8601String(),
        };
        _statusController.add(statusData);
      }
    }
  }

  @override
  Future<void> performInitialize() async {
    try {
      debugPrint('✅ Native OpenVPN service initialized');
      _isInitialized = true;
    } catch (e) {
      debugPrint('❌ Native OpenVPN initialization failed: $e');
      rethrow;
    }
  }

  @override
  Future<void> connect({Map<String, dynamic>? config}) async {
    if (!_isInitialized) {
      await performInitialize();
    }

    if (config == null) {
      throw Exception('OpenVPN configuration is required');
    }

    try {
      _currentConfig = config['config'] as String?;
      _currentName = config['name'] as String? ?? 'OpenVPN';
      _currentUsername = config['username'] as String? ?? '';
      _currentPassword = config['password'] as String? ?? '';

      if (_currentConfig == null || _currentConfig!.isEmpty) {
        throw Exception('OpenVPN config content is empty');
      }

      debugPrint('🔗 Connecting to Native OpenVPN: $_currentName');
      debugPrint('📋 Username: $_currentUsername');

      // Call native Android method (matches VpnConnector.builder().configOpen())
      final result = await _channel.invokeMethod('connect', {
        'config': _currentConfig,
        'name': _currentName,
        'username': _currentUsername,
        'password': _currentPassword,
      });

      debugPrint('✅ Native OpenVPN connection initiated: $result');

      // Send initial connecting status
      _statusController.add({
        'status': 'connecting',
        'timestamp': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ Native OpenVPN connection failed: $e');
      _statusController.add({
        'status': 'error',
        'error': e.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      });
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    try {
      debugPrint('🔌 Disconnecting Native OpenVPN...');

      // Call native disconnect (matches VpnConnector.stop())
      final result = await _channel.invokeMethod('disconnect');

      debugPrint('✅ Native OpenVPN disconnected: $result');

      // Native code will send status update via callback
      // But we also send immediate status (like the Java example does)
      _statusController.add({
        'status': 'disconnected',
        'timestamp': DateTime.now().toIso8601String(),
      });

      _cleanupConnectionState();
    } catch (e) {
      debugPrint('❌ Native OpenVPN disconnect error: $e');
      _cleanupConnectionState();
      // Force send disconnected on error
      _statusController.add({
        'status': 'disconnected',
        'timestamp': DateTime.now().toIso8601String(),
      });
    }
  }

  void _cleanupConnectionState() {
    _currentConfig = null;
    _currentName = null;
    _currentUsername = null;
    _currentPassword = null;
  }

  @override
  Future<dynamic> getStatus() async {
    try {
      // Call native getStatus (matches VpnConnector.builder().getState())
      final result = await _channel.invokeMethod('getStatus');

      if (result is Map) {
        return {
          'status': result['connected'] == true
              ? 'connected'
              : result['connecting'] == true
              ? 'connecting'
              : 'disconnected',
          'connected': result['connected'] ?? false,
          'state': result['state'] ?? 'DISCONNECTED',
        };
      }

      return {'status': 'unknown', 'connected': false};
    } catch (e) {
      debugPrint('❌ Error getting Native OpenVPN status: $e');
      return {'status': 'disconnected', 'connected': false};
    }
  }

  @override
  Stream<Map<String, dynamic>> get statusStream => _statusController.stream;

  @override
  Future<void> dispose() async {
    await _statusController.close();
  }
}
