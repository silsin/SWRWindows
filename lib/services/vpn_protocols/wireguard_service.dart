import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:wireguard_flutter/wireguard_flutter.dart';
import 'package:wireguard_flutter/wireguard_flutter_platform_interface.dart';
import 'base_vpn_service.dart';

class WireGuardService extends BaseVPNServiceImpl {
  final WireGuardFlutterInterface _wireguard = WireGuardFlutter.instance;
  final StreamController<dynamic> _statusController =
      StreamController<dynamic>.broadcast();

  String? _interfaceName;

  @override
  Future<void> performInitialize() async {
    _wireguard.vpnStageSnapshot.listen((event) {
      _statusController.add({'stage': event.toString()});
    });
  }

  @override
  Future<void> connect({Map<String, dynamic>? config}) async {
    if (config == null) {
      throw Exception('WireGuard config is required');
    }

    final configContent = config['config'] as String?;
    final name = config['name'] as String?;
    final serverAddress =
        config['serverAddress'] as String? ?? _extractEndpoint(configContent);

    if (configContent == null || name == null) {
      throw Exception('WireGuard requires config content and name');
    }

    if (serverAddress == null || serverAddress.isEmpty) {
      throw Exception('WireGuard requires serverAddress or Endpoint in config');
    }

    _interfaceName = name;

    await _wireguard.initialize(interfaceName: name);

    final providerBundleIdentifier = Platform.isIOS
        ? (config['providerBundleIdentifier'] as String?)
        : null;

    await _wireguard.startVpn(
      serverAddress: serverAddress,
      wgQuickConfig: configContent,
      // iOS requires the packet tunnel provider bundle identifier.
      providerBundleIdentifier: providerBundleIdentifier ?? '',
    );
  }

  @override
  Future<void> disconnect() async {
    try {
      await _wireguard.stopVpn();
    } finally {
      _interfaceName = null;
    }
  }

  @override
  Future<dynamic> getStatus() async {
    final stage = await _wireguard.stage();
    return {
      'stage': stage.toString(),
      'interfaceName': _interfaceName,
    };
  }

  @override
  Stream<dynamic> get statusStream => _statusController.stream;

  String? _extractEndpoint(String? configContent) {
    if (configContent == null || configContent.isEmpty) return null;

    final match = RegExp(r'^\s*Endpoint\s*=\s*([^\s]+)\s*$', multiLine: true)
        .firstMatch(configContent);
    return match?.group(1);
  }

  @override
  void dispose() {
    _statusController.close();
    super.dispose();
  }
}
