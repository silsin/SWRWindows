import 'dart:async';
import 'package:flutter/foundation.dart';
import 'base_vpn_service.dart';
// REPLACED: Using native OpenVPN implementation instead of openvpn_flutter
import 'openvpn_native_service.dart';
import 'wireguard_service.dart';
import 'ikev2_protocol_service.dart';
import 'sstp_service.dart';
import 'openconnect_service.dart';
import 'cisco_service.dart';
import 'v2ray_service.dart';

enum VPNProtocol { openvpn, wireguard, ikev2, sstp, openconnect, cisco, v2ray }

class VPNProtocolManager {
  static final VPNProtocolManager _instance = VPNProtocolManager._internal();
  factory VPNProtocolManager() => _instance;
  VPNProtocolManager._internal();

  // VPN service instances
  final Map<VPNProtocol, BaseVPNService> _services = {};

  // Current active protocol
  VPNProtocol? _currentProtocol;

  // Stream controllers for unified status updates
  final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();

  final StreamController<VPNProtocol?> _protocolController =
      StreamController<VPNProtocol?>.broadcast();

  // Getters
  Stream<Map<String, dynamic>> get statusStream => _statusController.stream;
  Stream<VPNProtocol?> get protocolStream => _protocolController.stream;
  VPNProtocol? get currentProtocol => _currentProtocol;

  // Get specific service
  BaseVPNService? getService(VPNProtocol protocol) {
    return _services[protocol];
  }

  // Initialize all VPN services
  Future<void> initializeAll() async {
    try {
      // Initialize OpenVPN
      try {
        _services[VPNProtocol.openvpn] = OpenVPNNativeService();
        await _services[VPNProtocol.openvpn]!.initialize();

        // Listen to OpenVPN status changes
        _services[VPNProtocol.openvpn]!.statusStream.listen((status) {
          debugPrint('🔵 OpenVPN sending status: $status');
          final statusWithProtocol = Map<String, dynamic>.from(status);
          statusWithProtocol['_sourceProtocol'] = 'OpenVPN';
          _statusController.add(statusWithProtocol);
        });
      } catch (openvpnError) {
        debugPrint('⚠️ OpenVPN initialization failed: $openvpnError');
        _services.remove(VPNProtocol.openvpn); // Remove failed service
      }

      // Initialize WireGuard
      _services[VPNProtocol.wireguard] = WireGuardService();
      await _services[VPNProtocol.wireguard]!.initialize();

      // Initialize IKEv2
      try {
        _services[VPNProtocol.ikev2] = IKEv2ProtocolService();
        await _services[VPNProtocol.ikev2]!.initialize();
      } catch (ikev2Error) {
        _services.remove(VPNProtocol.ikev2); // Remove failed service
      }

      // Initialize SSTP
      _services[VPNProtocol.sstp] = SSTPService();
      await _services[VPNProtocol.sstp]!.initialize();

      // Initialize OpenConnect
      _services[VPNProtocol.openconnect] = OpenConnectService();
      await _services[VPNProtocol.openconnect]!.initialize();

      // Initialize Cisco VPN
      try {
        _services[VPNProtocol.cisco] = CiscoService();
        await _services[VPNProtocol.cisco]!.initialize();
      } catch (ciscoError) {
        _services.remove(VPNProtocol.cisco); // Remove failed service
      }

      // Initialize V2Ray
      try {
        _services[VPNProtocol.v2ray] = V2RayService();
        await _services[VPNProtocol.v2ray]!.initialize();

        // Listen to V2Ray status changes
        _services[VPNProtocol.v2ray]!.statusStream.listen((status) {
          debugPrint('🟣 V2RAY sending status: $status');
          final statusWithProtocol = Map<String, dynamic>.from(status);
          statusWithProtocol['_sourceProtocol'] = 'V2Ray';
          _statusController.add(statusWithProtocol);
        });
      } catch (v2rayError) {
        _services.remove(VPNProtocol.v2ray); // Remove failed service
      }
    } catch (e) {
      rethrow;
    }
  }

  // Connect using specific protocol
  Future<void> connect({
    required VPNProtocol protocol,
    required Map<String, dynamic> config,
  }) async {
    try {
      // Disconnect current connection if any
      if (_currentProtocol != null) {
        await disconnect();
      }

      final service = _services[protocol];
      if (service == null) {
        throw Exception(
          'VPN service for protocol $protocol not found or failed to initialize',
        );
      }

      await service.connect(config: config);
      debugPrint(
        '✅ VPNProtocolManager: Service connected, setting protocol = $protocol',
      );
      _currentProtocol = protocol;
      _protocolController.add(protocol);
      debugPrint('✅ VPNProtocolManager: Protocol stream fired with $protocol');
    } catch (e) {
      rethrow;
    }
  }

  // Disconnect current connection
  Future<void> disconnect() async {
    try {
      if (_currentProtocol != null) {
        debugPrint(
          '🔌 VPNProtocolManager.disconnect(): protocol = $_currentProtocol',
        );
        final service = _services[_currentProtocol];
        if (service != null) {
          await service.disconnect();
        }
        debugPrint(
          '🔌 VPNProtocolManager: Setting protocol to null and firing stream',
        );
        _currentProtocol = null;
        _protocolController.add(null);
      }
    } catch (e) {
      rethrow;
    }
  }

  // Get status of specific protocol
  Future<Map<String, dynamic>> getProtocolStatus(VPNProtocol protocol) async {
    try {
      final service = _services[protocol];
      if (service == null) {
        return {'error': 'Service not found'};
      }

      final status = await service.getStatus();
      return {
        'protocol': protocol.toString(),
        'status': status,
        'isActive': _currentProtocol == protocol,
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // Get current connection status
  Future<Map<String, dynamic>> getCurrentStatus() async {
    if (_currentProtocol == null) {
      return {'status': 'disconnected'};
    }

    return await getProtocolStatus(_currentProtocol!);
  }

  // Check if any protocol is connected
  bool get isConnected => _currentProtocol != null;

  // Get the current active service
  BaseVPNService? get currentService =>
      _currentProtocol != null ? _services[_currentProtocol] : null;

  // Check if a protocol service is available
  bool isProtocolAvailable(VPNProtocol protocol) {
    return _services.containsKey(protocol) && _services[protocol] != null;
  }

  // Get list of available protocols
  List<VPNProtocol> get availableProtocols {
    return _services.keys.toList();
  }

  // Force status check (especially useful for V2Ray)
  Future<void> forceStatusCheck() async {
    if (_currentProtocol == null) {
      return;
    }

    final service = _services[_currentProtocol];
    if (service == null) {
      return;
    }

    // V2Ray has a special force check method
    if (_currentProtocol == VPNProtocol.v2ray && service is V2RayService) {
      await service.forceStatusCheck();
      // Also broadcast the protocol to ensure UI knows which protocol is active
      _protocolController.add(_currentProtocol);
    } else {
      // For other protocols, just get status
      final status = await service.getStatus();
      _statusController.add(status);
    }
  }

  // Set current protocol (useful when restoring state)
  void setCurrentProtocol(VPNProtocol? protocol) {
    _currentProtocol = protocol;
    _protocolController.add(protocol);
  }

  // Dispose all services
  void dispose() {
    for (final service in _services.values) {
      service.dispose();
    }
    _services.clear();
    _statusController.close();
    _protocolController.close();
  }
}
