import 'dart:async';
import 'package:flutter/services.dart';
import 'base_vpn_service.dart';

class OpenConnectService extends BaseVPNServiceImpl {
  // Method channel for OpenConnect (Cisco) VPN
  static const MethodChannel _openconnectChannel = MethodChannel(
    'com.megavpn.openconnect',
  );

  @override
  Future<void> performInitialize() async {
    // OpenConnect initialization is handled by native side
    print('✅ OpenConnect service initialized');
  }

  @override
  Future<void> connect({Map<String, dynamic>? config}) async {
    if (config == null) {
      throw Exception('OpenConnect config is required');
    }

    final server = config['server'] as String?;
    final username = config['username'] as String?;
    final password = config['password'] as String?;
    final group = config['group'] as String?;
    final cert = config['cert'] as String?;

    if (server == null || username == null || password == null) {
      throw Exception('OpenConnect requires server, username, and password');
    }

    // Call native OpenConnect connection
    print('🔗 OpenConnect: Calling native connect...');
    final result = await _openconnectChannel.invokeMethod('connect', config);
    print('✅ OpenConnect: Native connect returned: $result');
  }

  @override
  Future<void> disconnect() async {
    try {
      print('🔌 OpenConnect: Calling native disconnect...');
      final result = await _openconnectChannel.invokeMethod('disconnect');
      print('✅ OpenConnect: Native disconnect returned: $result');
    } catch (e) {
      print('❌ OpenConnect: Disconnect error: $e');
      // Don't rethrow - allow disconnect to complete even if native call fails
    }
  }

  @override
  Future<dynamic> getStatus() async {
    try {
      final result = await _openconnectChannel.invokeMethod('getStatus');
      return result;
    } catch (e) {
      return {'status': 'disconnected', 'error': e.toString()};
    }
  }

  @override
  Stream<dynamic> get statusStream => Stream.empty();
}
